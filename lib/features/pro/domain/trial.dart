import 'package:purchases_flutter/purchases_flutter.dart';

/// Length of a free trial in days, read from the store's introductory offer.
///
/// Null when the product has no free intro (a paid intro is not a trial) or
/// its length is not given in days or weeks, so the badge is not guessed.
int? freeTrialDays(IntroductoryPrice? intro) {
  if (intro == null || intro.price != 0) return null;
  final units = intro.periodNumberOfUnits * (intro.cycles < 1 ? 1 : intro.cycles);
  if (units <= 0) return null;
  return switch (intro.periodUnit) {
    PeriodUnit.day => units,
    PeriodUnit.week => units * 7,
    _ => null,
  };
}
