import 'package:expense_tracker/features/auth/screens/ForgotPasswordScreen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget app(Widget child) => ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, _) => MaterialApp(home: child),
      );

  testWidgets('Màn hình OTP kiểm tra email trước khi gửi', (tester) async {
    await tester.pumpWidget(
      app(const ForgotPasswordScreen(initialEmail: 'test@example.com')),
    );
    await tester.pumpAndSettle();

    expect(find.text('test@example.com'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'email-khong-hop-le');
    await tester.tap(find.text('Gửi mã xác nhận'));
    await tester.pump();

    expect(find.text('Email không hợp lệ'), findsOneWidget);
  });
}
