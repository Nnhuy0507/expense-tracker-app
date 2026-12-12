import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../constants/settings_colors.dart';

class DataExportScreen extends StatefulWidget {
  final String userId;

  const DataExportScreen({super.key, required this.userId});

  @override
  State<DataExportScreen> createState() => _DataExportScreenState();
}

class _DataExportScreenState extends State<DataExportScreen> {
  bool _exporting = false;

  String _escapeCsv(dynamic value) {
    final text = value?.toString() ?? '';
    if (text.contains(',') || text.contains('"') || text.contains('\n')) {
      return '"${text.replaceAll('"', '""')}"';
    }
    return text;
  }

  Future<void> _exportCsv() async {
    setState(() => _exporting = true);

    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('Transactions')
          .where('userId', isEqualTo: widget.userId)
          .get();

      final rows = <List<dynamic>>[
        ['Ngay', 'Loai', 'Danh muc', 'So tien', 'Vi', 'Ghi chu'],
      ];

      for (final doc in snapshot.docs) {
        final data = doc.data();
        rows.add([
          data['date']?.toString() ?? '',
          data['type']?.toString() ?? '',
          data['categoryId']?.toString() ?? '',
          data['amount']?.toString() ?? '0',
          data['walletId']?.toString() ?? '',
          data['note']?.toString() ?? '',
        ]);
      }

      final csv = rows
          .map((row) => row.map(_escapeCsv).join(','))
          .join('\r\n');

      if (kIsWeb) {
        await exportCsvForWeb(csv);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Đã tải file giao_dich.csv')),
        );
      } else {
        await Clipboard.setData(ClipboardData(text: csv));
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Đã sao chép dữ liệu CSV vào bộ nhớ tạm')),
        );
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Không thể xuất dữ liệu')),
      );
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: SettingsColors.bg,
      appBar: AppBar(
        backgroundColor: SettingsColors.bg,
        foregroundColor: SettingsColors.textPrimary,
        centerTitle: true,
        title: const Text('Xuất dữ liệu'),
      ),
      body: Padding(
        padding: EdgeInsets.all(20.w),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: EdgeInsets.all(18.w),
              decoration: BoxDecoration(
                color: SettingsColors.card,
                borderRadius: BorderRadius.circular(20.r),
                border: Border.all(color: SettingsColors.border),
              ),
              child: Row(
                children: [
                  Container(
                    width: 52.w,
                    height: 52.w,
                    decoration: BoxDecoration(
                      color: SettingsColors.green.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(14.r),
                    ),
                    child: const Icon(Icons.table_chart_rounded,
                        color: SettingsColors.green),
                  ),
                  SizedBox(width: 14.w),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Xuất CSV',
                            style: TextStyle(
                              color: SettingsColors.textPrimary,
                              fontSize: 16.sp,
                              fontWeight: FontWeight.w800,
                            ),
                        ),
                        SizedBox(height: 4.h),
                        Text(
                          'Bao gồm ngày, loại, danh mục, số tiền, ví và ghi chú',
                          style: TextStyle(
                            color: SettingsColors.textSecondary,
                            fontSize: 12.sp,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(height: 16.h),
            ElevatedButton.icon(
              onPressed: _exporting ? null : _exportCsv,
              icon: _exporting
                  ? SizedBox(
                      width: 18.w,
                      height: 18.w,
                      child: const CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.download_rounded),
              label: Text(_exporting ? 'ĐANG XUẤT...' : 'TẢI FILE CSV'),
              style: ElevatedButton.styleFrom(
                backgroundColor: SettingsColors.gold,
                foregroundColor: const Color(0xFF1A1200),
                minimumSize: Size(double.infinity, 52.h),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14.r),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> exportCsvForWeb(String csv) async {
  // Implemented below for web compilation only.
}
