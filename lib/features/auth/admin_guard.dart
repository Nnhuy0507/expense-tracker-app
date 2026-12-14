import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../data/repositories/prefs/UserPrefsService.dart';

/// Ngăn tài khoản quản trị (`Admins/{uid}`) đăng nhập vào ứng dụng người dùng.
class AdminGuard {
  AdminGuard._();

  static const String blockedMessage =
      'Tài khoản quản trị không thể đăng nhập ở ứng dụng người dùng. Vui lòng dùng trang quản trị.';

  static Future<bool> isAdminUid(String uid) async {
    try {
      final doc = await FirebaseFirestore.instance
          .collection('Admins')
          .doc(uid)
          .get()
          .timeout(const Duration(seconds: 5));
      return doc.exists;
    } catch (_) {
      return false;
    }
  }

  /// Nếu [uid] là admin thì đăng xuất, xoá phiên cục bộ và trả về `true`.
  static Future<bool> blockIfAdmin(String uid) async {
    if (!await isAdminUid(uid)) return false;
    await FirebaseAuth.instance.signOut();
    await UserPrefsService.clearUser();
    return true;
  }
}
