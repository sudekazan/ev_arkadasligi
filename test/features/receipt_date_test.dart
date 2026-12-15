import 'package:evarkadasligi/features/receipts/data/receipt_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 12, 15, 10);

  group('plausibleReceiptDate', () {
    test('geçen haftanın fişi kabul edilir', () {
      expect(plausibleReceiptDate(DateTime(2026, 12, 8), now), DateTime(2026, 12, 8));
    });

    test('yarın (saat dilimi payı) kabul edilir', () {
      expect(plausibleReceiptDate(DateTime(2026, 12, 16), now), DateTime(2026, 12, 16));
    });

    test('yılı yanlış okunmuş gelecek tarih atılır', () {
      expect(plausibleReceiptDate(DateTime(2031, 12, 8), now), isNull);
    });

    test('bir yıldan eski tarih atılır', () {
      expect(plausibleReceiptDate(DateTime(2019, 12, 8), now), isNull);
    });

    test('tarih yoksa null', () {
      expect(plausibleReceiptDate(null, now), isNull);
    });
  });
}
