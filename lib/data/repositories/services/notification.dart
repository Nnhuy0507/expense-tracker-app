import '../../model/RecurringReminderModel.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;

  NotificationService._internal();
  int _reminderNotificationId(String id) {
    var hash = 0;
    for (final unit in id.codeUnits) {
      hash = (hash * 31 + unit) & 0x7fffffff;
    }
    return hash;
  }

  final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
      FlutterLocalNotificationsPlugin();

  Future<void> init() async {
    if (kIsWeb ||
        ![
          TargetPlatform.android,
          TargetPlatform.iOS,
        ].contains(defaultTargetPlatform))
      return;

    tz_data.initializeTimeZones();
    // The app currently targets Vietnamese users and displays VND throughout.
    tz.setLocalLocation(tz.getLocation('Asia/Ho_Chi_Minh'));

    // 🔐 xin quyền
    await FirebaseMessaging.instance.requestPermission();

    // 📱 init local notification
    const AndroidInitializationSettings androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');

    const InitializationSettings settings = InitializationSettings(
      android: androidSettings,
      iOS: DarwinInitializationSettings(),
    );

    await flutterLocalNotificationsPlugin.initialize(settings: settings);

    // 🎯 lắng nghe foreground
    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      _showNotification(message);
    });

    // 👉 click khi app background
    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
      print("User click notification");
    });
  }

  Future<void> scheduleRecurringReminder(
    RecurringReminder item, {
    bool justPaid = false,
  }) async {
    if (kIsWeb ||
        ![
          TargetPlatform.android,
          TargetPlatform.iOS,
        ].contains(defaultTargetPlatform))
      return;
    final id = item.id;
    final title = 'Nhắc thanh toán: ' + item.name;
    final body =
        item.amount.toStringAsFixed(0) +
        ' đ · ' +
        (item.remindDaysBefore == 0
            ? 'Hôm nay đến hạn'
            : 'Nhắc trước ' + item.remindDaysBefore.toString() + ' ngày');
    final repeat = item.repeat.name;
    final now = tz.TZDateTime.now(tz.local);
    final alert = item.nextAlert(
      DateTime(now.year, now.month, now.day, now.hour, now.minute),
      justPaid: justPaid,
    );
    final scheduled = tz.TZDateTime(
      tz.local,
      alert.year,
      alert.month,
      alert.day,
      9,
    );
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        'recurring_reminders',
        'Nhắc nhở định kì',
        channelDescription: 'Nhắc các khoản chi định kì sắp đến hạn',
        importance: Importance.high,
        priority: Priority.high,
      ),
      iOS: DarwinNotificationDetails(),
    );
    final notificationId = _reminderNotificationId(id);
    await flutterLocalNotificationsPlugin.zonedSchedule(
      id: notificationId,
      title: title,
      body: body,
      scheduledDate: scheduled,
      notificationDetails: details,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: switch (repeat) {
        'weekly' => DateTimeComponents.dayOfWeekAndTime,
        'yearly' => DateTimeComponents.dateAndTime,
        _ => DateTimeComponents.dayOfMonthAndTime,
      },
    );
  }

  Future<void> cancelReminder(String id) async {
    if (kIsWeb) return;
    await flutterLocalNotificationsPlugin.cancel(
      id: _reminderNotificationId(id),
    );
  }

  void _showNotification(RemoteMessage message) {
    const AndroidNotificationDetails androidDetails =
        AndroidNotificationDetails(
          'channel_id',
          'channel_name',
          importance: Importance.max,
          priority: Priority.high,
        );

    const NotificationDetails details = NotificationDetails(
      android: androidDetails,
    );

    flutterLocalNotificationsPlugin.show(
      id: DateTime.now().millisecondsSinceEpoch ~/ 1000, // 👈 QUAN TRỌNG
      title: message.notification?.title ?? "No title",
      body: message.notification?.body ?? "No body",
      notificationDetails: details,
    );
  }

  Future<String?> getToken() async {
    return await FirebaseMessaging.instance.getToken();
  }
}
