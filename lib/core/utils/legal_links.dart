import '../firebase/firebase_env.dart';

/// Web site, privacy policy and terms on Firebase Hosting (hosting/public).
/// The site goes into household invites. The legal pages are shown on the account tab and on the Pro screen (App Store 3.1.2).
abstract final class LegalLinks {
  static String get _base =>
      'https://${FirebaseEnv.isDemo ? FirebaseEnv.demoProjectId : FirebaseEnv.projectId}.web.app';

  static Uri get home => Uri.parse(_base);
  static Uri get privacy => Uri.parse('$_base/privacy');
  static Uri get terms => Uri.parse('$_base/terms');
}
