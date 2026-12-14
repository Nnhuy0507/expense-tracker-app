import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:expense_tracker/features/page/SettingsPage/avatar.dart';
import 'package:expense_tracker/features/page/SettingsPage/exchange_rates.dart';
import 'package:expense_tracker/features/page/SettingsPage/settings_text.dart';
import 'package:expense_tracker/features/page/SettingsPage/pages/activity_page.dart';
import 'package:expense_tracker/features/page/SettingsPage/pages/display_options.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:expense_tracker/features/page/SettingsPage/preferences.dart';

void main() {
  test('Chấp nhận ảnh đúng 20 MB, từ chối khi vượt một byte', () {
    final padded = Uint8List(20 * 1024 * 1024 + 1);
    padded.setAll(0, img.encodeJpg(img.Image(width: 32, height: 32)));
    final limit = Uint8List.sublistView(padded, 0, padded.length - 1);
    expect(img.decodeJpg(avatarJpeg(limit))!.width, 256);
    expect(() => avatarJpeg(padded), throwsFormatException);
  });
  test('Ảnh đại diện vuông, đọc được JPG và PNG, từ chối dữ liệu lỗi', () {
    final photo = img.Image(width: 480, height: 260);
    for (final data in [img.encodeJpg(photo), img.encodePng(photo)]) {
      final avatar = img.decodeJpg(avatarJpeg(data))!;
      expect(avatar.width, 256);
      expect(avatar.height, 256);
    }
    expect(() => avatarJpeg(Uint8List(20)), throwsFormatException);
  });
  test('Lịch sử ví, thu chi và ví cũ không có ngày', () {
    final list = Activity.build(
      [
        {
          'id': 'a',
          'name': 'Tiền mặt',
          'balance': 250,
          'openingBalance': 100,
          'createdAt': '2026-01-01T12:05:00',
        },
        {'id': 'b', 'name': 'Cũ', 'balance': 999},
      ],
      [
        {
          'walletId': 'a',
          'type': 'income',
          'note': 'Lương',
          'categoryId': '1',
          'amount': 200,
          'createdAt': '2026-01-02T08:00:00',
        },
        {
          'walletId': 'a',
          'type': 'expense',
          'note': 'Bữa trưa',
          'categoryId': '2',
          'amount': 50,
          'createdAt': '2026-01-02T12:00:00',
        },
      ],
      {'1': 'Công việc', '2': 'Ăn uống'},
      const SettingsText('vi'),
    );
    expect(list.first.title, 'Bữa trưa');
    expect(list.first.detail, contains('Ăn uống'));
    expect(list[1].kind, 'Thu nhập');
    expect(list[2].amount, 100);
    expect(list[3].time, isNull);
    expect(list.last.detail, 'Số dư hiện tại');
  });
  test('Tự đổi tỷ giá, không dùng hệ số 1 khi chưa có dữ liệu', () async {
    SharedPreferences.setMockInitialValues({});
    final store = await SharedPreferences.getInstance();
    final prefs = SettingsPrefs(store, 'a');
    await prefs.setUnit('USD');
    expect(prefs.unit, '₫');
    final rates = {
      for (final code in ExchangeRates.codes) code.toLowerCase(): 0.00004,
    };
    final json = jsonEncode({'date': '2026-12-13', 'vnd': rates});
    await store.setString(ExchangeRates.cacheKey, json);
    expect(prefs.unit, 'USD');
    expect(money(1000000, prefs.unit, prefs.rate), '40.00 USD');
    expect(
      () => ExchangeRates.parse('{"date":"2026-12-13","vnd":{"usd":0}}'),
      throwsFormatException,
    );
  });
  test('Tiếng Trung giản thể', () {
    const t = SettingsText('zh');
    expect(t('Cài đặt'), '设置');
    expect(t('Xem thông báo'), '查看通知');
    expect(t('Tải ảnh lên'), '上传照片');
  });
}
