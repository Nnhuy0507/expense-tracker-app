import 'package:flutter/foundation.dart';
import 'package:permission_handler/permission_handler.dart';

class PermissionService {
  static Future<void> requestAllPermissions() async {
    if (kIsWeb) return;

    final permissions = <Permission>[Permission.camera];

    final statuses = await permissions.request();

    for (final entry in statuses.entries) {
      debugPrint('${entry.key}: ${entry.value}');
    }

    if (statuses.values.any((status) => status.isPermanentlyDenied)) {
      await openAppSettings();
    }
  }
}