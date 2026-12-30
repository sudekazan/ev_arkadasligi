import 'package:evarkadasligi/core/money/split_calculator.dart';
import 'package:evarkadasligi/features/activity/data/activity_repository.dart';
import 'package:evarkadasligi/features/balances/presentation/home_screen.dart';
import 'package:evarkadasligi/features/expenses/domain/expense.dart';
import 'package:evarkadasligi/features/household/data/household_repository.dart';
import 'package:evarkadasligi/features/household/domain/household.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_app.dart';

void main() {
  final ayse = member('a', 'Ayşe');
  final burak = member('b', 'Burak');

  Expense paidByAyse(Map<String, int> shares) => Expense(
        id: 'e1',
        description: 'Market',
        amountMinor: shares.values.fold(0, (a, b) => a + b),
        paidBy: 'a',
        date: testNow,
        splitType: SplitType.equal,
        shares: shares,
        createdBy: 'a',
        createdAt: testNow,
        updatedAt: testNow,
      );

  Future<void> open(
    WidgetTester tester, {
    required List<Member> members,
    List<Expense> expenses = const [],
    String uid = 'a',
  }) =>
      pumpScreen(
        tester,
        const HomeScreen(),
        uid: uid,
        members: members,
        repo: FakeExpenseRepository(),
        expenses: expenses,
        withAppTheme: true,
        overrides: [
          myHouseholdsProvider.overrideWith(
              (ref) => Stream.value([household([for (final m in members) m.id])])),
          recentActivityProvider.overrideWith((ref) => Stream.value(const [])),
        ],
      );

  testWidgets('someone alone keeps the invite after their first expense', (tester) async {
    await open(tester, members: [ayse], expenses: [paidByAyse(const {'a': 10000})]);
    final l = l10nOf(tester);

    expect(find.text(l.homeAloneTitle), findsOneWidget);
    expect(find.widgetWithText(FilledButton, l.inviteHousemates), findsOneWidget);
    // "Nobody owes anything" says nothing to a household of one.
    expect(find.text(l.aloneBalance), findsOneWidget);
    expect(find.text(l.allSettled), findsNothing);
  });

  testWidgets('a household without expenses is asked for the first one', (tester) async {
    await open(tester, members: [ayse, burak]);
    final l = l10nOf(tester);

    expect(find.text(l.homeEmptyTitle), findsOneWidget);
    expect(find.widgetWithText(FilledButton, l.addExpense), findsOneWidget);
    expect(find.text(l.inviteHousemates), findsNothing);
  });

  testWidgets('the creditor can record a payment or send a reminder', (tester) async {
    await open(tester,
        members: [ayse, burak], expenses: [paidByAyse(const {'a': 5000, 'b': 5000})]);
    final l = l10nOf(tester);

    expect(find.widgetWithText(FilledButton, l.gotPaid), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, l.remind), findsOneWidget);
  });

  testWidgets('the debtor records a payment, nothing suggests sending money', (tester) async {
    await open(tester,
        uid: 'b',
        members: [ayse, burak],
        expenses: [paidByAyse(const {'a': 5000, 'b': 5000})]);
    final l = l10nOf(tester);

    expect(find.widgetWithText(FilledButton, l.recordPayment), findsOneWidget);
    expect(find.text(l.remind), findsNothing);
  });
}
