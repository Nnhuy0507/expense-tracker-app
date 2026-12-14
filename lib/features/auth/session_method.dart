import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

/// Use the provider of this sign-in, since a user can link multiple providers.
class SessionMethod {
  static final passwordUid = ValueNotifier<String?>(null);
  static String? _knownUid;
  static bool unknown(String uid) => uid != _knownUid;
  static int _revision = 0;
  static bool allows(String uid) => uid.isNotEmpty && passwordUid.value == uid;

  static void record(String? uid, String? provider) {
    _revision++;
    _knownUid = provider == null ? null : uid;
    passwordUid.value = provider == 'password' ? uid : null;
  }

  static Future<String?> providerFor(User user) async {
    try {
      final token = await user.getIdTokenResult();
      return token.signInProvider ??
          token.claims?['firebase']?['sign_in_provider'] as String?;
    } catch (_) {
      return null;
    }
  }

  static Future<void> restore(User? user) async {
    final revision = ++_revision;
    if (user == null) {
      record(null, null);
      return;
    }
    final provider = await providerFor(user);
    if (revision != _revision ||
        FirebaseAuth.instance.currentUser?.uid != user.uid)
      return;
    record(user.uid, provider);
  }

  static Future<bool> confirm(String uid) async {
    if (!allows(uid)) return false;
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.uid != uid) return false;
    final provider = await providerFor(user);
    return provider == 'password' &&
        allows(uid) &&
        FirebaseAuth.instance.currentUser?.uid == uid;
  }
}
