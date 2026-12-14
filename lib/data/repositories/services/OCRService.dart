import 'dart:convert';
import 'dart:math' as math;

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:image/image.dart' as pkg_img;

class ReceiptScanException implements Exception {
  final String message;
  const ReceiptScanException(this.message);
}

class ReceiptAIService {
  static const _apiKey = String.fromEnvironment('OCR_SPACE_API_KEY');
  static const _apiUrl = 'https://api.ocr.space/parse/image';
  static const _webUrl =
      'https://expense-tracker-groq.expense-tracker-40788.workers.dev/receipt';

  Future<Map<String, dynamic>> scanReceipt(Uint8List imageBytes) async {
    final decoded = pkg_img.decodeImage(imageBytes);
    if (decoded == null) {
      throw const ReceiptScanException('Không đọc được ảnh. Hãy chọn ảnh JPG hoặc PNG.');
    }
    final oriented = pkg_img.bakeOrientation(decoded);
    final scale = math.min(1100 / oriented.width, 2200 / oriented.height);
    final resized = scale < 1
        ? pkg_img.copyResize(oriented, width: math.max(1, (oriented.width * scale).round()))
        : oriented;
    final jpeg = pkg_img.encodeJpg(resized, quality: 82);
    if (jpeg.length > 900000) {
      throw const ReceiptScanException('Ảnh quá lớn. Hãy cắt gọn ảnh quanh hóa đơn rồi thử lại.');
    }

    final text = kIsWeb ? await _scanOnWeb(jpeg) : await _scanNatively(jpeg);
    if (text.trim().isEmpty) {
      throw const ReceiptScanException('Không đọc được chữ. Hãy chụp rõ và đủ sáng rồi thử lại.');
    }
    return {
      'total': _extractTotalAmount(text).toInt(),
      'categoryId': _guessCategoryId(text),
      'date': DateTime.now().toString(),
    };
  }

  Future<String> _scanOnWeb(Uint8List jpeg) async {
    final token = await FirebaseAuth.instance.currentUser?.getIdToken();
    if (token == null) {
      throw const ReceiptScanException('Hãy đăng nhập lại để quét hóa đơn.');
    }
    final response = await http.post(
      Uri.parse(_webUrl),
      headers: {'Authorization': 'Bearer $token', 'Content-Type': 'image/jpeg'},
      body: jpeg,
    ).timeout(const Duration(seconds: 35));
    if (response.statusCode == 200) {
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      return data['text'] as String? ?? '';
    }
    if (response.statusCode == 422) return '';
    throw ReceiptScanException(switch (response.statusCode) {
      401 => 'Phiên đăng nhập đã hết hạn. Hãy đăng nhập lại để quét hóa đơn.',
      413 => 'Ảnh quá lớn. Hãy cắt gọn ảnh quanh hóa đơn rồi thử lại.',
      429 => 'Bạn đã quét nhiều ảnh liên tiếp. Hãy thử lại sau một phút.',
      _ => 'Dịch vụ đọc hóa đơn tạm thời chưa phản hồi. Hãy thử lại sau.',
    });
  }

  Future<String> _scanNatively(Uint8List jpeg) async {
    if (_apiKey.isEmpty) {
      throw const ReceiptScanException('Bản ứng dụng này chưa được cấu hình quét hóa đơn.');
    }
    final request = http.MultipartRequest('POST', Uri.parse(_apiUrl))
      ..headers['apikey'] = _apiKey
      ..fields.addAll({'language': 'auto', 'OCREngine': '2'})
      ..files.add(http.MultipartFile.fromBytes('file', jpeg, filename: 'receipt.jpg'));
    final response = await request.send().then(http.Response.fromStream)
        .timeout(const Duration(seconds: 35));
    if (response.statusCode != 200) {
      throw const ReceiptScanException('Dịch vụ đọc hóa đơn tạm thời chưa phản hồi.');
    }
    final data = jsonDecode(utf8.decode(response.bodyBytes));
    if (data['IsErroredOnProcessing'] == true) {
      throw const ReceiptScanException('Dịch vụ OCR chưa xử lý được ảnh này.');
    }
    final results = data['ParsedResults'] as List?;
    return results == null || results.isEmpty ? '' : results.first['ParsedText'] as String? ?? '';
  }

  double _extractTotalAmount(String text) {
    final lines = text.toLowerCase().split(RegExp(r'\r?\n'));
    final labels = [
      RegExp(r'\b(?:tổng thanh toán|tong thanh toan|cần thanh toán|can thanh toan|grand total|amount due|total due)\b'),
      RegExp(r'\b(?:tổng tiền|tong tien|tổng cộng|tong cong|total|thanh toán|thanh toan)\b'),
    ];
    final amountPattern = RegExp(
      r'^\s*[:=]?\s*(\$|₫|đ|vnd|vnđ)?\s*((?:\d{1,3}(?:[., ]\d{3})+|\d+)(?:[.,]\d{2})?)\s*(₫|đ|vnd|vnđ)?\s*$',
    );
    double? parseAmount(String token) => double.tryParse(
      token.replaceFirst(RegExp(r'[.,]\d{2}$'), '').replaceAll(RegExp(r'[., ]'), ''),
    );
    final dongAmounts = <double>{};
    for (final line in lines) {
      final match = amountPattern.firstMatch(line);
      if (match == null || match.group(1) == r'$') continue;
      if (match.group(1) == null && match.group(3) == null) continue;
      final amount = parseAmount(match.group(2)!);
      if (amount != null) dongAmounts.add(amount);
    }

    for (final label in labels) {
      for (var index = lines.length - 1; index >= 0; index--) {
        final line = lines[index].trim();
        if (RegExp(r'^(?:sub\s*total|tạm tính|tam tinh)\b').hasMatch(line)) continue;
        final match = label.firstMatch(line);
        if (match == null) continue;
        var value = line.substring(match.end).trim();
        if (RegExp(r'^[:=]?$').hasMatch(value) && index + 1 < lines.length) {
          value = lines[index + 1];
        }
        final amountMatch = amountPattern.firstMatch(value);
        if (amountMatch == null) continue;
        final amount = parseAmount(amountMatch.group(2)!);
        if (amountMatch.group(1) == r'$' && !dongAmounts.contains(amount)) continue;
        if (amount != null && amount.isFinite && amount > 0) return amount;
      }
    }
    return 0;
  }

  String _guessCategoryId(String text) {
    String lower = text.toLowerCase();

    // 1. Nhóm Ăn uống (ID: 1)
    if (lower.contains('cơm') || lower.contains('nước') || lower.contains('food') ||
        lower.contains('cafe') || lower.contains('nướng') || lower.contains('lẩu')) {
      return '1';
    }

    // 2. Nhóm Shopping / Siêu thị (ID: 2 hoặc 9)
    if (lower.contains('mart') || lower.contains('siêu thị') || lower.contains('vinmart') || lower.contains('co.op')) {
      return '2';
    }

    // 3. Nhóm Di chuyển (ID: 3)
    if (lower.contains('xăng') || lower.contains('grab') || lower.contains('be ') || lower.contains('vận tải')) {
      return '3';
    }
    // 5. Nhóm Giải Trí (ID: 5)
    if (lower.contains('bia') || lower.contains('giờ') || lower.contains('garden') || lower.contains('tiger') || lower.contains('snack')) {
      return '5';
    }
    // 4. Nhóm Điện tử (ID: 20)
    if (lower.contains('điện thoại') || lower.contains('thẻ cào') || lower.contains('phụ kiện') || lower.contains('📱')) {
      return '20';
    }

    // 5. Nhóm Hóa đơn (ID: 9)
    if (lower.contains('điện') || lower.contains('nước') || lower.contains('internet') || lower.contains('viettel')) {
      return '9';
    }

    // Mặc định trả về ID '1' (Ăn uống) hoặc một ID chung nào đó nếu không khớp
    return '1';
  }

}
