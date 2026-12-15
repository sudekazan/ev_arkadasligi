import 'package:evarkadasligi/features/recurring/domain/recurring_template.dart';
import 'package:flutter_test/flutter_test.dart';

RecurringTemplate _t(String id, int day, {bool active = true}) => RecurringTemplate(
      id: id,
      description: id,
      paidBy: 'u1',
      nextRunAt: DateTime(2026, 12, 20),
      createdBy: 'u1',
      createdAt: DateTime(2026, 1, day),
      active: active,
    );

void main() {
  final templates = [_t('d', 4), _t('a', 1), _t('c', 3), _t('b', 2), _t('off', 5, active: false)];

  test('ücretsiz planda en eski 3 etkin şablondan sonrakiler duraklatılmış', () {
    expect(pausedTemplateIds(templates, isPro: false), {'d'});
  });

  test('kapalı şablon duraklatılmış sayılmaz', () {
    expect(pausedTemplateIds(templates, isPro: false).contains('off'), isFalse);
  });

  test('Pro evde hiçbiri duraklatılmaz', () {
    expect(pausedTemplateIds(templates, isPro: true), isEmpty);
  });
}
