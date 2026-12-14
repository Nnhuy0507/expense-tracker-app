import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../settings_text.dart';
import 'display_options.dart';

DateTime? activityDate(dynamic value) {
  if (value is Timestamp) return value.toDate().toLocal();
  return DateTime.tryParse(value?.toString() ?? '')?.toLocal();
}

String activityTime(DateTime date) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(date.hour)}:${two(date.minute)} · ${two(date.day)}/${two(date.month)}/${date.year}';
}

class Activity {
  final String kind, title, detail;
  final DateTime? time;
  final double amount;
  const Activity(this.kind, this.title, this.detail, this.time, this.amount);
  static List<Activity> build(
    List<Map<String, dynamic>> wallets,
    List<Map<String, dynamic>> transactions,
    Map<String, String> categories,
    SettingsText t,
  ) {
    final names = {for (final w in wallets) w['id']: w['name']};
    final rows = <Activity>[];
    for (final w in wallets) {
      final opening = w['openingBalance'];
      rows.add(
        Activity(
          'Ví mới',
          w['name'] ?? '—',
          t(opening == null ? 'Số dư hiện tại' : 'Số dư ban đầu'),
          activityDate(w['createdAt']),
          ((opening ?? w['balance'] ?? 0) as num).toDouble(),
        ),
      );
    }
    for (final tx in transactions) {
      final kind = switch (tx['type']) {
        'income' => 'Thu nhập',
        'transfer' => 'Chuyển ví',
        _ => 'Chi tiêu',
      };
      final category = categories[tx['categoryId']];
      final note = tx['note']?.toString().trim() ?? '';
      final date = activityDate(tx['date']);
      final time = activityDate(tx['createdAt']) ?? date;
      final wallet = names[tx['walletId']] ?? t('Ví không còn trong danh sách');
      final detail = [
        if (category != null && note.isNotEmpty) category,
        wallet,
        if (date != null && time != null && !DateUtils.isSameDay(date, time))
          t('Ngày giao dịch') + ' · ' + activityTime(date),
      ].join(' · ');
      rows.add(
        Activity(
          kind,
          note.isNotEmpty ? note : category ?? t(kind),
          detail,
          time,
          ((tx['amount'] ?? 0) as num).toDouble(),
        ),
      );
    }
    rows.sort(
      (a, b) => (b.time?.millisecondsSinceEpoch ?? -1).compareTo(
        a.time?.millisecondsSinceEpoch ?? -1,
      ),
    );
    return rows;
  }
}

class ActivityPage extends StatefulWidget {
  final String uid;
  final SettingsText t;
  final Map<String, String> categories;
  const ActivityPage({
    super.key,
    required this.uid,
    required this.t,
    required this.categories,
  });
  @override
  State<ActivityPage> createState() => _ActivityPageState();
}

class _ActivityPageState extends State<ActivityPage> {
  String filter = 'Tất cả';
  late Future<List<Activity>> data = load();
  Future<List<Activity>> load() async {
    final lists = await Future.wait(
      ['Wallets', 'Transactions'].map((name) async {
        final result = await FirebaseFirestore.instance
            .collection(name)
            .where('userId', isEqualTo: widget.uid)
            .get();
        return result.docs.map((doc) => {...doc.data(), 'id': doc.id}).toList();
      }),
    );
    return Activity.build(lists[0], lists[1], widget.categories, widget.t);
  }

  void refresh() => setState(() => data = load());
  @override
  Widget build(BuildContext context) {
    final t = widget.t;
    return Scaffold(
      appBar: AppBar(
        title: Text(t('Thông báo')),
        actions: [
          IconButton(
            onPressed: refresh,
            tooltip: t('Cập nhật'),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: Column(
              children: [
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  child: Row(
                    children: [
                      for (final key in [
                        'Tất cả',
                        'Ví mới',
                        'Chi tiêu',
                        'Thu nhập',
                        'Chuyển ví',
                      ])
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text(t(key)),
                            selected: filter == key,
                            onSelected: (_) => setState(() => filter = key),
                          ),
                        ),
                    ],
                  ),
                ),
                Expanded(
                  child: FutureBuilder<List<Activity>>(
                    future: data,
                    builder: (context, snapshot) {
                      if (snapshot.hasError)
                        return Center(
                          child: FilledButton(
                            onPressed: refresh,
                            child: Text(t('Thử lại')),
                          ),
                        );
                      if (snapshot.connectionState != ConnectionState.done)
                        return const Center(child: CircularProgressIndicator());
                      final rows = snapshot.requireData
                          .where((a) => filter == 'Tất cả' || filter == a.kind)
                          .toList();
                      if (rows.isEmpty)
                        return Center(child: Text(t('Chưa có thông báo')));
                      return ListView.builder(
                        padding: const EdgeInsets.fromLTRB(14, 0, 14, 28),
                        itemCount: rows.length,
                        itemBuilder: (_, i) {
                          final a = rows[i];
                          final (icon, color, sign) = switch (a.kind) {
                            'Thu nhập' => (
                              Icons.south_west,
                              Colors.greenAccent,
                              '+',
                            ),
                            'Chi tiêu' => (
                              Icons.north_east,
                              Colors.redAccent,
                              '−',
                            ),
                            'Ví mới' => (
                              Icons.account_balance_wallet_outlined,
                              Colors.amber,
                              '',
                            ),
                            _ => (Icons.swap_horiz, Colors.lightBlueAccent, ''),
                          };
                          return Card(
                            margin: const EdgeInsets.only(bottom: 12),
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  CircleAvatar(
                                    backgroundColor: color.withValues(
                                      alpha: 0.12,
                                    ),
                                    child: Icon(icon, color: color),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Wrap(
                                          spacing: 12,
                                          children: [
                                            Text(
                                              t(a.kind),
                                              style: TextStyle(color: color),
                                            ),
                                            Text(
                                              a.time == null
                                                  ? t('Chưa lưu thời gian tạo')
                                                  : activityTime(a.time!),
                                              style: const TextStyle(
                                                color: Colors.white60,
                                                fontSize: 12,
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          a.title,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 17,
                                          ),
                                        ),
                                        Text(
                                          a.detail,
                                          style: const TextStyle(
                                            color: Colors.white70,
                                          ),
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          sign + money(a.amount, '₫', 1),
                                          style: TextStyle(
                                            color: color,
                                            fontSize: 18,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
