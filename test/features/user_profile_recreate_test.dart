import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:evarkadasligi/features/auth/data/user_repository.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';

class _NoUserAuth implements FirebaseAuth {
  @override
  User? get currentUser => null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late FakeFirebaseFirestore db;
  late UserRepository repo;
  DocumentReference<Map<String, dynamic>> doc() => db.collection('users').doc('a');

  setUp(() async {
    db = FakeFirebaseFirestore();
    repo = UserRepository(db, _NoUserAuth());
    await doc().set({
      'displayName': 'Ayşe',
      'householdIds': <String>[],
      'createdAt': Timestamp.now(),
    });
  });

  Future<bool> existsAfterServerDelete() async {
    final sub = repo.watch('a').listen((_) {});
    await pumpEventQueue();
    await doc().delete(); // what the deleteAccount function does
    await pumpEventQueue();
    // The fake's snapshot stream never finishes cancelling; do not wait.
    unawaited(sub.cancel());
    return (await doc().get()).exists;
  }

  test('a missing profile is created again for a signed-in user', () async {
    expect(await existsAfterServerDelete(), isTrue);
  });

  test('the profile is not written back while the account is deleted', () async {
    repo.stopCreatingProfile('a');
    expect(await existsAfterServerDelete(), isFalse);
  });

  test('a refused deletion lets the profile be created again', () async {
    repo.stopCreatingProfile('a');
    repo.resumeCreatingProfile();
    expect(await existsAfterServerDelete(), isTrue);
  });
}
