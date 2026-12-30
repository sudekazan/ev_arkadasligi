import 'package:evarkadasligi/core/money/split_calculator.dart';
import 'package:evarkadasligi/features/expenses/domain/expense.dart';
import 'package:evarkadasligi/features/expenses/presentation/expense_edit_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_app.dart';

void main() {
  final members = [member('a', 'Ayşe'), member('b', 'Burak'), member('c', 'Cem')];

  Future<FakeExpenseRepository> open(WidgetTester tester) async {
    final repo = FakeExpenseRepository();
    await pumpScreen(
      tester,
      const ExpenseEditScreen(),
      uid: 'a',
      members: members,
      repo: repo,
    );
    return repo;
  }

  Finder saveButton(WidgetTester tester) =>
      find.widgetWithText(FilledButton, l10nOf(tester).save);

  testWidgets('saves an equal split with the remainder kuruş to the first uid', (tester) async {
    final repo = await open(tester);
    final l = l10nOf(tester);

    await tester.enterText(find.byType(TextFormField).first, '100');
    await tester.enterText(find.widgetWithText(TextFormField, l.description), 'Market');
    await tester.pumpAndSettle();
    await tester.tap(saveButton(tester));
    await tester.pumpAndSettle();

    expect(repo.savedExpenses, hasLength(1));
    final e = repo.savedExpenses.single;
    expect(e.amountMinor, 10000);
    expect(e.description, 'Market');
    expect(e.paidBy, 'a');
    expect(e.createdBy, 'a');
    expect(e.splitType, SplitType.equal);
    expect(e.status, ExpenseStatus.finalized);
    expect(e.shares, {'a': 3334, 'b': 3333, 'c': 3333});
    // Back on the previous screen.
    expect(find.text('HOME'), findsOneWidget);
  });

  testWidgets('save stays disabled without an amount', (tester) async {
    final repo = await open(tester);

    await tester.enterText(find.widgetWithText(TextFormField, l10nOf(tester).description), 'Market');
    await tester.pumpAndSettle();

    expect(tester.widget<FilledButton>(saveButton(tester)).onPressed, isNull);
    expect(repo.savedExpenses, isEmpty);
  });

  testWidgets('without a description, a category has to be picked', (tester) async {
    final repo = await open(tester);
    final l = l10nOf(tester);

    await tester.enterText(find.byType(TextFormField).first, '50');
    await tester.pumpAndSettle();
    await tester.tap(saveButton(tester));
    await tester.pumpAndSettle();

    expect(find.text(l.describeOrPickCategory), findsOneWidget);
    expect(repo.savedExpenses, isEmpty);

    // A category is enough: it names the expense.
    await tester.tap(find.text(l.categoryElectricity));
    await tester.pumpAndSettle();
    expect(find.text(l.describeOrPickCategory), findsNothing);
    await tester.tap(saveButton(tester));
    await tester.pumpAndSettle();
    expect(repo.savedExpenses.single.description, l.categoryElectricity);
  });

  testWidgets('the first expense confirms the save and does not open Pro', (tester) async {
    final repo = await open(tester);
    final l = l10nOf(tester);

    await tester.enterText(find.byType(TextFormField).first, '30');
    await tester.enterText(find.widgetWithText(TextFormField, l.description), 'Ekmek');
    await tester.pumpAndSettle();
    await tester.tap(saveButton(tester));
    await tester.pumpAndSettle();

    expect(repo.savedExpenses, hasLength(1));
    expect(find.text('PRO'), findsNothing);
    expect(find.text('HOME'), findsOneWidget);
    expect(find.text(l.expenseSaved), findsOneWidget);
  });

  testWidgets('the equal split is one line until it is changed', (tester) async {
    final repo = await open(tester);
    final l = l10nOf(tester);

    await tester.enterText(find.byType(TextFormField).first, '100');
    await tester.enterText(find.widgetWithText(TextFormField, l.description), 'Market');
    await tester.pumpAndSettle();
    final change = find.widgetWithText(TextButton, l.change);
    // The form is a lazy list, so rows below the fold do not exist yet.
    await tester.drag(find.byType(ListView), const Offset(0, -500));
    await tester.pumpAndSettle();
    expect(find.text(l.splitEqualAmong(3)), findsOneWidget);
    expect(find.text(l.splitPerPerson('33,33 ₺ – 33,34 ₺')), findsOneWidget);
    expect(find.byType(Checkbox), findsNothing);

    await tester.tap(change);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byType(Checkbox).last);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Checkbox).last);
    await tester.pumpAndSettle();
    await tester.tap(saveButton(tester));
    await tester.pumpAndSettle();
    expect(repo.savedExpenses.single.shares, {'a': 5000, 'b': 5000});
  });

  testWidgets('save stays above the keyboard', (tester) async {
    await open(tester);
    tester.view.viewInsets = FakeViewPadding(bottom: 300 * tester.view.devicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();

    final screen = tester.view.physicalSize.height / tester.view.devicePixelRatio;
    expect(tester.getRect(saveButton(tester)).bottom, lessThanOrEqualTo(screen - 300));
  });
}
