import 'dart:async';

import 'package:evarkadasligi/core/firebase/queued_write.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('saveOrQueue', () {
    test('sunucu onaylarsa saved', () async {
      expect(await saveOrQueue(Future.value()), WriteOutcome.saved);
    });

    test('sunucu hemen reddederse hata gösterilsin diye fırlatır', () async {
      expect(
        () => saveOrQueue(Future.error(StateError('permission-denied'))),
        throwsStateError,
      );
    });

    test('çevrimdışıyken beklemeden queued döner', () async {
      final never = Completer<void>();
      final outcome = await saveOrQueue(never.future, wait: const Duration(milliseconds: 50));
      expect(outcome, WriteOutcome.queued);
    });
  });
}
