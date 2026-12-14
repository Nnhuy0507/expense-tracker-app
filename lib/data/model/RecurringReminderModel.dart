import 'package:cloud_firestore/cloud_firestore.dart';

enum ReminderRepeat { weekly, monthly, yearly }

class RecurringReminder {
  final String id;
  final String userId;
  final String categoryId;
  final String name;
  final double amount;
  final String walletId;
  final ReminderRepeat repeat;
  final int dueDay;
  final int dueMonth;
  final int remindDaysBefore;
  final bool autoRecordExpense;
  final bool isPaid;
  final DateTime? paidAt;
  final DateTime createdAt;

  /// A recurring reminder is paid only for the cycle containing [paidAt].
  /// Older records without a payment timestamp retain their stored status.
  bool get isPaidThisPeriod => paidIn(DateTime.now());
  DateTime dueIn(DateTime now, [int offset = 0]) {
    if (repeat == ReminderRepeat.weekly)
      return DateTime(
        now.year,
        now.month,
        now.day - now.weekday + dueDay + 7 * offset,
      );
    final yearly = repeat == ReminderRepeat.yearly;
    final start = DateTime(
      now.year + (yearly ? offset : 0),
      yearly ? dueMonth : now.month + offset,
    );
    return DateTime(
      start.year,
      start.month,
      dueDay.clamp(1, DateTime(start.year, start.month + 1, 0).day),
    );
  }

  DateTime nextAlert(DateTime now, {bool justPaid = false}) {
    for (var offset = justPaid || paidIn(now) ? 1 : 0; ; offset++) {
      final due = dueIn(now, offset);
      final alert = DateTime(
        due.year,
        due.month,
        due.day - remindDaysBefore,
        9,
      );
      if (alert.isAfter(now)) return alert;
    }
  }

  bool paidIn(DateTime now) {
    final paymentDate = paidAt;
    if (paymentDate == null) return isPaid;

    switch (repeat) {
      case ReminderRepeat.monthly:
        return paymentDate.year == now.year && paymentDate.month == now.month;
      case ReminderRepeat.yearly:
        return paymentDate.year == now.year;
      case ReminderRepeat.weekly:
        DateTime weekStart(DateTime date) {
          final day = DateTime(date.year, date.month, date.day);
          return DateTime(day.year, day.month, day.day - day.weekday + 1);
        }
        return weekStart(paymentDate) == weekStart(now);
    }
  }

  const RecurringReminder({
    required this.id,
    required this.userId,
    required this.categoryId,
    required this.name,
    required this.amount,
    required this.walletId,
    required this.repeat,
    required this.dueDay,
    required this.dueMonth,
    required this.remindDaysBefore,
    required this.autoRecordExpense,
    required this.isPaid,
    required this.paidAt,
    required this.createdAt,
  });

  factory RecurringReminder.fromJson(Map<String, dynamic> data, String id) {
    DateTime? readDate(dynamic value) => value is Timestamp
        ? value.toDate()
        : value is String
        ? DateTime.tryParse(value)
        : null;
    return RecurringReminder(
      id: id,
      userId: data['userId'] as String? ?? '',
      categoryId: data['categoryId'] as String? ?? '',
      name: data['name'] as String? ?? '',
      amount: (data['amount'] as num?)?.toDouble() ?? 0,
      walletId: data['walletId'] as String? ?? '',
      repeat: ReminderRepeat.values.firstWhere(
        (item) => item.name == data['repeat'],
        orElse: () => ReminderRepeat.monthly,
      ),
      dueDay: (data['dueDay'] as num?)?.toInt() ?? 1,
      dueMonth: (data['dueMonth'] as num?)?.toInt() ?? 1,
      remindDaysBefore: (data['remindDaysBefore'] as num?)?.toInt() ?? 0,
      autoRecordExpense: data['autoRecordExpense'] as bool? ?? false,
      isPaid: data['isPaid'] as bool? ?? false,
      paidAt: readDate(data['paidAt']),
      createdAt: readDate(data['createdAt']) ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() => {
    'userId': userId,
    'categoryId': categoryId,
    'name': name,
    'amount': amount,
    'walletId': walletId,
    'repeat': repeat.name,
    'dueDay': dueDay,
    'dueMonth': dueMonth,
    'remindDaysBefore': remindDaysBefore,
    'autoRecordExpense': autoRecordExpense,
    'isPaid': isPaid,
    'paidAt': paidAt == null ? null : Timestamp.fromDate(paidAt!),
    'createdAt': Timestamp.fromDate(createdAt),
  };
}
