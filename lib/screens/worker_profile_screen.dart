import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/api/api_client.dart';
import '../core/nav/app_nav.dart';
import '../core/theme/adaptive.dart';
import '../core/theme/app_theme.dart';
import '../core/theme/tokens.dart';
import '../data/models.dart';
import '../providers/booking_provider.dart';
import '../providers/currency_provider.dart';
import '../providers/favorites_provider.dart';
import '../providers/recommendations_provider.dart';
import '../providers/review_provider.dart';
import '../widgets/app_icons.dart';
import '../widgets/app_image.dart';
import '../widgets/illustrations.dart';
import '../widgets/micro_interactions.dart';
import '../widgets/motion.dart';
import '../widgets/pro_components.dart';
import 'booking_screen.dart';

class WorkerProfileScreen extends ConsumerStatefulWidget {
  final WorkerModel worker;

  /// نطاق وسم الـ Hero كما في البطاقة التي نقرها المستخدم، حتى يطير الصورة
  /// والاسم من القائمة الصحيحة وحدها. الروابط الباردة بلا مصدر فتنقل بلا طيران.
  final String heroScope;

  const WorkerProfileScreen({
    super.key,
    required this.worker,
    this.heroScope = 'home',
  });

  @override
  ConsumerState<WorkerProfileScreen> createState() =>
      _WorkerProfileScreenState();
}

class _WorkerProfileScreenState extends ConsumerState<WorkerProfileScreen> {
  bool _reviewsLoading = true;
  String? _reviewsError;

  @override
  void initState() {
    super.initState();
    // التقييمات تُجلب من الخادم عند فتح الملف — بدون هذا تبقى فارغة دائماً.
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadReviews());
  }

  Future<void> _loadReviews() async {
    setState(() {
      _reviewsLoading = true;
      _reviewsError = null;
    });
    String? error;
    try {
      error = await ref.read(reviewsProvider.notifier).load(widget.worker.id);
    } catch (_) {
      error = 'تعذر تحميل التقييمات';
    }
    if (!mounted) return;
    setState(() {
      _reviewsLoading = false;
      _reviewsError = error;
    });
  }

  void _openBooking() {
    ref.read(bookingFlowProvider.notifier).reset();
    ref.read(bookingFlowProvider.notifier).selectWorker(widget.worker);
    Haptics.light();
    AppNav.push(context, const BookingScreen());
  }

  void _openChat() {
    // لا محادثة قبل الحجز: الخادم يفتح المحادثة ضمن الحجز فقط.
    Haptics.light();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('تُفتح المحادثة مع العاملة بعد إنشاء حجز.'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  /// بلاغ عن تقييم — يُراجع إدارياً خلال 24 ساعة (Apple 1.2).
  Future<void> _reportReview(ReviewModel r) async {
    final reasonCtrl = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('الإبلاغ عن التقييم'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('ما سبب البلاغ؟', style: AppType.body),
            const SizedBox(height: AppSpace.md),
            TextField(
              controller: reasonCtrl,
              maxLines: 3,
              maxLength: 500,
              decoration: const InputDecoration(
                hintText: 'مثال: محتوى مخالف أو غير لائق',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('إرسال البلاغ'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      await ApiClient.post('/reviews/${r.id}/report', {
        'reason': reasonCtrl.text.trim(),
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('تم إرسال البلاغ — سيراجعه فريقنا خلال 24 ساعة'),
          backgroundColor: AppColors.success,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('تعذّر إرسال البلاغ: ${e.message}'),
          backgroundColor: AppColors.error,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final worker = widget.worker;
    final currency = ref.watch(currencyProvider);
    final isFav = ref.watch(favoritesProvider).contains(worker.id);
    ref.watch(reviewsProvider);
    final reviews = ref.read(reviewsProvider.notifier);
    final workerReviews = reviews.forWorker(worker.id);

    // The search API already carries a rating and a review count, so the
    // summary numbers fall back to them until the per-review rows arrive.
    // Without this the card says 4.7 (18) and the profile says "بلا تقييمات".
    final hasReviewRows = workerReviews.isNotEmpty;
    final average = hasReviewRows
        ? reviews.averageFor(worker.id)
        : worker.rating;
    final reviewCount = hasReviewRows
        ? workerReviews.length
        : worker.reviewCount;

    return Scaffold(
      backgroundColor: context.pageBg,
      body: Column(
        children: [
          Expanded(
            child: RefreshIndicator(
              color: AppColors.primary,
              onRefresh: _loadReviews,
              child: CustomScrollView(
                slivers: [
                  _ProfileAppBar(
                    worker: worker,
                    isFav: isFav,
                    heroScope: widget.heroScope,
                    onFavToggle: () {
                      Haptics.light();
                      ref.read(favoritesProvider.notifier).toggle(worker.id);
                    },
                  ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.only(
                        top: AppSpace.xl,
                        bottom: AppSpace.huge,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Reveal(
                            index: 1,
                            child: _IdentityBlock(worker: worker),
                          ),
                          const SizedBox(height: AppSpace.lg),
                          Reveal(
                            index: 2,
                            child: _StatsRow(
                              worker: worker,
                              rate: currency.format(worker.hourlyRate),
                              average: average,
                              reviewCount: reviewCount,
                            ),
                          ),
                          const SizedBox(height: AppSpace.xxl),
                          Reveal(
                            index: 3,
                            child: _Section(
                              title: 'نبذة',
                              child: Text(
                                worker.about,
                                style: AppType.body.copyWith(
                                  color: context.mutedText,
                                ),
                              ),
                            ),
                          ),
                          if (worker.skills.isNotEmpty) ...[
                            const SizedBox(height: AppSpace.lg),
                            Reveal(
                              index: 4,
                              child: _Section(
                                title: 'المهارات',
                                child: _SkillsBlock(skills: worker.skills),
                              ),
                            ),
                          ],
                          const SizedBox(height: AppSpace.lg),
                          Reveal(
                            index: 5,
                            child: _Section(
                              title: 'التقييمات ($reviewCount)',
                              trailing: average > 0
                                  ? _AverageChip(average: average)
                                  : null,
                              child: _reviewsLoading
                                  ? const _ReviewsSkeleton()
                                  : _reviewsError != null
                                  ? _LoadFailed(
                                      message: _reviewsError!,
                                      onRetry: _loadReviews,
                                    )
                                  : workerReviews.isEmpty
                                  ? _EmptyReviews(workerName: worker.name)
                                  : _ReviewsBlock(
                                      reviews: workerReviews,
                                      onReport: _reportReview,
                                    ),
                            ),
                          ),
                          Reveal(
                            index: 6,
                            child: _SimilarWorkersBlock(current: worker),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          _BookingBar(
            price: currency.format(worker.hourlyRate),
            isAvailable: worker.isAvailable,
            onChat: _openChat,
            onBook: _openBooking,
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────
// App bar — the avatar here is the Hero partner of `WorkerCard`'s avatar.
// ─────────────────────────────────────────────────────────────────
class _ProfileAppBar extends StatelessWidget {
  final WorkerModel worker;
  final bool isFav;
  final VoidCallback onFavToggle;
  final String heroScope;

  const _ProfileAppBar({
    required this.worker,
    required this.isFav,
    required this.onFavToggle,
    required this.heroScope,
  });

  @override
  Widget build(BuildContext context) {
    return SliverAppBar(
      expandedHeight: 258,
      pinned: true,
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      leading: const Padding(
        padding: EdgeInsetsDirectional.only(
          top: AppSpace.sm,
          start: AppSpace.sm,
        ),
        child: _CircleBack(),
      ),
      actions: [
        Padding(
          padding: const EdgeInsetsDirectional.only(
            top: AppSpace.sm,
            end: AppSpace.sm,
          ),
          child: _CircleFrame(
            child: AnimatedLikeButton(
              key: ValueKey('fav-$isFav'),
              initialLiked: isFav,
              size: 22,
              activeColor: AppColors.error,
              onChanged: (_) => onFavToggle(),
            ),
          ),
        ),
      ],
      flexibleSpace: FlexibleSpaceBar(
        background: Stack(
          fit: StackFit.expand,
          children: [
            Hero(
              tag: 'worker-avatar-$heroScope-${worker.id}',
              child: AppImage(
                url: worker.imageUrl,
                width: double.infinity,
                height: 258,
              ),
            ),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.bottomCenter,
                  end: Alignment.topCenter,
                  stops: [0, 0.45, 1],
                  colors: [
                    Color(0xCC0F172A),
                    Color(0x400F172A),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
            PositionedDirectional(
              start: AppSpace.gutter,
              end: AppSpace.gutter,
              bottom: AppSpace.lg,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Hero(
                    tag: 'worker-name-$heroScope-${worker.id}',
                    child: Material(
                      type: MaterialType.transparency,
                      child: Text(
                        worker.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppType.display.copyWith(color: Colors.white),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpace.xs + 2),
                  Row(
                    children: [
                      Icon(
                        AppIcons.category(worker.category),
                        size: 15,
                        color: Colors.white70,
                      ),
                      const SizedBox(width: AppSpace.xs + 1),
                      Flexible(
                        child: Text(
                          worker.location.trim().isEmpty
                              ? worker.category
                              : '${worker.category} • ${worker.location}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppType.caption.copyWith(
                            color: Colors.white70,
                          ),
                        ),
                      ),
                      if (worker.verified) ...[
                        const SizedBox(width: AppSpace.sm),
                        const Icon(
                          Icons.verified_rounded,
                          size: 15,
                          color: Colors.white,
                          semanticLabel: 'حساب موثّق',
                        ),
                      ],
                    ],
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

class _CircleBack extends StatelessWidget {
  const _CircleBack();

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'رجوع',
      child: SizedBox(
        width: AppSpace.touch,
        height: AppSpace.touch,
        child: Material(
          color: Colors.black.withValues(alpha: 0.32),
          shape: const CircleBorder(),
          clipBehavior: Clip.antiAlias,
          child: IconButton(
            tooltip: 'رجوع',
            padding: EdgeInsets.zero,
            iconSize: 20,
            color: Colors.white,
            onPressed: () => Navigator.of(context).maybePop(),
            icon: const Icon(Icons.arrow_forward_rounded),
          ),
        ),
      ),
    );
  }
}

class _CircleFrame extends StatelessWidget {
  final Widget child;

  const _CircleFrame({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: AppSpace.touch,
      height: AppSpace.touch,
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.32),
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: child,
    );
  }
}

// ─────────────────────────────────────────────────────────────────
// Identity pills
// ─────────────────────────────────────────────────────────────────
class _IdentityBlock extends StatelessWidget {
  final WorkerModel worker;

  const _IdentityBlock({required this.worker});

  @override
  Widget build(BuildContext context) {
    final experience = worker.realExperienceYears ?? 0;

    return Padding(
      padding: AppSpace.page,
      child: Wrap(
        spacing: AppSpace.sm,
        runSpacing: AppSpace.sm,
        children: [
          _Pill(
            icon: AppIcons.category(worker.category),
            label: worker.category,
            color: AppColors.primary,
          ),
          if (worker.location.trim().isNotEmpty)
            _Pill(
              icon: Icons.place_rounded,
              label: worker.location,
              color: context.mutedText,
            ),
          if (experience > 0)
            _Pill(
              icon: Icons.timeline_rounded,
              label: '$experience سنوات خبرة',
              color: AppColors.accent,
            ),
          StatusPill(
            label: worker.isAvailable ? 'متاحة الآن' : 'مشغولة',
            color: worker.isAvailable ? AppColors.success : AppColors.warning,
            animate: worker.isAvailable,
          ),
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const _Pill({required this.icon, required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.md,
        vertical: AppSpace.xs + 3,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: color.withValues(alpha: 0.22)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: AppSpace.xs + 2),
          Text(label, style: AppType.caption.copyWith(color: color)),
        ],
      ),
    );
  }
}

class StatusPill extends StatelessWidget {
  final String label;
  final Color color;
  final bool animate;

  const StatusPill({
    super.key,
    required this.label,
    required this.color,
    this.animate = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.md,
        vertical: AppSpace.xs + 3,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          PresenceDot(color: color, size: 7, animate: animate),
          const SizedBox(width: AppSpace.xs + 2),
          Text(label, style: AppType.micro.copyWith(color: color)),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────
// Stats
// ─────────────────────────────────────────────────────────────────
class _StatsRow extends StatelessWidget {
  final WorkerModel worker;
  final String rate;
  final double average;
  final int reviewCount;

  const _StatsRow({
    required this.worker,
    required this.rate,
    required this.average,
    required this.reviewCount,
  });

  @override
  Widget build(BuildContext context) {
    final rated = average > 0;

    return Padding(
      padding: AppSpace.page,
      child: Row(
        children: [
          _StatTile(
            icon: Icons.star_rounded,
            value: rated ? average.toStringAsFixed(1) : '—',
            label: rated ? 'من $reviewCount تقييم' : 'بلا تقييمات',
            color: AppColors.warning,
          ),
          _StatTile(
            icon: Icons.work_history_rounded,
            value: '${worker.jobsCompleted}',
            label: 'مهمة مكتملة',
            color: AppColors.primary,
          ),
          _StatTile(
            icon: Icons.schedule_rounded,
            value: rate,
            label: 'للساعة',
            color: AppColors.success,
          ),
        ],
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  final IconData icon;
  final String value;
  final String label;
  final Color color;

  const _StatTile({
    required this.icon,
    required this.value,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Semantics(
        container: true,
        excludeSemantics: true,
        label: '$label: $value',
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: AppSpace.xs),
          padding: const EdgeInsets.symmetric(
            vertical: AppSpace.lg,
            horizontal: AppSpace.sm,
          ),
          decoration: BoxDecoration(
            color: context.surface,
            borderRadius: AppRadius.tile,
            border: Border.all(color: context.stroke),
            boxShadow: AppElevation.resting,
          ),
          child: Column(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 18, color: color),
              ),
              const SizedBox(height: AppSpace.sm),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  value,
                  maxLines: 1,
                  style: AppType.subtitle.copyWith(
                    fontSize: 17,
                    color: context.ink,
                  ),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppType.micro.copyWith(color: context.mutedText),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────
// Section shell
// ─────────────────────────────────────────────────────────────────
class _Section extends StatelessWidget {
  final String title;
  final Widget? trailing;
  final Widget child;

  const _Section({required this.title, required this.child, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: AppSpace.page,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 3,
                height: 16,
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
              ),
              const SizedBox(width: AppSpace.sm),
              Flexible(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.subtitle.copyWith(
                    fontSize: 17,
                    color: context.ink,
                  ),
                ),
              ),
              const Spacer(),
              ?trailing,
            ],
          ),
          const SizedBox(height: AppSpace.md),
          child,
        ],
      ),
    );
  }
}

class _AverageChip extends StatelessWidget {
  final double average;

  const _AverageChip({required this.average});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.star_rounded, size: 16, color: AppColors.warning),
        const SizedBox(width: AppSpace.xs),
        Text(
          average.toStringAsFixed(1),
          style: AppType.label.copyWith(color: context.ink),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────
// Skills
// ─────────────────────────────────────────────────────────────────
class _SkillsBlock extends StatelessWidget {
  final List<String> skills;

  const _SkillsBlock({required this.skills});

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: AppSpace.sm,
      runSpacing: AppSpace.sm,
      children: [
        for (final skill in skills)
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpace.md,
              vertical: AppSpace.xs + 4,
            ),
            decoration: BoxDecoration(
              color: context.surface,
              borderRadius: BorderRadius.circular(AppRadius.sm),
              border: Border.all(color: context.stroke),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.check_circle_rounded,
                  size: 14,
                  color: AppColors.primary,
                ),
                const SizedBox(width: AppSpace.xs + 2),
                Text(
                  skill,
                  style: AppType.caption.copyWith(color: context.ink),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────
// Reviews
// ─────────────────────────────────────────────────────────────────
class _ReviewsBlock extends StatelessWidget {
  final List<ReviewModel> reviews;
  final ValueChanged<ReviewModel> onReport;

  const _ReviewsBlock({required this.reviews, required this.onReport});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var i = 0; i < reviews.length; i++)
          Padding(
            padding: EdgeInsets.only(
              bottom: i == reviews.length - 1 ? 0 : AppSpace.md,
            ),
            child: PressableScale(
              // ضغطة مطوّلة = بلاغ عن التقييم (Apple 1.2).
              onLongPress: () => onReport(reviews[i]),
              child: Container(
                padding: const EdgeInsets.all(AppSpace.lg),
                decoration: BoxDecoration(
                  color: context.surface,
                  borderRadius: AppRadius.tile,
                  border: Border.all(color: context.stroke),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AppAvatar(
                      url: reviews[i].reviewerImage,
                      radius: 19,
                      label: reviews[i].reviewerName,
                    ),
                    const SizedBox(width: AppSpace.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  reviews[i].reviewerName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppType.caption.copyWith(
                                    color: context.ink,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              const SizedBox(width: AppSpace.sm),
                              _RatingStars(rating: reviews[i].rating),
                            ],
                          ),
                          const SizedBox(height: AppSpace.xs + 2),
                          Text(
                            reviews[i].comment,
                            style: AppType.body.copyWith(
                              fontSize: 13.5,
                              color: context.mutedText,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        const SizedBox(height: AppSpace.md),
        Text(
          'ضغطة مطوّلة على أي تقييم للإبلاغ عنه.',
          style: AppType.micro.copyWith(color: context.mutedText),
        ),
      ],
    );
  }
}

class _RatingStars extends StatelessWidget {
  final double rating;

  const _RatingStars({required this.rating});

  @override
  Widget build(BuildContext context) {
    final filled = rating.round();

    return Semantics(
      label: '$filled من 5',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < 5; i++)
            Icon(
              Icons.star_rounded,
              size: 13,
              color: i < filled ? AppColors.warning : context.stroke,
            ),
        ],
      ),
    );
  }
}

class _ReviewsSkeleton extends StatelessWidget {
  const _ReviewsSkeleton();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var i = 0; i < 2; i++)
          Padding(
            padding: EdgeInsets.only(bottom: i == 0 ? AppSpace.md : 0),
            child: Container(
              padding: const EdgeInsets.all(AppSpace.lg),
              decoration: BoxDecoration(
                color: context.surface,
                borderRadius: AppRadius.tile,
                border: Border.all(color: context.stroke),
              ),
              child: const Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SkeletonLoader(isCircle: true, width: 38, height: 38),
                  SizedBox(width: AppSpace.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SkeletonLoader(width: 110, height: 12),
                        SizedBox(height: AppSpace.sm),
                        SkeletonLoader(height: 12),
                        SizedBox(height: AppSpace.xs),
                        SkeletonLoader(width: 180, height: 12),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _LoadFailed extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _LoadFailed({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpace.lg),
      decoration: BoxDecoration(
        color: context.surface,
        borderRadius: AppRadius.tile,
        border: Border.all(color: context.stroke),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              message,
              style: AppType.caption.copyWith(color: context.mutedText),
            ),
          ),
          const SizedBox(width: AppSpace.md),
          TextButton(onPressed: onRetry, child: const Text('إعادة المحاولة')),
        ],
      ),
    );
  }
}

class _EmptyReviews extends StatelessWidget {
  final String workerName;

  const _EmptyReviews({required this.workerName});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.lg,
        vertical: AppSpace.xl,
      ),
      decoration: BoxDecoration(
        color: context.surface,
        borderRadius: AppRadius.tile,
        border: Border.all(color: context.stroke),
      ),
      child: Column(
        children: [
          const LineArt(kind: ArtKind.noReviews, width: 108),
          const SizedBox(height: AppSpace.md),
          Text(
            'لا توجد تقييمات لـ$workerName بعد',
            textAlign: TextAlign.center,
            style: AppType.label.copyWith(color: context.ink),
          ),
          const SizedBox(height: AppSpace.xs),
          Text(
            'أول من ينجز مهمة هنا سيترك التقييم الأول.',
            textAlign: TextAlign.center,
            style: AppType.caption.copyWith(color: context.mutedText),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────
// Similar workers
// ─────────────────────────────────────────────────────────────────
class _SimilarWorkersBlock extends ConsumerWidget {
  final WorkerModel current;

  const _SimilarWorkersBlock({required this.current});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final similar = getSimilarWorkers(current);
    if (similar.isEmpty) return const SizedBox.shrink();

    final currency = ref.watch(currencyProvider);

    return Padding(
      padding: const EdgeInsets.only(top: AppSpace.lg),
      child: _Section(
        title: 'عاملات مشابهات',
        child: SizedBox(
          height: 104,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            itemCount: similar.length,
            separatorBuilder: (_, _) => const SizedBox(width: AppSpace.sm),
            itemBuilder: (context, i) {
              final w = similar[i];
              return PressableScale(
                onTap: () => Navigator.of(context).pushReplacement(
                  MaterialPageRoute(
                    builder: (_) => WorkerProfileScreen(worker: w),
                  ),
                ),
                child: Semantics(
                  container: true,
                  button: true,
                  label:
                      '${w.name}، ${w.category}، ${currency.format(w.hourlyRate)} للساعة',
                  child: Container(
                    width: 118,
                    padding: const EdgeInsets.all(AppSpace.md),
                    decoration: BoxDecoration(
                      color: context.surface,
                      borderRadius: AppRadius.tile,
                      border: Border.all(color: context.stroke),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        AppAvatar(url: w.imageUrl, radius: 21, label: w.name),
                        const SizedBox(height: AppSpace.sm),
                        Text(
                          w.name.split(' ').first,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppType.caption.copyWith(color: context.ink),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${currency.format(w.hourlyRate)}/س',
                          style: AppType.micro.copyWith(
                            color: AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────
// Booking bar
// ─────────────────────────────────────────────────────────────────
class _BookingBar extends StatelessWidget {
  final String price;
  final bool isAvailable;
  final VoidCallback onChat;
  final VoidCallback onBook;

  const _BookingBar({
    required this.price,
    required this.isAvailable,
    required this.onChat,
    required this.onBook,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: context.surface,
        border: Border(top: BorderSide(color: context.stroke)),
        boxShadow: AppElevation.floating,
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpace.gutter,
            vertical: AppSpace.md,
          ),
          child: Row(
            children: [
              Semantics(
                button: true,
                label: 'محادثة مع العاملة',
                child: SizedBox(
                  width: AppSpace.touch,
                  height: AppSpace.touch,
                  child: IconButton(
                    tooltip: 'مراسلة العاملة',
                    padding: EdgeInsets.zero,
                    onPressed: onChat,
                    icon: const Icon(
                      Icons.chat_bubble_outline_rounded,
                      size: 21,
                      color: AppColors.primary,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppSpace.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      price,
                      style: AppType.title.copyWith(
                        fontSize: 18,
                        color: AppColors.primary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      isAvailable ? 'متاحة للحجز الآن' : 'مشغولة حالياً',
                      style: AppType.micro.copyWith(
                        color: isAvailable
                            ? AppColors.success
                            : AppColors.warning,
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(
                height: 48,
                child: FilledButton.icon(
                  onPressed: onBook,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(130, 48),
                    shape: const StadiumBorder(),
                  ),
                  icon: const Icon(Icons.event_available_rounded, size: 19),
                  label: const Text('احجز الآن'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
