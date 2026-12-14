import 'package:expense_tracker/features/auth/session_method.dart';
import 'package:expense_tracker/features/auth/device_lock.dart';
import 'package:expense_tracker/features/page/SettingsPage/settings_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({DeviceLock.key('one'): 'test'});
    DeviceLock.prefs = await SharedPreferences.getInstance();
    DeviceLock.locked.value = null;
    DeviceLock.justEnabled = false;
    SessionMethod.record('one', 'password');
  });
  test(
    'Cùng UID đăng nhập Google không dùng được khóa của phiên mật khẩu',
    () async {
      expect(DeviceLock.enabled('one'), isTrue);
      expect(DeviceLock.enabled('two'), isFalse);
      for (final provider in ['google.com', 'phone', null]) {
        SessionMethod.record('one', provider);
        expect(DeviceLock.enabled('one'), isFalse);
        expect(await DeviceLock.verify('one'), isFalse);
        expect(await DeviceLock.change('one', true), isFalse);
      }
      SessionMethod.record('one', 'password');
      expect(DeviceLock.enabled('one'), isTrue);
    },
  );
  testWidgets('Google không hiện nút bật xác thực', (tester) async {
    SessionMethod.record('one', 'google.com');
    await tester.pumpWidget(
      const MaterialApp(
        home: DeviceLockSettings(uid: 'one', t: SettingsText('vi')),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Bật xác thực'), findsNothing);
    expect(find.textContaining('Chỉ dành cho đăng nhập'), findsOneWidget);
  });
  testWidgets('Không mở nội dung trước khi xác minh và không mở nếu thất bại', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    DeviceLock.justEnabled = true;
    DeviceLock.locked.value = 'one';
    await tester.pumpWidget(
      const ProtectedSession(child: MaterialApp(home: Text('Nội dung riêng'))),
    );
    expect(find.text('Nội dung riêng', skipOffstage: false), findsNothing);
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Đã bật xác thực sinh trắc học'),
      findsOneWidget,
    );
    expect(find.text('Email'), findsOneWidget);
    expect(find.text('Mật khẩu'), findsOneWidget);
    final button = find.byKey(const ValueKey('biometric-login'));
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(find.text('Xác minh chưa thành công'), findsOneWidget);
    expect(find.text('Nội dung riêng'), findsNothing);
    DeviceLock.locked.value = null;
    await tester.pumpAndSettle();
    expect(find.text('Nội dung riêng'), findsOneWidget);
    DeviceLock.locked.value = 'one';
    await tester.pumpAndSettle();
    expect(find.text('Nội dung riêng'), findsNothing);
  });
  testWidgets('Thiết bị không hỗ trợ không thể đăng ký', (tester) async {
    SessionMethod.record('two', 'password');
    expect(DeviceLock.enabled('two'), false);
    await tester.pumpWidget(
      const MaterialApp(
        home: DeviceLockSettings(uid: 'two', t: SettingsText('vi')),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.textContaining('Chưa hỗ trợ.'), 150);
    expect(find.textContaining('Chưa hỗ trợ.'), findsOneWidget);
    expect(find.text('Bật xác thực'), findsNothing);
  });
}
