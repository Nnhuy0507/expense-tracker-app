import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/data/model/RecurringReminderModel.dart';

void main() {
  RecurringReminder sample(
    String repeat,
    int day, {
    int month = 2,
    int before = 0,
    String? paid,
  }) => RecurringReminder.fromJson({
    'repeat': repeat,
    'dueDay': day,
    'dueMonth': month,
    'remindDaysBefore': before,
    'paidAt': paid,
    'isPaid': paid != null,
  }, 'test');
  test('Due today remains visible, month end restores the original day', () {
    final r = sample('monthly', 31);
    expect(r.dueIn(DateTime(2026, 2, 28)), DateTime(2026, 2, 28));
    expect(r.dueIn(DateTime(2026, 2, 28), 1), DateTime(2026, 3, 31));
    expect(r.dueIn(DateTime(2028, 2)), DateTime(2028, 2, 29));
  });
  test('Payments reset on Monday across year boundaries', () {
    final r = sample('weekly', 1, paid: '2026-12-31');
    expect(r.paidIn(DateTime(2027, 1, 3)), isTrue);
    expect(r.paidIn(DateTime(2027, 1, 4)), isFalse);
    expect(r.dueIn(DateTime(2027, 1, 3)), DateTime(2026, 12, 28));
  });
  test('Paid monthly reminder schedules next period with advance notice', () {
    final r = sample('monthly', 1, before: 3, paid: '2026-12-01');
    expect(r.nextAlert(DateTime(2026, 12, 15)), DateTime(2026, 12, 29, 9));
    expect(r.paidIn(DateTime(2027, 1, 1)), isFalse);
  });
  test('Leap day and same day notification at 9', () {
    final r = sample('yearly', 29);
    expect(r.nextAlert(DateTime(2027, 2, 28, 8)), DateTime(2027, 2, 28, 9));
    expect(r.nextAlert(DateTime(2027, 2, 28, 10)), DateTime(2028, 2, 29, 9));
  });
}
