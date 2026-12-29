// Two requests at the same time must not get past a limit or undo each other.
// Runs against the Firestore emulator, after the rules tests (npm run test:rules).
import { DocumentReference, Timestamp } from "firebase-admin/firestore";
import { CallableRequest } from "firebase-functions/v2/https";
import { afterAll, afterEach, beforeAll, beforeEach, describe, expect, it, vi } from "vitest";

const PROJECT = "demo-evkasa-rules";
const HID = "house";

let common: typeof import("../../src/common.js");
let household: typeof import("../../src/household.js");
let recurring: typeof import("../../src/recurring.js");
let triggers: typeof import("../../src/triggers.js");

beforeAll(async () => {
  process.env.GCLOUD_PROJECT = PROJECT;
  process.env.FIRESTORE_EMULATOR_HOST ??= "127.0.0.1:8080";
  process.env.REVENUECAT_API_KEY = "test";
  // RevenueCat answers "no subscription" for everyone.
  vi.stubGlobal("fetch", async () => new Response(JSON.stringify({ subscriber: {} })));
  common = await import("../../src/common.js");
  household = await import("../../src/household.js");
  recurring = await import("../../src/recurring.js");
  triggers = await import("../../src/triggers.js");
});

beforeEach(async () => {
  const url = `http://${process.env.FIRESTORE_EMULATOR_HOST}/emulator/v1/projects/${PROJECT}/databases/(default)/documents`;
  const { request } = await import("node:http");
  await new Promise<void>((done, fail) => {
    request(url, { method: "DELETE" }, (res) => {
      res.resume();
      res.on("end", () => (res.statusCode === 200 ? done() : fail(new Error(`clear ${res.statusCode}`))));
    }).on("error", fail).end();
  });
});

afterEach(() => vi.restoreAllMocks());

afterAll(async () => {
  vi.unstubAllGlobals();
  await common.db.terminate();
});

const as = (uid: string, data: Record<string, unknown>) =>
  ({ auth: { uid }, data }) as unknown as CallableRequest;

/** Runs [other] to completion right before the next transaction starts. */
function beforeNextTransaction(other: () => Promise<unknown>) {
  const original = common.db.runTransaction.bind(common.db);
  vi.spyOn(common.db, "runTransaction").mockImplementationOnce((async (
    ...args: Parameters<typeof original>
  ) => {
    await other();
    return original(...args);
  }) as typeof original);
}

async function seedHousehold(memberIds: string[], hid = HID, code = "CODE22") {
  const { db } = common;
  await db.doc(`households/${hid}`).set({
    name: "Ev",
    currency: "TRY",
    createdBy: memberIds[0],
    adminIds: [memberIds[0]],
    memberIds,
    inviteCode: code,
    proUntil: null,
  });
  await db.doc(`inviteCodes/${code}`).set({ householdId: hid });
  for (const uid of memberIds) {
    await db.doc(`users/${uid}`).set({ displayName: uid, householdIds: [hid] });
    await db.doc(`households/${hid}/members/${uid}`).set({ displayName: uid, active: true });
  }
}

const expense = (over: Record<string, unknown> = {}) => ({
  description: "Market",
  amountMinor: 1000,
  paidBy: "alice",
  splitType: "equal",
  shares: { alice: 500, bob: 500 },
  status: "final",
  createdBy: "alice",
  ...over,
});

describe("household limit", () => {
  it("a free user cannot create two households at once", async () => {
    await common.db.doc("users/zoe").set({ displayName: "zoe", householdIds: [] });
    beforeNextTransaction(() => household.createHousehold.run(as("zoe", { name: "İkinci" })));
    await expect(household.createHousehold.run(as("zoe", { name: "Birinci" }))).rejects.toThrow(
      "household-limit",
    );
    const user = await common.db.doc("users/zoe").get();
    expect(user.get("householdIds")).toHaveLength(1);
  });

  it("a free user cannot join one household while creating another", async () => {
    await seedHousehold(["alice"]);
    await common.db.doc("users/zoe").set({ displayName: "zoe", householdIds: [] });
    beforeNextTransaction(() => household.createHousehold.run(as("zoe", { name: "Yeni" })));
    await expect(household.joinHousehold.run(as("zoe", { code: "CODE22" }))).rejects.toThrow(
      "household-limit",
    );
  });
});

describe("invite codes", () => {
  it("the last place in a household is given once", async () => {
    const members = Array.from({ length: common.MAX_MEMBERS - 1 }, (_, i) => `m${i}`);
    await seedHousehold(members);
    await common.db.doc("users/yan").set({ displayName: "yan", householdIds: [] });
    await common.db.doc("users/zoe").set({ displayName: "zoe", householdIds: [] });
    beforeNextTransaction(async () => {
      await common.db.doc(`households/${HID}`).update({ memberIds: [...members, "yan"] });
    });
    await expect(household.joinHousehold.run(as("zoe", { code: "CODE22" }))).rejects.toThrow(
      "household-full",
    );
  });

  it("wrong codes sent together do not get past the hourly limit", async () => {
    const { hourKey } = await import("../../src/dates.js");
    const usage = common.db.doc("usage/zoe");
    const hour = hourKey(new Date());
    await usage.set({ joinFailures: { [hour]: common.JOIN_FAILURES_PER_HOUR - 1 } });
    const results = await Promise.allSettled(
      Array.from({ length: 5 }, () => household.joinHousehold.run(as("zoe", { code: "WRONG2" }))),
    );
    const answered = results.filter(
      (r) => r.status === "rejected" && String(r.reason.message) === "invite-code-invalid",
    );
    expect(answered).toHaveLength(1);
  });

  it("renewing the code twice at once leaves one working code", async () => {
    await seedHousehold(["alice"]);
    beforeNextTransaction(() => household.regenerateInviteCode.run(as("alice", { hid: HID })));
    const { inviteCode } = await household.regenerateInviteCode.run(as("alice", { hid: HID }));
    const codes = await common.db.collection("inviteCodes").where("householdId", "==", HID).get();
    expect(codes.docs.map((d) => d.id)).toEqual([inviteCode]);
  });
});

describe("leaving", () => {
  it("a member cannot leave with a debt added in the meantime", async () => {
    await seedHousehold(["alice", "bob"]);
    beforeNextTransaction(() =>
      common.db.collection(`households/${HID}/expenses`).add(expense()),
    );
    await expect(household.leaveHousehold.run(as("bob", { hid: HID }))).rejects.toThrow(
      "balance-not-zero",
    );
    const h = await common.db.doc(`households/${HID}`).get();
    expect(h.get("memberIds")).toEqual(["alice", "bob"]);
  });

  it("a member cannot be removed with a debt added in the meantime", async () => {
    await seedHousehold(["alice", "bob"]);
    beforeNextTransaction(() =>
      common.db.collection(`households/${HID}/expenses`).add(expense()),
    );
    await expect(
      household.removeMember.run(as("alice", { hid: HID, uid: "bob" })),
    ).rejects.toThrow("balance-not-zero");
  });
});

describe("household Pro status", () => {
  it("a slow recompute does not overwrite a newer subscription", async () => {
    const { db } = common;
    await seedHousehold(["alice", "bob"]);
    const until = Timestamp.fromDate(new Date("2030-01-01T00:00:00Z"));
    let newer: Promise<unknown> | undefined;
    const subscribe = async () => {
      await db.doc("users/bob").update({ proUntil: until });
      await common.recomputeHouseholdPro(HID);
    };
    // Bob subscribes after the first recompute has read the members and
    // before it writes: either a plain update or a transaction commit.
    const update = DocumentReference.prototype.update;
    vi.spyOn(DocumentReference.prototype, "update").mockImplementation(async function (
      this: DocumentReference,
      ...args: unknown[]
    ) {
      if (!newer && this.path === `households/${HID}`) {
        newer = subscribe();
        await newer;
      }
      return (update as (...a: unknown[]) => Promise<never>).apply(this, args);
    } as never);
    const run = db.runTransaction.bind(db);
    vi.spyOn(db, "runTransaction").mockImplementation(((fn: (tx: never) => Promise<unknown>) =>
      run(async (tx) => {
        const result = await fn(tx as never);
        if (!newer) {
          // Not awaited here: it may have to wait for this transaction.
          newer = subscribe();
          await new Promise((r) => setTimeout(r, 300));
        }
        return result;
      })) as never);
    await common.recomputeHouseholdPro(HID);
    await newer;
    const h = await db.doc(`households/${HID}`).get();
    expect((h.get("proUntil") as Timestamp | null)?.toMillis()).toBe(until.toMillis());
  });
});

describe("recurring expenses", () => {
  it("two runs at once create one expense", async () => {
    const { db } = common;
    await seedHousehold(["alice", "bob"]);
    await db.doc(`households/${HID}/recurring/rent`).set({
      description: "Kira",
      amountMinor: 1000,
      paidBy: "alice",
      category: "rent",
      splitType: "equal",
      splitInput: { alice: 1, bob: 1 },
      frequency: "monthly",
      dayOfMonth: 1,
      fixedAmount: true,
      nextRunAt: Timestamp.fromDate(new Date("2026-12-01T00:00:00Z")),
      active: true,
      createdBy: "alice",
      createdAt: Timestamp.now(),
    });
    const now = new Date("2026-12-01T03:00:00Z");
    const created = await Promise.all([
      recurring.runRecurringOnce(now),
      recurring.runRecurringOnce(now),
    ]);
    const expenses = await db.collection(`households/${HID}/expenses`).get();
    expect(expenses.size).toBe(1);
    expect(created[0] + created[1]).toBe(1);
  });
});

describe("unbalanced expense rollback", () => {
  const event = (before: unknown, after: unknown) =>
    ({ params: { hid: HID, eid: "e1" }, data: { before, after } }) as never;

  it("does not delete an expense that was corrected in the meantime", async () => {
    await seedHousehold(["alice", "bob"]);
    const ref = common.db.doc(`households/${HID}/expenses/e1`);
    const before = await ref.get();
    await ref.set(expense({ shares: { alice: 1, bob: 1 } }));
    const after = await ref.get();
    await ref.set(expense({ description: "Düzeltildi" }));
    await triggers.onExpenseWritten.run(event(before, after));
    expect((await ref.get()).get("description")).toBe("Düzeltildi");
  });

  it("still restores the previous version of an unbalanced one", async () => {
    await seedHousehold(["alice", "bob"]);
    const ref = common.db.doc(`households/${HID}/expenses/e1`);
    await ref.set(expense());
    const before = await ref.get();
    await ref.set(expense({ shares: { alice: 1, bob: 1 } }));
    await triggers.onExpenseWritten.run(event(before, await ref.get()));
    expect((await ref.get()).get("shares")).toEqual({ alice: 500, bob: 500 });
  });
});

describe("one request at a time still works", () => {
  it("joins with a valid code; joining again changes nothing", async () => {
    await seedHousehold(["alice"]);
    await common.db.doc("users/zoe").set({ displayName: "zoe", householdIds: [] });
    const join = () => household.joinHousehold.run(as("zoe", { code: "code22" }));
    expect(await join()).toEqual({ householdId: HID });
    expect(await join()).toEqual({ householdId: HID });
    const h = await common.db.doc(`households/${HID}`).get();
    expect(h.get("memberIds")).toEqual(["alice", "zoe"]);
    const activity = await common.db.collection(`households/${HID}/activity`).get();
    expect(activity.size).toBe(1);
  });

  it("a subscriber whose webhook is late can create a second household", async () => {
    await seedHousehold(["alice"]);
    vi.spyOn(globalThis, "fetch").mockImplementation(async () =>
      new Response(
        JSON.stringify({
          subscriber: { entitlements: { pro: { expires_date: "2099-01-01T00:00:00Z" } } },
        }),
      ),
    );
    await household.createHousehold.run(as("alice", { name: "Yazlık" }));
    const user = await common.db.doc("users/alice").get();
    expect(user.get("householdIds")).toHaveLength(2);
  });

  it("a settled member can leave", async () => {
    await seedHousehold(["alice", "bob"]);
    await common.db.collection(`households/${HID}/expenses`).add(expense());
    await common.db
      .collection(`households/${HID}/settlements`)
      .add({ fromUid: "bob", toUid: "alice", amountMinor: 500 });
    await household.leaveHousehold.run(as("bob", { hid: HID }));
    const h = await common.db.doc(`households/${HID}`).get();
    expect(h.get("memberIds")).toEqual(["alice"]);
  });

  it("only an admin renews the invite code", async () => {
    await seedHousehold(["alice", "bob"]);
    await expect(household.regenerateInviteCode.run(as("bob", { hid: HID }))).rejects.toThrow(
      "admin-only",
    );
  });
});
