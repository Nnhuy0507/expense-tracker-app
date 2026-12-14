import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:expense_tracker/features/page/SettingsPage/monthly_report.dart';
import 'package:expense_tracker/features/page/SettingsPage/settings_text.dart';
import 'package:expense_tracker/features/page/SettingsPage/preferences.dart';
import 'package:expense_tracker/features/page/SettingsPage/pages/display_options.dart';
import 'package:expense_tracker/features/page/SettingsPage/pages/account_form.dart';
import 'package:expense_tracker/features/page/SettingsPage/pages/help_session.dart';
import 'package:expense_tracker/data/model/TransactionModel.dart';

void main() {
  test(
    'Bắt đầu tháng sau, báo một lần theo tài khoản và dừng khi tắt',
    () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = SettingsPrefs(await SharedPreferences.getInstance(), 'u');
      final now = DateTime(2026, 12, 31);
      final jan = DateTime(2027);
      await prefs.setReports(true, now);
      expect(prefs.reportDue(now), false);
      expect(prefs.reportDue(jan), true);
      await prefs.store.setBool(prefs.reportKey(jan), true);
      expect(prefs.reportDue(DateTime(2027, 1, 23)), false);
      expect(prefs.reportDue(DateTime(2027, 2)), true);
      await prefs.setReports(false, jan);
      expect(prefs.reportDue(DateTime(2027, 2)), false);
    },
  );
  test('Báo cáo tháng trước bỏ giao dịch chuyển ví và tháng khác', () {
    TransactionModel item(TransactionType type, DateTime day) =>
        TransactionModel(
          id: 'id',
          userId: 'u',
          categoryId: 'c',
          walletId: 'w',
          amount: 100,
          type: type,
          date: day,
          createdAt: day,
          updatedAt: day,
        );
    final dec = DateTime(2026, 12);
    final data = MonthlyReport.previous(DateTime(2027, 1, 1), [
      item(TransactionType.income, dec),
      item(TransactionType.expense, DateTime(2026, 12, 31, 23, 59)),
      item(TransactionType.transfer, dec),
      item(TransactionType.income, DateTime(2027)),
    ]);
    expect(data.period, '12/2026');
    expect(data.count, 2);
    expect(data.income, 100);
    expect(data.expense, 100);
  });
  test('Tỷ giá và định dạng', () {
    expect(money(1000000, 'USD', 25000), '40.00 USD');
    expect(money(-250000, '₫', 1), '-250.000 ₫');
  });
  test('Kiểm tra hồ sơ và mật khẩu', () {
    expect(validPhone('+84 912 345 678'), true);
    expect(validPhone('a123456789'), false);
    expect(validPassword('abcdefgh', 'abcdefgh'), false);
    expect(validPassword('a', '1234567'), false);
    expect(validPassword('a', '12345678'), true);
  });
  testWidgets('Xem trang báo cáo mẫu và đóng', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (ctx) => Scaffold(
            body: TextButton(
              onPressed: () => showReport(ctx, const SettingsText('vi')),
              child: const Text('test'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('test'));
    await tester.pumpAndSettle();
    expect(find.text('5.550.000 ₫'), findsOneWidget);
    await tester.tap(find.text('Đóng'));
    await tester.pumpAndSettle();
    expect(find.text('5.550.000 ₫'), findsNothing);
  });
  testWidgets('Đổi ngôn ngữ của trang cài đặt', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = SettingsPrefs(await SharedPreferences.getInstance(), 'test');
    await tester.pumpWidget(
      MaterialApp(home: DisplayOptions(prefs: prefs, language: true)),
    );
    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();
    expect(find.text('Save changes'), findsOneWidget);
  });
  testWidgets('Tìm câu hỏi hỗ trợ', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: HelpPage(t: SettingsText('vi'))),
    );
    await tester.enterText(find.byType(TextField), 'sinh trắc');
    await tester.pumpAndSettle();
    expect(find.text('Xác thực sinh trắc học'), findsOneWidget);
    expect(find.text('Đổi mật khẩu'), findsNothing);
  });
}
