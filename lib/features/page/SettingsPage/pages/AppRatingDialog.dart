import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../constants/settings_colors.dart';

Future<void> showAppRatingDialog(BuildContext context) async {
  int rating = 5;
  final feedbackController = TextEditingController();

  await showDialog<void>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (context, setDialogState) => AlertDialog(
        backgroundColor: SettingsColors.card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20.r)),
        title: const Text('Đánh giá DoctorĐồng',
            style: TextStyle(color: SettingsColors.textPrimary)),
        content: SizedBox(
          width: 360.w,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Bạn cảm thấy ứng dụng thế nào?',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: SettingsColors.textSecondary)),
              SizedBox(height: 14.h),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(5, (index) {
                  final value = index + 1;
                  return IconButton(
                    onPressed: () => setDialogState(() => rating = value),
                    icon: Icon(
                      value <= rating ? Icons.star_rounded : Icons.star_outline_rounded,
                      color: SettingsColors.gold,
                      size: 34.sp,
                    ),
                  );
                }),
              ),
              SizedBox(height: 8.h),
              TextField(
                controller: feedbackController,
                maxLines: 3,
                style: const TextStyle(color: SettingsColors.textPrimary),
                decoration: InputDecoration(
                  hintText: 'Góp ý của bạn...',
                  hintStyle: const TextStyle(color: SettingsColors.textSecondary),
                  filled: true,
                  fillColor: SettingsColors.surface,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12.r),
                  ),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Huỷ'),
          ),
          ElevatedButton(
            onPressed: () async {
              final prefs = await SharedPreferences.getInstance();
              await prefs.setInt('app_rating', rating);
              await prefs.setString('app_feedback', feedbackController.text.trim());
              if (dialogContext.mounted) Navigator.pop(dialogContext);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: SettingsColors.gold,
              foregroundColor: const Color(0xFF1A1200),
            ),
            child: const Text('Gửi đánh giá'),
          ),
        ],
      ),
    ),
  );

  feedbackController.dispose();
}
