import 'package:flutter/material.dart';
import '../core/theme/adaptive.dart';
import '../core/theme/app_theme.dart';
import '../core/ui/time_format.dart';

/// سطر العطلة الرسمية: اليوم المختار مُعلنة فيه عطلة من الخادم، فيُقرأ اسمها
/// كاملاً هنا بدل حشره في خليّة ضيّقة أو ترك المستخدم يكتشفها متأخراً.
class HolidayNote extends StatelessWidget {
  final DateTime date;
  final String name;

  const HolidayNote({super.key, required this.date, required this.name});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.warning.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.warning.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.event_busy_rounded,
            size: 18,
            color: AppColors.warning,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '${iraqiWeekdayDayMonth(date)} — عطلة رسمية: $name',
              style: TextStyle(
                fontSize: 12.5,
                height: 1.5,
                fontWeight: FontWeight.w700,
                color: context.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
