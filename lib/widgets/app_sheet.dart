import 'package:flutter/material.dart';

import '../core/theme/adaptive.dart';
import '../core/theme/app_theme.dart';
import '../core/theme/tokens.dart';
import 'motion.dart';

/// نافذة التطبيق الواحدة: كل قائمة خيارات وكل نموذج يمرّ من هنا.
///
/// الترتيب ثابت لأن تكراره يدوياً في اثنتي عشرة سحابة كان يعطي اثنتي عشرة
/// نسخة مختلفة: مقبض سحب، عنوان، وصف، جسم **يتمرّر دائماً**، ثم أزرار ثابتة
/// أسفل لا تزحف مع المحتوى. الجسم داخل `Flexible` + `SingleChildScrollView`
/// لأن `Column(mainAxisSize.min)` بلا تمرير يفيض بأربع عناوين محفوظة أو عند
/// تكبير الخط إلى 200%.
///
/// [footer] يبقى ظاهراً خارج التمرير: زر «إضافة عنوان» يجب أن يُرى حتى حين
/// تكون القائمة أطول من الشاشة، وإلا صارت السحابة طريقاً مسدوداً.
Future<T?> showAppSheet<T>({
  required BuildContext context,
  required String title,
  String subtitle = '',
  required WidgetBuilder builder,
  Widget? footer,
  bool isScrollControlled = true,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: isScrollControlled,
    backgroundColor: Colors.transparent,
    builder: (ctx) {
      final maxHeight = MediaQuery.sizeOf(ctx).height * 0.86;
      return Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
        child: Container(
          constraints: BoxConstraints(maxHeight: maxHeight),
          decoration: BoxDecoration(
            color: Theme.of(ctx).scaffoldBackgroundColor,
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(AppRadius.sheet),
            ),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const _SheetHandle(),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpace.xxl,
                    AppSpace.sm,
                    AppSpace.xxl,
                    0,
                  ),
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w900,
                      height: 1.4,
                    ),
                  ),
                ),
                if (subtitle.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpace.xxl,
                      AppSpace.xs,
                      AppSpace.xxl,
                      0,
                    ),
                    child: Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 12.5,
                        height: 1.7,
                        color: ctx.mutedText,
                      ),
                    ),
                  ),
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpace.xxl,
                      AppSpace.lg,
                      AppSpace.xxl,
                      AppSpace.xs,
                    ),
                    child: builder(ctx),
                  ),
                ),
                if (footer != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpace.xxl,
                      AppSpace.md,
                      AppSpace.xxl,
                      AppSpace.lg,
                    ),
                    child: footer,
                  ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

/// خيار واحد في [showOptionSheet].
class SheetOption<T> {
  /// ما يُعاد إلى المستدعي عند الاختيار.
  final T value;
  final IconData icon;
  final String label;
  final String subtitle;

  /// شارة قصيرة يمين النص («افتراضي»، «نقداً»…) — لا تُستعمل لحالة.
  final String badge;
  final bool selected;

  /// إجراء يمسح أو يلغي: نصّه أحمر حتى لا يُقرأ كخيار عادي.
  final bool destructive;

  const SheetOption({
    required this.value,
    required this.icon,
    required this.label,
    this.subtitle = '',
    this.badge = '',
    this.selected = false,
    this.destructive = false,
  });
}

/// قائمة اختيار واحدة: عنوان، خيارات بترتيبها، ثم زر سفلي اختياري.
///
/// تُعيد `null` حين يغلق المستخدم السحابة بلا اختيار، فلا يحتاج المستدعي أن
/// يفرّق بين «أغلق» و«اختار قيمة» بنفسه.
Future<T?> showOptionSheet<T>({
  required BuildContext context,
  required String title,
  String subtitle = '',
  required List<SheetOption<T>> options,
  String emptyMessage = 'لا خيارات متاحة الآن',
  Widget? footer,
}) {
  return showAppSheet<T>(
    context: context,
    title: title,
    subtitle: subtitle,
    footer: footer,
    builder: (ctx) => options.isEmpty
        ? _SheetEmpty(message: emptyMessage)
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < options.length; i++)
                Reveal(
                  index: i,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: AppSpace.sm),
                    child: _SheetOptionRow<T>(option: options[i]),
                  ),
                ),
            ],
          ),
  );
}

class _SheetHandle extends StatelessWidget {
  const _SheetHandle();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        margin: const EdgeInsets.only(top: AppSpace.md),
        width: 42,
        height: 4.5,
        decoration: BoxDecoration(
          color: Theme.of(context).dividerColor.withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(AppRadius.pill),
        ),
      ),
    );
  }
}

class _SheetOptionRow<T> extends StatelessWidget {
  final SheetOption<T> option;

  const _SheetOptionRow({required this.option});

  @override
  Widget build(BuildContext context) {
    final accent = option.destructive ? AppColors.error : AppColors.primary;
    return Semantics(
      button: true,
      selected: option.selected,
      label: [
        option.label,
        if (option.subtitle.isNotEmpty) option.subtitle,
        if (option.badge.isNotEmpty) option.badge,
        if (option.selected) 'محدد الآن',
      ].join('، '),
      child: PressableScale(
        onTap: () => Navigator.pop(context, option.value),
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpace.md,
            vertical: AppSpace.md,
          ),
          decoration: BoxDecoration(
            color: option.selected
                ? accent.withValues(alpha: 0.10)
                : context.surface,
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(
              color: option.selected ? accent : context.stroke,
              width: option.selected ? 1.4 : 1,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
                child: Icon(option.icon, size: 19, color: accent),
              ),
              const SizedBox(width: AppSpace.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      option.label,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        height: 1.4,
                        color: option.destructive
                            ? AppColors.error
                            : context.ink,
                      ),
                    ),
                    if (option.subtitle.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        option.subtitle,
                        style: TextStyle(
                          fontSize: 11.5,
                          height: 1.5,
                          color: context.mutedText,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (option.badge.isNotEmpty) ...[
                const SizedBox(width: AppSpace.sm),
                _SheetBadge(label: option.badge, color: accent),
              ],
              if (option.selected) ...[
                const SizedBox(width: AppSpace.sm),
                Icon(Icons.check_circle_rounded, size: 20, color: accent),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _SheetBadge extends StatelessWidget {
  final String label;
  final Color color;

  const _SheetBadge({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.sm,
        vertical: AppSpace.xs,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w800,
          color: color,
        ),
      ),
    );
  }
}

/// فراغ السحابة: رسالة تقول ما ينقص وطريق للخروج منه، لا عنوان يتيم.
class _SheetEmpty extends StatelessWidget {
  final String message;

  const _SheetEmpty({required this.message});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.xl),
      child: Column(
        children: [
          Icon(Icons.inbox_rounded, size: 30, color: context.mutedText),
          const SizedBox(height: AppSpace.sm),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12.5,
              height: 1.7,
              color: context.mutedText,
            ),
          ),
        ],
      ),
    );
  }
}
