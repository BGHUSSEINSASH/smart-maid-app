import 'package:flutter/material.dart';
import '../core/theme/adaptive.dart';
import '../core/theme/app_theme.dart';
import '../core/theme/tokens.dart';
import 'motion.dart';
import 'shimmer.dart';

enum AsyncPhase { loading, error, empty, ready }

/// The single empty/first-run view for every list screen.
///
/// One recipe replaces the per-screen hand-rolled variants: icon in a tinted
/// circle, title, subtitle, an optional primary action and an optional
/// secondary action. Token colours only, and the entrance is the shared
/// [Reveal] — which itself no-ops under reduce-motion, so this view inherits
/// that behaviour for free.
///
/// The content scrolls with `AlwaysScrollableScrollPhysics` on purpose:
/// a `RefreshIndicator` ancestor must still accept a pull when the screen is
/// empty (the state the user is most likely to refresh from), and on very
/// large text scales the copy must scroll rather than clip.
///
/// Semantics note: the icon carries no semantic label because the visible
/// title already describes the state — labelling it too would double-read
/// ("لا توجد إشعارات لا توجد إشعارات") for screen-reader users.
class AppEmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color? accent;
  final String? primaryLabel;
  final VoidCallback? onPrimary;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;
  final int revealIndex;

  const AppEmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.accent,
    this.primaryLabel,
    this.onPrimary,
    this.secondaryLabel,
    this.onSecondary,
    this.revealIndex = 0,
  });

  @override
  Widget build(BuildContext context) {
    final color = accent ?? AppColors.primary;

    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(AppSpace.xxxl),
        child: ConstrainedBox(
          // Fill the viewport so the block centers when it fits, and grows
          // (scrolls) instead of clipping when large text pushes it out.
          //
          // بلا ارتفاع محدود تُرك المضمون على حجمه: الحالة الفارغة أحيانًا
          // تكون صفًّا داخل عمود قابل للتمرير (سجل النقاط، آخر المعاملات)،
          // و`minHeight: infinity` هناك يتفجّر لا يتوسّط.
          constraints: BoxConstraints(
            minHeight: constraints.hasBoundedHeight ? constraints.maxHeight : 0,
          ),
          child: Reveal(
            index: revealIndex,
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 92,
                    height: 92,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: color.withValues(alpha: 0.10),
                    ),
                    child: Icon(icon, size: 44, color: color),
                  ),
                  const SizedBox(height: AppSpace.xl),
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    style: AppType.title.copyWith(color: context.ink),
                  ),
                  const SizedBox(height: AppSpace.sm),
                  Text(
                    subtitle,
                    textAlign: TextAlign.center,
                    style: AppType.body.copyWith(color: context.mutedText),
                  ),
                  if (onPrimary != null && primaryLabel != null) ...[
                    const SizedBox(height: AppSpace.xl),
                    FilledButton.icon(
                      onPressed: onPrimary,
                      icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                      label: Text(primaryLabel!),
                    ),
                  ],
                  if (onSecondary != null && secondaryLabel != null) ...[
                    const SizedBox(height: AppSpace.xs),
                    TextButton(
                      onPressed: onSecondary,
                      child: Text(secondaryLabel!),
                    ),
                  ],
                  const SizedBox(height: AppSpace.lg),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class AsyncStateView extends StatelessWidget {
  final AsyncPhase phase;
  final Widget? child;
  final Widget? loadingChild;
  final String errorTitle;
  final String errorSubtitle;
  final String emptyTitle;
  final String emptySubtitle;
  final IconData emptyIcon;
  final Future<void> Function()? onRetry;

  /// السحب لإعادة الجلب. يُغلَّف كل طور لا القائمة الجاهزة وحدها: الحالة
  /// الفارغة وشاشة الخطأ هما أكثر حالَتين يريد المستخدم فيهما تحديثًا،
  /// وكلاهما قابل للتمرير بفيزياء AlwaysScrollable أصلاً.
  final Future<void> Function()? onRefresh;
  final VoidCallback? onEmptyAction;
  final String? emptyActionLabel;
  final String? emptySecondaryActionLabel;
  final VoidCallback? onEmptySecondaryAction;

  const AsyncStateView({
    super.key,
    required this.phase,
    this.child,
    this.loadingChild,
    this.errorTitle = 'حدث خطأ ما',
    this.errorSubtitle = 'تعذر تحميل البيانات، تحقق من اتصالك وحاول مجدداً',
    this.emptyTitle = 'لا توجد بيانات',
    this.emptySubtitle = '',
    this.emptyIcon = Icons.inbox_rounded,
    this.onRetry,
    this.onRefresh,
    this.onEmptyAction,
    this.emptyActionLabel,
    this.emptySecondaryActionLabel,
    this.onEmptySecondaryAction,
  });

  @override
  Widget build(BuildContext context) {
    final content = _content(context);
    if (onRefresh == null) return content;
    return Semantics(
      label: 'اسحب للتحديث',
      child: RefreshIndicator(
        color: AppColors.primary,
        onRefresh: onRefresh!,
        child: content,
      ),
    );
  }

  Widget _content(BuildContext context) {
    switch (phase) {
      case AsyncPhase.loading:
        return loadingChild ??
            ListView.builder(
              physics: const NeverScrollableScrollPhysics(),
              padding: const EdgeInsets.all(20),
              itemCount: 4,
              itemBuilder: (_, _) => const Padding(
                padding: EdgeInsets.only(bottom: 12),
                child: ShimmerWorkerCard(),
              ),
            );
      case AsyncPhase.error:
        // Scrollable for the same reason AppEmptyState is: a pull-to-refresh
        // must work on the failed state too, and large text must not clip.
        return LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(32),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 90,
                      height: 90,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppErrorPalette.color.withAlpha(22),
                      ),
                      child: const Icon(
                        Icons.cloud_off_rounded,
                        size: 44,
                        color: AppErrorPalette.color,
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      errorTitle,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: context.ink,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      errorSubtitle,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.6,
                        color: context.mutedText,
                      ),
                    ),
                    if (onRetry != null) ...[
                      const SizedBox(height: 20),
                      ElevatedButton.icon(
                        onPressed: onRetry,
                        icon: const Icon(Icons.refresh_rounded, size: 19),
                        label: const Text('إعادة المحاولة'),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        );
      case AsyncPhase.empty:
        return AppEmptyState(
          icon: emptyIcon,
          title: emptyTitle,
          subtitle: emptySubtitle,
          primaryLabel: emptyActionLabel,
          onPrimary: onEmptyAction,
          secondaryLabel: emptySecondaryActionLabel,
          onSecondary: onEmptySecondaryAction,
        );
      case AsyncPhase.ready:
        return child ?? const SizedBox.shrink();
    }
  }
}

class AppErrorPalette {
  static const Color color = Color(0xFFEF4444);
}
