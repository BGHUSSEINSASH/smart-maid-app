import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/ui/time_format.dart';
import '../core/api/api_client.dart';
import '../core/nav/app_nav.dart';
import '../core/theme/adaptive.dart';
import '../core/theme/app_theme.dart';
import '../providers/achievements_provider.dart';
import '../providers/currency_provider.dart';
import '../providers/loyalty_provider.dart';
import '../widgets/app_icons.dart';
import '../widgets/motion.dart';
import '../widgets/state_views.dart';
import 'search_screen.dart';

/// النقاط تُقرأ من الخادم وحده (`GET /loyalty`)، والاستبدال يُنشئ كوبوناً
/// حقيقياً على الخادم (`POST /loyalty/redeem`) — لاعدّاد نقاط في التطبيق.
class LoyaltyScreen extends ConsumerStatefulWidget {
  const LoyaltyScreen({super.key});

  @override
  ConsumerState<LoyaltyScreen> createState() => _LoyaltyScreenState();
}

class _LoyaltyScreenState extends ConsumerState<LoyaltyScreen> {
  double? _busyFor;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(loyaltyProvider.notifier).syncFromServer();
    });
  }

  Future<void> _redeem(double usd) async {
    setState(() => _busyFor = usd);
    final messenger = ScaffoldMessenger.of(context);
    String? error;
    String code = '';
    try {
      final res = await ApiClient.post('/loyalty/redeem', {'discount': usd});
      final coupon = res['coupon'];
      code = (coupon is Map ? coupon['code'] : null)?.toString() ?? '';
    } on ApiException catch (e) {
      error = e.message;
    }
    await ref.read(loyaltyProvider.notifier).syncFromServer();
    if (!mounted) return;
    setState(() => _busyFor = null);
    if (error != null) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(error),
          backgroundColor: AppColors.error,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    if (code.isNotEmpty) {
      await Clipboard.setData(ClipboardData(text: code));
    }
    final currency = ref.read(currencyProvider);
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          'تم الاستبدال! كود الخصم $code بقيمة ${currency.format(usd)} — '
          'استخدمه في حجزك القادم',
        ),
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.success,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final loyalty = ref.watch(loyaltyProvider);
    final phase = loyalty.error != null
        ? AsyncPhase.error
        : loyalty.loading
        ? AsyncPhase.loading
        : AsyncPhase.ready;

    return Scaffold(
      appBar: AppBar(title: const Text('نقاط المكافآت')),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () => ref.read(loyaltyProvider.notifier).syncFromServer(),
          child: AsyncStateView(
            phase: phase,
            onRetry: () => ref.read(loyaltyProvider.notifier).syncFromServer(),
            errorTitle: 'تعذّر تحميل النقاط',
            errorSubtitle:
                loyalty.error ?? 'تحقق من اتصالك بالإنترنت وحاول مجدداً',
            child: _LoyaltyBody(
              loyalty: loyalty,
              busyFor: _busyFor,
              onRedeem: _redeem,
            ),
          ),
        ),
      ),
    );
  }
}

class _LoyaltyBody extends ConsumerWidget {
  final LoyaltyState loyalty;
  final double? busyFor;
  final Future<void> Function(double usd) onRedeem;

  const _LoyaltyBody({
    required this.loyalty,
    required this.busyFor,
    required this.onRedeem,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currency = ref.watch(currencyProvider);
    final tier = loyalty.tier;
    final next = loyalty.nextTier;
    final remaining = (loyalty.nextTierAt - loyalty.points).clamp(
      0,
      loyalty.nextTierAt,
    );

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Reveal(
          index: 0,
          child: _TierCard(
            points: loyalty.points,
            tierLabel: tier.label,
            tierIcon: AppIcons.tier(tier.name),
            progress: loyalty.progressToNext,
            footer: tier == LoyaltyTier.gold
                ? 'وصلت للمستوى الأعلى'
                : '$remaining نقطة تفصلك عن ${next.label}',
          ),
        ),
        const SizedBox(height: 22),
        Reveal(
          index: 1,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'استبدل نقاطك بخصومات',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: context.ink,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _RedeemCard(
                      discountLabel: currency.format(5),
                      points: loyalty.pointsForDiscount(5),
                      enabled: loyalty.canRedeem(5) && busyFor == null,
                      busy: busyFor == 5,
                      onRedeem: () => onRedeem(5),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _RedeemCard(
                      discountLabel: currency.format(15),
                      points: loyalty.pointsForDiscount(15),
                      enabled: loyalty.canRedeem(15) && busyFor == null,
                      busy: busyFor == 15,
                      onRedeem: () => onRedeem(15),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        Reveal(index: 2, child: const _AchievementsSection()),
        const SizedBox(height: 22),
        Reveal(index: 3, child: _EarnHints(currency: currency)),
        const SizedBox(height: 14),
        Reveal(index: 4, child: _HistorySection(loyalty: loyalty)),
      ],
    );
  }
}

class _TierCard extends StatelessWidget {
  final int points;
  final String tierLabel;
  final IconData tierIcon;
  final double progress;
  final String footer;

  const _TierCard({
    required this.points,
    required this.tierLabel,
    required this.tierIcon,
    required this.progress,
    required this.footer,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: AppColors.savingsGradient,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        children: [
          Icon(tierIcon, size: 44, color: Colors.white),
          const SizedBox(height: 8),
          Semantics(
            label: 'رصيد النقاط',
            child: Text(
              '$points نقطة',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 30,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          Text(
            'مستواك الحالي: $tierLabel',
            style: const TextStyle(color: Colors.white70),
          ),
          const SizedBox(height: 16),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 10,
              backgroundColor: Colors.white24,
              valueColor: const AlwaysStoppedAnimation<Color>(Colors.amber),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            footer,
            style: const TextStyle(color: Colors.white, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class _RedeemCard extends StatelessWidget {
  final String discountLabel;
  final int points;
  final bool enabled;
  final bool busy;
  final VoidCallback onRedeem;

  const _RedeemCard({
    required this.discountLabel,
    required this.points,
    required this.enabled,
    required this.busy,
    required this.onRedeem,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: enabled
            ? AppColors.primary.withValues(alpha: 0.06)
            : Theme.of(context).dividerColor.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: enabled ? AppColors.primary : context.stroke,
          width: enabled ? 1.5 : 1,
        ),
      ),
      child: Column(
        children: [
          Text(
            'خصم $discountLabel',
            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 17),
          ),
          const SizedBox(height: 4),
          Text(
            '$points نقطة',
            style: TextStyle(fontSize: 12, color: context.mutedText),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 38,
            child: ElevatedButton(
              onPressed: enabled && !busy ? onRedeem : null,
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 16),
              ),
              child: busy
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('استبدال', style: TextStyle(fontSize: 12)),
            ),
          ),
        ],
      ),
    );
  }
}

class _AchievementsSection extends ConsumerWidget {
  const _AchievementsSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ach = ref.watch(achievementsProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              'الإنجازات',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: context.ink,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '${ach.unlocked.length}/${ach.total}',
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                color: AppColors.primary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final a in [...ach.unlocked, ...ach.locked])
              _AchievementChip(
                achievement: a,
                unlocked: ach.unlocked.contains(a),
              ),
          ],
        ),
      ],
    );
  }
}

class _AchievementChip extends StatelessWidget {
  final Achievement achievement;
  final bool unlocked;
  const _AchievementChip({required this.achievement, required this.unlocked});

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: unlocked
          ? '${achievement.title} — محققة'
          : achievement.description,
      child: Container(
        width: 104,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: context.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: unlocked ? AppColors.primary : context.stroke,
          ),
        ),
        child: Column(
          children: [
            Opacity(
              opacity: unlocked ? 1 : 0.35,
              child: Icon(
                AppIcons.achievement(achievement.id),
                size: 26,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              achievement.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: context.ink,
              ),
            ),
            Text(
              unlocked ? 'محققة ✓' : 'قيد الطريق',
              style: TextStyle(
                fontSize: 9.5,
                color: unlocked ? AppColors.success : context.mutedText,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EarnHints extends StatelessWidget {
  final AppCurrency currency;
  const _EarnHints({required this.currency});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'كيف تكسب النقاط؟',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: context.ink,
          ),
        ),
        const SizedBox(height: 10),
        ...[
          (
            Icons.receipt_long_rounded,
            'كل ${currency.format(1)} من قيمة الحجز المكتمل = نقطة واحدة',
          ),
          (
            Icons.star_rounded,
            'أي تقييم بعد الخدمة = +10 نقاط (مهما كان التقييم)',
          ),
          (Icons.group_rounded, 'دعوة صديق عبر الإحالة = +100 نقطة لكما'),
        ].map(
          (e) => ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: Icon(e.$1, size: 20, color: AppColors.primary),
            title: Text(
              e.$2,
              style: TextStyle(fontSize: 13, color: context.ink),
            ),
          ),
        ),
      ],
    );
  }
}

class _HistorySection extends StatelessWidget {
  final LoyaltyState loyalty;
  const _HistorySection({required this.loyalty});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'سجل النقاط',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: context.ink,
          ),
        ),
        const SizedBox(height: 10),
        if (loyalty.history.isEmpty)
          AppEmptyState(
            icon: Icons.history_rounded,
            title: 'لا سجل نقاط بعد',
            subtitle: 'تُضاف النقاط بعد إتمام الحجز أو تقييم الخدمة',
            primaryLabel: 'تصفّح الخدمات',
            onPrimary: () => AppNav.push(context, const SearchScreen()),
          )
        else
          ...loyalty.history.map(
            (h) => ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                h.points >= 0
                    ? Icons.arrow_upward_rounded
                    : Icons.arrow_downward_rounded,
                color: h.points >= 0 ? AppColors.success : AppColors.error,
                size: 19,
              ),
              title: Text(
                h.title,
                style: TextStyle(fontSize: 13.5, color: context.ink),
              ),
              subtitle: Text(
                iraqiDayMonthYear(h.date),
                style: TextStyle(fontSize: 11, color: context.mutedText),
              ),
              trailing: Text(
                '${h.points > 0 ? '+' : ''}${h.points}',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: h.points >= 0 ? AppColors.success : AppColors.error,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
