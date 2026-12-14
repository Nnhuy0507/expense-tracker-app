import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

/// Lỗi trả về từ server OTP, kèm thông báo tiếng Việt để hiển thị.
class PasswordResetException implements Exception {
  final String message;
  final int? retryAfterSeconds;
  PasswordResetException(this.message, {this.retryAfterSeconds});

  @override
  String toString() => message;
}

/// Gọi server OTP (thư mục otp-server/, chạy trên Vercel) để
/// gửi mã 6 số qua email và đặt lại mật khẩu.
class PasswordResetService {
  PasswordResetService._();

  /// Đặt trong api_keys.json, ví dụ: `"OTP_SERVER_URL": "https://ten-project.vercel.app"`
  static const String _baseUrl = String.fromEnvironment('OTP_SERVER_URL');

  static bool get isConfigured => _baseUrl.isNotEmpty;

  /// Gửi mã. Trả về số giây phải chờ trước khi được gửi lại.
  static Future<int> sendCode(String email) async {
    final data = await _post('send-code', {'email': email});
    return (data['resendAfterSeconds'] as num?)?.toInt() ?? 60;
  }

  static Future<void> verifyCode(String email, String code) async {
    await _post('verify-code', {'email': email, 'code': code});
  }

  static Future<void> resetPassword(String email, String code, String newPassword) async {
    await _post('reset-password', {
      'email': email,
      'code': code,
      'newPassword': newPassword,
    });
  }

  static Future<Map<String, dynamic>> _post(String path, Map<String, dynamic> body) async {
    if (!isConfigured) {
      throw PasswordResetException('Chưa cấu hình máy chủ gửi mã (OTP_SERVER_URL)');
    }
    final base = _baseUrl.endsWith('/') ? _baseUrl.substring(0, _baseUrl.length - 1) : _baseUrl;
    http.Response res;
    try {
      res = await http
          .post(
            Uri.parse('$base/api/$path'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(body),
          )
          // Vercel có thể mất vài giây để "khởi động" lần gọi đầu
          .timeout(const Duration(seconds: 25));
    } on TimeoutException {
      throw PasswordResetException('Máy chủ phản hồi quá lâu, vui lòng thử lại');
    } catch (_) {
      throw PasswordResetException('Không có kết nối mạng');
    }

    Map<String, dynamic> data = {};
    try {
      data = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
    } catch (_) {}

    if (res.statusCode >= 200 && res.statusCode < 300) return data;
    throw PasswordResetException(
      data['error']?.toString() ?? 'Có lỗi xảy ra (mã ${res.statusCode})',
      retryAfterSeconds: (data['retryAfter'] as num?)?.toInt(),
    );
  }
}
