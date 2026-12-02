import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/theme/app_theme.dart';
import '../core/theme/adaptive.dart';
import '../providers/settings_provider.dart';
import '../widgets/motion.dart';

class AccessibilityScreen extends ConsumerWidget {
  const AccessibilityScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('الإتاحة')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          // Text scale
          Reveal(
            index: 0,
            child: SurfaceCard(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.text_fields_rounded,
                        size: 22,
                        color: AppColors.primary,
                      ),
                      const SizedBox(width: 10),
                      Text(
                        'حجم الخط',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: context.ink,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      const Text('أ', style: TextStyle(fontSize: 12)),
                      Expanded(
                        child: Slider(
                          value: settings.textScale,
                          min: 0.8,
                          max: 1.8,
                          divisions: 5,
                          label: '${(settings.textScale * 100).toInt()}%',
                          onChanged: (v) => ref
                              .read(settingsProvider.notifier)
                              .setTextScale(v),
                        ),
                      ),
                      const Text('أ', style: TextStyle(fontSize: 24)),
                    ],
                  ),
                  Text(
                    'الحجم الحالي: ${(settings.textScale * 100).toInt()}%',
                    style: TextStyle(fontSize: 12, color: context.mutedText),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // High contrast
          Reveal(
            index: 1,
            child: SurfaceCard(
              padding: const EdgeInsets.all(18),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.contrast_rounded,
                      color: AppColors.primary,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'تباين عالٍ',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: context.ink,
                          ),
                        ),
                        Text(
                          'يزيد وضوح العناصر للرؤية المنخفضة',
                          style: TextStyle(
                            fontSize: 12,
                            color: context.mutedText,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    value: settings.highContrast,
                    onChanged: (_) => ref
                        .read(settingsProvider.notifier)
                        .toggleHighContrast(),
                    activeThumbColor: AppColors.primary,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Reduce motion
          Reveal(
            index: 2,
            child: SurfaceCard(
              padding: const EdgeInsets.all(18),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: AppColors.warning.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.animation_rounded,
                      color: AppColors.warning,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'تقليل الحركة',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: context.ink,
                          ),
                        ),
                        Text(
                          'يقلل الانتقالات والأنيميشن',
                          style: TextStyle(
                            fontSize: 12,
                            color: context.mutedText,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    value: settings.reduceMotion,
                    onChanged: (_) => ref
                        .read(settingsProvider.notifier)
                        .toggleReduceMotion(),
                    activeThumbColor: AppColors.warning,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),

          // Preview
          Reveal(
            index: 3,
            child: SurfaceCard(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'معاينة',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: context.ink,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'هذا نص تجريبي لإظهار حجم الخط الحالي. يمكنك تعديل الإعدادات أعلاه لرؤية التغيير.',
                    style: TextStyle(
                      // بلا مضاعفة: MediaQuery يضرب كل نص في التطبيق بمقياس
                      // الإعداد نفسه، فضربه هنا مرة ثانية يجعل المعاينة أكبر
                      // مما سيراه المستخدم فعليًا في بقية الشاشات.
                      fontSize: 14,
                      fontWeight: settings.highContrast
                          ? FontWeight.w800
                          : FontWeight.w500,
                      color: settings.highContrast
                          ? Colors.white
                          : context.mutedText,
                      height: 1.6,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
