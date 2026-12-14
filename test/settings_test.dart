import 'package:expense_tracker/features/page/SettingsPage/preferences.dart';
import 'package:expense_tracker/features/page/SettingsPage/pages/DataExportScreen.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/material.dart';

void main() {
  test('Cài đặt độc lập theo tài khoản và giữ lựa chọn cũ', () async {
    SharedPreferences.setMockInitialValues({'hide_balance': true});
    final store = await SharedPreferences.getInstance();
    final first = SettingsPrefs(store, 'one');
    final second = SettingsPrefs(store, 'two');
    expect(first.enabled('hide_balance'), true);
    await first.setFlag('hide_balance', false);
    await first.setUnit('VND');
    expect(SettingsPrefs(store, 'one').enabled('hide_balance'), false);
    expect(second.enabled('hide_balance'), true);
    expect(second.unit, '₫');
    expect(first.unit, 'VND');
    expect(first.enabled('notif_report'), false);
    expect(
      first.reportKey(DateTime(2026, 12)),
      isNot(first.reportKey(DateTime(2027, 12))),
    );
  });
  test('CSV giữ nguyên dấu phẩy, xuống dòng và vô hiệu hóa công thức', () {
    expect(csvCell('Ví "A", B\nC'), '"Ví ""A"", B\nC"');
    expect(csvCell(' =1+2'), '"\' =1+2"');
    expect(csvCell(-50), '"-50"');
    expect(csvCell(null), '""');
    final date = DateTime(2026, 12, 14, 10);
    expect(exportDate(Timestamp.fromDate(date)), date.toIso8601String());
  });
  testWidgets('Chọn đúng màn hình sao lưu và xuất giao dịch', (tester) async {
    for (final backup in [false, true]) {
      await tester.pumpWidget(
        MaterialApp(
          home: DataExportScreen(userId: 'test', backup: backup),
        ),
      );
      expect(
        find.text(backup ? 'Sao lưu JSON' : 'Xuất giao dịch CSV'),
        findsOneWidget,
      );
      expect(
        find.textContaining('Chọn khoảng thời gian'),
        backup ? findsNothing : findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    }
  });
}
