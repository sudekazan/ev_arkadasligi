import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/firebase/app_error.dart';
import '../../../core/firebase/firebase_providers.dart';
import '../../auth/data/auth_repository.dart';
import '../../auth/data/user_repository.dart';
import '../../pro/data/pro_service.dart';
import 'notification_service.dart';

class AccountRepository {
  AccountRepository(this._functions, this._auth, this._users, this._notifications, this._pro);

  final FirebaseFunctions _functions;
  final AuthRepository _auth;
  final UserRepository _users;
  final NotificationService _notifications;
  final ProService _pro;

  /// Apple asks for confirmation once per deletion, not again on the forced
  /// retry after the open-balance warning.
  bool _appleRevoked = false;

  Future<void> signOut() async {
    final uid = _auth.currentUser?.uid;
    if (uid != null) await _notifications.unregister(uid);
    await _pro.logOut();
    await _auth.signOut();
  }

  /// Store requirement: removes the user from households and deletes the account.
  /// Without [force] the server refuses while the user has an open balance and
  /// the households come back in `AppException.details['households']`.
  ///
  /// Apple tokens are revoked first, while the Firebase user still exists. If
  /// the user then backs out at the open-balance warning the account stays and
  /// the next Apple sign-in simply asks for consent again.
  Future<void> deleteAccount({bool force = false}) async {
    if (!_appleRevoked) {
      await _auth.revokeAppleSignIn();
      _appleRevoked = true;
    }
    final uid = _auth.currentUser?.uid;
    if (uid != null) _users.stopCreatingProfile(uid);
    try {
      await _functions.httpsCallable('deleteAccount').call<Object?>({'force': force});
    } on FirebaseFunctionsException catch (e) {
      _users.resumeCreatingProfile();
      if (e.message == 'balance-not-zero') {
        throw AppException(
          AppErrorCode.balanceNotZero,
          details: e.details is Map ? Map<String, Object?>.from(e.details as Map) : null,
        );
      }
      rethrow;
    } catch (_) {
      _users.resumeCreatingProfile();
      rethrow;
    }
    await _pro.logOut();
    await _auth.signOut();
  }
}

final accountRepositoryProvider = Provider<AccountRepository>(
  (ref) => AccountRepository(
    ref.watch(functionsProvider),
    ref.watch(authRepositoryProvider),
    ref.watch(userRepositoryProvider),
    ref.watch(notificationServiceProvider),
    ref.watch(proServiceProvider),
  ),
);
