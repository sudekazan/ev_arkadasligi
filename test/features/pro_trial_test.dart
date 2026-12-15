import 'package:evarkadasligi/features/pro/domain/trial.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:purchases_flutter/purchases_flutter.dart';

IntroductoryPrice _intro(double price, PeriodUnit unit, int units, {int cycles = 1}) =>
    IntroductoryPrice(price, '', '', cycles, unit, units);

void main() {
  group('freeTrialDays', () {
    test('1 haftalık ücretsiz deneme: 7 gün', () {
      expect(freeTrialDays(_intro(0, PeriodUnit.week, 1)), 7);
    });

    test('3 günlük ücretsiz deneme: 3 gün', () {
      expect(freeTrialDays(_intro(0, PeriodUnit.day, 3)), 3);
    });

    test('deneme yoksa null', () {
      expect(freeTrialDays(null), isNull);
    });

    test('indirimli (ücretli) giriş fiyatı deneme sayılmaz', () {
      expect(freeTrialDays(_intro(9.99, PeriodUnit.week, 1)), isNull);
    });

    test('aylık deneme gün olarak tahmin edilmez', () {
      expect(freeTrialDays(_intro(0, PeriodUnit.month, 1)), isNull);
    });
  });
}
