import '../../../app/router.dart';
import '../../household/presentation/house_screen.dart';

/// Where a tapped push notification leads.
class NotificationTarget {
  const NotificationTarget({required this.householdId, this.detail});

  /// The household the notification is about; selected before navigating.
  final String householdId;

  /// A screen opened on top of the home tab (an expense), or a tab location.
  final String? detail;
}

/// Reads the `data` that functions/src/notify.ts sends (`type`, `hid`, `id`).
/// Payments, reminders, pending bills and new members are on the home tab
/// (or need nothing more than the right household); chores open their tab.
NotificationTarget? notificationTarget(Map<String, dynamic> data) {
  final hid = data['hid'];
  if (hid is! String || hid.isEmpty) return null;
  final id = data['id'];
  return switch (data['type']) {
    'expense' when id is String && id.isNotEmpty =>
      NotificationTarget(householdId: hid, detail: Routes.expenseDetail(id)),
    'chore' => NotificationTarget(householdId: hid, detail: Routes.houseTab(HouseTabs.chores)),
    _ => NotificationTarget(householdId: hid),
  };
}
