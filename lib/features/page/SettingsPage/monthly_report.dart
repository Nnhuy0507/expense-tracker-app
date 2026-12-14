import 'package:flutter/material.dart';
import '../../../data/model/TransactionModel.dart';
import 'settings_text.dart';
import 'pages/display_options.dart';

class MonthlyReport {
  final DateTime month;
  final double income, expense;
  final int count;
  const MonthlyReport(this.month, this.income, this.expense, this.count);
  factory MonthlyReport.previous(
    DateTime now,
    Iterable<TransactionModel> items,
  ) {
    final start = DateTime(now.year, now.month - 1);
    final end = DateTime(now.year, now.month);
    var income = 0.0, expense = 0.0, count = 0;
    for (final tx in items) {
      final date = tx.date.toLocal();
      if (date.isBefore(start) ||
          !date.isBefore(end) ||
          tx.type == TransactionType.transfer)
        continue;
      if (tx.type == TransactionType.income) {
        income += tx.amount;
      } else {
        expense += tx.amount;
      }
      count++;
    }
    return MonthlyReport(start, income, expense, count);
  }
  String get period =>
      '${month.month.toString().padLeft(2, "0")}/${month.year}';
}

Future<void> showReport(
  BuildContext context,
  SettingsText t, {
  MonthlyReport? report,
  bool preview = false,
}) async {
  final now = DateTime.now();
  final sample = MonthlyReport(
    DateTime(now.year, now.month - 1),
    15000000,
    9450000,
    32,
  );
  var demo = report == null || preview;
  await Navigator.push<void>(
    context,
    MaterialPageRoute(
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, change) {
          final data = demo ? sample : report!;
          final net = data.income - data.expense;
          final share = data.income == 0 ? 0.0 : data.expense / data.income;
          const green = Color(0xff66dfb1),
              red = Color(0xffff9090),
              gold = Color(0xffefc970);
          return Theme(
            data: ThemeData.dark(useMaterial3: true),
            child: Scaffold(
              backgroundColor: const Color(0xff101016),
              appBar: AppBar(
                backgroundColor: const Color(0xff101016),
                title: Text(t('Báo cáo tháng')),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: Text(t('Đóng'), style: const TextStyle(color: gold)),
                  ),
                ],
              ),
              body: SafeArea(
                child: Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 600),
                    child: ListView(
                      padding: const EdgeInsets.all(20),
                      children: [
                        if (report != null)
                          Wrap(
                            spacing: 8,
                            children: [
                              ChoiceChip(
                                label: Text(data.period),
                                selected: !demo,
                                onSelected: (_) => change(() => demo = false),
                              ),
                              ChoiceChip(
                                label: Text(t('Báo cáo tháng mẫu')),
                                selected: demo,
                                onSelected: (_) => change(() => demo = true),
                              ),
                            ],
                          ),
                        const SizedBox(height: 16),
                        if (demo)
                          Text(
                            t('Mẫu · Không phải dữ liệu thật'),
                            style: const TextStyle(
                              color: gold,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(22),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(22),
                            gradient: const LinearGradient(
                              colors: [Color(0xff233635), Color(0xff1b202b)],
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${t("Chênh lệch")} · ${data.period}',
                                style: const TextStyle(color: Colors.white70),
                              ),
                              const SizedBox(height: 8),
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  money(net, '₫', 1),
                                  style: TextStyle(
                                    color: net >= 0 ? green : red,
                                    fontSize: 32,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 16),
                              Text('${t("Giao dịch")} · ${data.count}'),
                              if (data.income > 0) ...[
                                const SizedBox(height: 22),
                                LinearProgressIndicator(
                                  value: share.clamp(0.0, 1.0),
                                  color: red,
                                  backgroundColor: green,
                                  minHeight: 9,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  '${t("Chi tiêu")} / ${t("Thu nhập")} · ${(share * 100).toStringAsFixed(1)}%',
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        if (data.count == 0)
                          Text(t('Chưa có giao dịch thu chi')),
                        for (final line in [
                          ('Thu nhập', data.income, green, Icons.south_west),
                          ('Chi tiêu', data.expense, red, Icons.north_east),
                        ])
                          Card(
                            child: ListTile(
                              contentPadding: const EdgeInsets.all(14),
                              leading: CircleAvatar(
                                backgroundColor: line.$3.withValues(alpha: .12),
                                child: Icon(line.$4, color: line.$3),
                              ),
                              title: Text(t(line.$1)),
                              subtitle: Text(
                                money(line.$2, '₫', 1),
                                style: TextStyle(
                                  fontSize: 20,
                                  color: line.$3,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    ),
  );
}
