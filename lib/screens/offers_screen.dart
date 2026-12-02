import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/nav/app_nav.dart';
import '../core/theme/adaptive.dart';
import '../core/theme/app_theme.dart';
import '../providers/currency_provider.dart';
import '../providers/offers_provider.dart';
import '../widgets/app_icons.dart';
import '../widgets/motion.dart';
import '../widgets/pro_components.dart';
import '../widgets/state_views.dart';
import 'search_screen.dart';

/// العروض المنشورة تُقرأ من الخادم (`GET /offers`)؛ ونسخ الكود هو الإجراء
/// الوحيد هنا — التحقق من الكود وشروطه تُطبَّق على الخادم في شاشة الحجز.
class OffersScreen extends ConsumerWidget {
  const OffersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(publishedCouponsProvider);
    final phase = state.error != null
        ? AsyncPhase.error
        : state.loading
        ? AsyncPhase.loading
        : state.records.isEmpty
        ? AsyncPhase.empty
        : AsyncPhase.ready;

    Future<void> retry() =>
        ref.read(publishedCouponsProvider.notifier).refresh();

    // refresh() يخزّن ApiException.message في state.error بدل رميها؛
    // السحب يجب أن يُظهرها ولا يبتلعها.
    Future<void> onRefresh() async {
      final messenger = ScaffoldMessenger.of(context);
      await retry();
      final error = ref.read(publishedCouponsProvider).error;
      if (error != null) {
        messenger.showSnackBar(
          SnackBar(content: Text(error), behavior: SnackBarBehavior.floating),
        );
      }
    }

    return Scaffold(
      appBar: AppBar(title: const Text('العروض والكوبونات')),
      body: SafeArea(
        child: Semantics(
          label: 'اسحب للتحديث',
          child: RefreshIndicator(
            color: AppColors.primary,
            onRefresh: onRefresh,
            child: AsyncStateView(
              phase: phase,
              onRetry: retry,
              errorTitle: 'تعذّر تحميل العروض',
              errorSubtitle:
                  state.error ?? 'تحقق من اتصالك بالإنترنت وحاول مجدداً',
              emptyIcon: Icons.confirmation_number_outlined,
              emptyTitle: 'لا عروض منشورة الآن',
              emptySubtitle: 'تظهر هنا كوبونات المنصة فور نشرها من الإدارة',
              emptyActionLabel: 'تصفّح الخدمات',
              onEmptyAction: () => AppNav.push(context, const SearchScreen()),
              child: _CouponList(records: state.records),
            ),
          ),
        ),
      ),
    );
  }
}

class _CouponList extends ConsumerWidget {
  final List<PublishedCoupon> records;
  const _CouponList({required this.records});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final applied = ref.watch(couponProvider);

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(20),
      children: [
        if (applied != null) ...[
          Reveal(index: 0, child: _AppliedBanner(coupon: applied)),
          const SizedBox(height: 16),
        ],
        ...records.indexed.map(
          (e) => Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Reveal(
              index: e.$1 + (applied == null ? 1 : 2),
              child: _CouponCard(
                coupon: e.$2,
                isActive: applied?.code == e.$2.code,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _AppliedBanner extends ConsumerWidget {
  final CouponModel coupon;
  const _AppliedBanner({required this.coupon});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Container(
      padding: const EdgeInsetsDirectional.only(start: 14, end: 4),
      decoration: BoxDecoration(
        color: AppColors.success.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.success),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.check_circle_rounded,
            color: AppColors.success,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'كوبون ${coupon.code} مفعّل — سيُطبق على حجزك القادم',
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 13,
                color: AppColors.success,
              ),
            ),
          ),
          IconButton(
            tooltip: 'إزالة الكوبون',
            onPressed: () => ref.read(couponProvider.notifier).clear(),
            icon: const Icon(Icons.close_rounded, size: 18),
          ),
        ],
      ),
    );
  }
}

class _CouponCard extends ConsumerWidget {
  final PublishedCoupon coupon;
  final bool isActive;
  const _CouponCard({required this.coupon, required this.isActive});

  void _copy(BuildContext context) {
    Clipboard.setData(ClipboardData(text: coupon.code));
    Haptics.light();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('نُسخ الكود ${coupon.code} — استخدمه في شاشة الحجز'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currency = ref.watch(currencyProvider);

    return PressableScale(
      onTap: () => _copy(context),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              AppColors.primary.withValues(alpha: 0.08),
              AppColors.accent.withValues(alpha: 0.08),
            ],
          ),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isActive ? AppColors.primary : context.stroke,
            width: isActive ? 1.6 : 1,
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              AppIcons.coupon(coupon.code),
              size: 32,
              color: AppColors.primary,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${coupon.discountPercent.toStringAsFixed(0)}% خصم',
                    style: const TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 17,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    coupon.title,
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
                      color: context.ink,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      if (coupon.minTotalUsd > 0)
                        StatusBadge(
                          label:
                              'يبدأ من ${currency.format(coupon.minTotalUsd)}',
                          color: AppColors.muted,
                          icon: Icons.payments_outlined,
                          outlined: true,
                        ),
                      if (coupon.firstBookingOnly)
                        const StatusBadge(
                          label: 'أول حجز فقط',
                          color: AppColors.warning,
                          icon: Icons.flag_outlined,
                          outlined: true,
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Semantics(
              button: true,
              label: 'نسخ الكود ${coupon.code}',
              child: Column(
                children: [
                  _CouponCode(code: coupon.code),
                  const SizedBox(height: 6),
                  const Text(
                    'نسخ الكود',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: AppColors.primary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CouponCode extends StatelessWidget {
  final String code;
  const _CouponCode({required this.code});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.primary, width: 1.2),
      ),
      child: Text(
        code,
        style: const TextStyle(
          fontWeight: FontWeight.w900,
          letterSpacing: 1.5,
          fontSize: 13,
          color: AppColors.primary,
        ),
      ),
    );
  }
}
