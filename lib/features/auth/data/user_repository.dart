import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/firebase/converters.dart';
import '../../../core/firebase/firebase_providers.dart';
import '../domain/app_user.dart';
import 'auth_repository.dart';

class UserRepository {
  UserRepository(this._db, this._auth);

  final FirebaseFirestore _db;
  final FirebaseAuth _auth;

  /// The account being deleted; its profile must not come back.
  String? _deletingUid;

  DocumentReference<Map<String, dynamic>> _doc(String uid) => _db.collection('users').doc(uid);

  /// While the account is deleted, the server removes the profile before the
  /// sign-in itself, and the phone's sign-in stays valid for a while. Without
  /// this, [watch] would see the missing profile and write it again.
  void stopCreatingProfile(String uid) => _deletingUid = uid;

  /// Deletion failed or was refused: the account is still there.
  void resumeCreatingProfile() => _deletingUid = null;

  /// Streams the profile, creating it on first sign-in.
  Stream<AppUser?> watch(String uid) async* {
    await for (final snap in _doc(uid).snapshots()) {
      // A doc without createdAt holds only the registration name (see
      // setDisplayName) and still needs the default fields.
      if (!snap.exists || !snap.data()!.containsKey('createdAt')) {
        if (!snap.metadata.isFromCache && uid != _deletingUid) await _create(uid);
        continue;
      }
      yield AppUser.fromJson(docWithId(snap));
    }
  }

  Future<void> _create(String uid) async {
    final user = _auth.currentUser;
    final fallbackName = user?.email?.split('@').first ?? '';
    final ref = _doc(uid);
    await _db.runTransaction((tx) async {
      final existing = (await tx.get(ref)).data();
      if (existing != null && existing.containsKey('createdAt')) return;
      final savedName = existing?['displayName'] as String?;
      tx.set(ref, {
      'displayName': (savedName?.trim().isNotEmpty ?? false)
          ? savedName!.trim()
          : (user?.displayName?.trim().isNotEmpty ?? false)
              ? user!.displayName!.trim()
              : fallbackName,
      'avatarEmoji': '🙂',
      'locale': 'tr',
      // Rules forbid touching householdIds on update; it defaults to [] anyway.
      if (existing == null) 'householdIds': <String>[],
      'fcmTokens': <String>[],
      'notificationPrefs': <String, bool>{},
      'createdAt': Timestamp.now(),
      });
    });
  }

  /// Sets the name chosen at registration; safe before or after [_create].
  Future<void> setDisplayName(String uid, String name) =>
      _doc(uid).set({'displayName': name.trim()}, SetOptions(merge: true));

  /// Updates the profile and the public copy in every household.
  Future<void> updateProfile(
    AppUser user, {
    required String displayName,
    required String avatarEmoji,
    String? iban,
  }) async {
    final batch = _db.batch();
    batch.update(_doc(user.id), {
      'displayName': displayName,
      'avatarEmoji': avatarEmoji,
      'iban': iban,
    });
    for (final hid in user.householdIds) {
      batch.update(_db.doc('households/$hid/members/${user.id}'), {
        'displayName': displayName,
        'avatarEmoji': avatarEmoji,
        'iban': iban,
      });
    }
    await batch.commit();
  }

  Future<void> setLocale(String uid, String locale) =>
      _doc(uid).update({'locale': locale});

  Future<void> setNotificationPref(String uid, String kind, bool enabled) =>
      _doc(uid).update({'notificationPrefs.$kind': enabled});

  Future<void> addFcmToken(String uid, String token) =>
      _doc(uid).update({'fcmTokens': FieldValue.arrayUnion([token])});

  Future<void> removeFcmToken(String uid, String token) =>
      _doc(uid).update({'fcmTokens': FieldValue.arrayRemove([token])});
}

final userRepositoryProvider = Provider<UserRepository>(
  (ref) => UserRepository(ref.watch(firestoreProvider), ref.watch(firebaseAuthProvider)),
);

final userProfileProvider = StreamProvider<AppUser?>((ref) {
  final uid = ref.watch(currentUidProvider);
  if (uid == null) return Stream.value(null);
  return ref.watch(userRepositoryProvider).watch(uid);
});
