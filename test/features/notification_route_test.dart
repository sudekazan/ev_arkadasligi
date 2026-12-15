import 'package:evarkadasligi/app/router.dart';
import 'package:evarkadasligi/features/household/presentation/house_screen.dart';
import 'package:evarkadasligi/features/settings/data/notification_route.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('notificationTarget', () {
    test('yeni gider bildirimi o gideri açar', () {
      final t = notificationTarget({'type': 'expense', 'hid': 'h1', 'id': 'e1'})!;
      expect(t.householdId, 'h1');
      expect(t.detail, Routes.expenseDetail('e1'));
    });

    test('ev işi bildirimi ev işleri sekmesini açar', () {
      final t = notificationTarget({'type': 'chore', 'hid': 'h1', 'id': 'c1'})!;
      expect(t.detail, Routes.houseTab(HouseTabs.chores));
    });

    test('hatırlatma ve ödeme yalnızca evi seçip ana sayfaya gider', () {
      expect(notificationTarget({'type': 'reminder', 'hid': 'h2'})!.detail, isNull);
      expect(notificationTarget({'type': 'settlement', 'hid': 'h2', 'id': 's1'})!.detail, isNull);
    });

    test('ev bilgisi olmayan bildirim yok sayılır', () {
      expect(notificationTarget({'type': 'expense', 'id': 'e1'}), isNull);
    });
  });
}
