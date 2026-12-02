import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../core/nav/app_nav.dart';
import '../core/theme/app_theme.dart';
import '../core/ui/time_format.dart';
import '../core/theme/adaptive.dart';
import '../core/theme/tokens.dart';
import '../data/catalog.dart';
import '../data/models.dart';
import '../providers/auth_provider.dart';
import '../providers/booking_provider.dart';
import '../providers/currency_provider.dart';
import '../providers/health_provider.dart';
import '../providers/notifications_provider.dart';
import '../providers/recommendations_provider.dart';

import '../widgets/app_icons.dart';
import '../widgets/app_image.dart';
import '../widgets/motion.dart';
import '../widgets/worker_card.dart';
import 'booking_detail_screen.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key, this.onOpenMenu});

  /// تفتح قائمة التنقل في MainShell. تبقى null عند الزائر لأن لا قائمة له.
  final VoidCallback? onOpenMenu;

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  final String _query = '';

  late final PageController _bannerController;
  int _currentBannerIndex = 0;
  Timer? _bannerTimer;

  static const _banners = [
    _HeroBannerData(
      title: 'خصم 50% على أول حجز',
      subtitle: 'استخدم كود SERVI50 عند الحجز واستمتع بالخدمة.',
      chip: 'عرض محدود',
      statLabel: 'قيمة الخصم',
      // نسبة، لا مبلغ ثابت: الكوبون 50% من قيمة الحجز بحد أدنى 20$،
      // فأي رقم مُختلق هنا وعد لا يستطيع الخادم الوفاء به.
      statValue: '50% من قيمة الحجز',
      icon: Icons.local_offer_rounded,
      gradient: LinearGradient(
        colors: [Color(0xFF4F46E5), Color(0xFF6366F1), Color(0xFF7C3AED)],
        begin: Alignment.topRight,
        end: Alignment.bottomLeft,
      ),
      ctaPrimary: 'احجز الآن',
      ctaSecondary: 'التفاصيل',
    ),
    _HeroBannerData(
      title: 'باقة شهرية للمنزل',
      subtitle: 'تنظيف وغسيل وكي بجدولة مرنة وخصم على التعاقد الطويل.',
      chip: 'الأكثر طلباً',
      statLabel: 'تشمل',
      statValue: 'تنظيف + غسيل + كي',
      icon: Icons.workspace_premium_rounded,
      gradient: LinearGradient(
        colors: [Color(0xFF0EA5E9), Color(0xFF2563EB), Color(0xFF4F46E5)],
        begin: Alignment.topRight,
        end: Alignment.bottomLeft,
      ),
      ctaPrimary: 'ابدأ الباقة',
      ctaSecondary: 'قارن الخطط',
    ),
    _HeroBannerData(
      title: 'حجز سريع في نفس اليوم',
      subtitle: 'عاملات متاحات الآن في منطقتك، تصل خلال وقت قصير.',
      chip: 'متاح الآن',
      statLabel: 'الحجز',
      statValue: 'حسب الموعد المتاح',
      icon: Icons.bolt_rounded,
      gradient: LinearGradient(
        colors: [Color(0xFF7C3AED), Color(0xFF9333EA), Color(0xFFEC4899)],
        begin: Alignment.topRight,
        end: Alignment.bottomLeft,
      ),
      ctaPrimary: 'احجز الآن',
      ctaSecondary: 'المناطق المتاحة',
    ),
  ];

  static const _stories = [
    {'icon': 'offers', 'label': 'العروض', 'color': 0xFF2FB78A},
    {'icon': 'deepClean', 'label': 'تنظيف عميق', 'color': 0xFF3B82F6},
    {'icon': 'child', 'label': 'رعاية أطفال', 'color': 0xFF8B5CF6},
    {'icon': 'cooking', 'label': 'طبخ', 'color': 0xFFF59E0B},
    {'icon': 'monthly', 'label': 'باقة شهرية', 'color': 0xFFEF4444},
    {'icon': 'topRated', 'label': 'الأعلى تقييماً', 'color': 0xFF10B981},
  ];

  @override
  void initState() {
    super.initState();
    _bannerController = PageController(initialPage: 0);
    _startBannerTimer();
  }

  @override
  void dispose() {
    _bannerTimer?.cancel();
    _bannerController.dispose();
    super.dispose();
  }

  void _startBannerTimer() {
    _bannerTimer = Timer.periodic(const Duration(seconds: 4), (timer) {
      if (_bannerController.hasClients) {
        _currentBannerIndex = (_currentBannerIndex + 1) % _banners.length;
        _bannerController.animateToPage(
          _currentBannerIndex,
          duration: const Duration(milliseconds: 600),
          curve: Curves.easeInOut,
        );
      }
    });
  }

  /// السحب للتحديث يجدّد الكتالوج نفسه لا صحة الخادم فقط: بلا هذا تبقى آخر
  /// لقطة محفوظة معروضة إلى الأبد حتى مع شبكة تعمل.
  Future<void> _refresh() async {
    await Catalog.hydrate();
    await ref.read(backendHealthProvider.notifier).check();
    if (mounted) setState(() {});
  }

  List<WorkerModel> get _filtered {
    var list = Catalog.workers;
    if (_query.isNotEmpty) {
      list = list
          .where((w) => w.name.contains(_query) || w.category.contains(_query))
          .toList();
    }
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider).user;
    // الزائر يستطيع تصفح الخدمات والأسعار قبل التسجيل.
    final firstName = user?.name.split(' ').first ?? '';

    final filtered = _filtered;

    return Scaffold(
      backgroundColor: context.pageBg,
      body: RefreshIndicator(
        color: AppColors.primary,
        onRefresh: _refresh,
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Reveal(
                index: 0,
                child: Container(
                  decoration: BoxDecoration(gradient: context.headerGradient),
                  padding: EdgeInsets.only(
                    top: MediaQuery.of(context).padding.top + 16,
                    left: 20,
                    right: 20,
                    bottom: 20,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  DateTime.now().hour < 12
                                      ? 'صباح الخير${firstName.isEmpty ? '' : '، $firstName'}'
                                      : (DateTime.now().hour < 18
                                            ? 'مساء الخير${firstName.isEmpty ? '' : '، $firstName'}'
                                            : 'مرحباً${firstName.isEmpty ? '' : '، $firstName'}'),
                                  style: TextStyle(
                                    color: context.mutedText,
                                    fontSize: 13,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  DateTime.now().hour < 12
                                      ? 'هل نجهز لك عاملة لبداية يوم نظيف؟'
                                      : 'رتب جدولك للغد وأنت مرتاح',
                                  style: TextStyle(
                                    color: context.ink,
                                    fontSize: 18,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          // الهدف اللمسي ٤٨ والبطاقة المرئية ٤٠: مسحة الإصبع
                          // مريحة دون تضخيم التصميم.
                          Semantics(
                            button: true,
                            child: GestureDetector(
                              onTap: () {
                                Haptics.light();
                                context.push('/search');
                              },
                              child: Tooltip(
                                message: 'بحث وفلترة',
                                child: SizedBox(
                                  width: 48,
                                  height: 48,
                                  child: Center(
                                    child: Container(
                                      width: 40,
                                      height: 40,
                                      decoration: BoxDecoration(
                                        color: AppColors.primaryLight,
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: const Icon(
                                        Icons.search_rounded,
                                        color: AppColors.primary,
                                        size: 21,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Semantics(
                            button: true,
                            child: Tooltip(
                              message: 'الإشعارات',
                              child: GestureDetector(
                                onTap: () => context.push('/notifications'),
                                child: SizedBox(
                                  width: 48,
                                  height: 48,
                                  child: Center(
                                    child: Stack(
                                      children: [
                                        Container(
                                          width: 40,
                                          height: 40,
                                          decoration: BoxDecoration(
                                            color: AppColors.primaryLight,
                                            borderRadius: BorderRadius.circular(
                                              12,
                                            ),
                                          ),
                                          child: const Icon(
                                            Icons.notifications_rounded,
                                            color: AppColors.primary,
                                            size: 20,
                                          ),
                                        ),
                                        Positioned(
                                          top: 4,
                                          left: 4,
                                          child: Consumer(
                                            builder: (context, ref, _) {
                                              final unread = ref.watch(
                                                unreadCountProvider,
                                              );
                                              if (unread == 0) {
                                                return const SizedBox.shrink();
                                              }
                                              return Container(
                                                padding: const EdgeInsets.all(
                                                  3.5,
                                                ),
                                                decoration: const BoxDecoration(
                                                  color: AppColors.error,
                                                  shape: BoxShape.circle,
                                                ),
                                                constraints:
                                                    const BoxConstraints(
                                                      minWidth: 17,
                                                    ),
                                                child: Text(
                                                  '$unread',
                                                  textAlign: TextAlign.center,
                                                  style: const TextStyle(
                                                    fontSize: 9,
                                                    color: Colors.white,
                                                    fontWeight: FontWeight.w800,
                                                  ),
                                                ),
                                              );
                                            },
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Semantics(
                            button: widget.onOpenMenu != null,
                            label: widget.onOpenMenu == null
                                ? null
                                : 'فتح قائمة التنقل',
                            child: PressableScale(
                              onTap: widget.onOpenMenu,
                              child: AppAvatar(
                                url: user?.imageUrl ?? '',
                                radius: 22,
                                label: user?.name ?? '',
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),

                      // ── حقل البحث ──────────────────────────────────────────────
                      Semantics(
                        button: true,
                        label: 'فتح صفحة البحث',
                        child: PressableScale(
                          onTap: () {
                            Haptics.light();
                            context.push('/search');
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 14,
                            ),
                            decoration: BoxDecoration(
                              color: context.surface,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: AppColors.primary.withAlpha(50),
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: AppColors.primary.withAlpha(20),
                                  blurRadius: 20,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.search_rounded,
                                  color: AppColors.primary,
                                  size: 28,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'ابحث عن خدمة...',
                                        style: TextStyle(
                                          color: context.ink,
                                          fontWeight: FontWeight.w800,
                                          fontSize: 14,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        'مثال: أحتاج عاملة لتنظيف المنزل غداً',
                                        style: TextStyle(
                                          color: context.mutedText,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: AppColors.primaryLight,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: const Icon(
                                    Icons.search_rounded,
                                    color: AppColors.primary,
                                    size: 20,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // ── Upcoming booking card ─────────────────────────────────────────
            // يسبق كل شيء عند وجود حجز حيّ: أهم معلومة عملية للمستخدم.
            SliverToBoxAdapter(
              child: Reveal(
                index: 1,
                child: Consumer(
                  builder: (context, ref, _) {
                    final bookings = ref.watch(myBookingsProvider);
                    final upcoming = bookings
                        .where(
                          (b) =>
                              b.status == BookingStatus.confirmed ||
                              b.status == BookingStatus.pending,
                        )
                        .toList();
                    if (upcoming.isEmpty) return const SizedBox.shrink();
                    final next = upcoming.first;
                    return Padding(
                      padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                      child: Semantics(
                        button: true,
                        label: 'حجزك القادم، ${next.workerName}',
                        child: PressableScale(
                          onTap: () => AppNav.push(
                            context,
                            BookingDetailScreen(booking: next),
                          ),
                          child: Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              gradient: context.heroSoftGradient,
                              borderRadius: BorderRadius.circular(18),
                            ),
                            child: Row(
                              children: [
                                AppAvatar(
                                  url: next.workerImage,
                                  radius: 22,
                                  label: next.workerName,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'حجزك القادم',
                                        style: TextStyle(
                                          color: Colors.white.withValues(
                                            alpha: 0.85,
                                          ),
                                          fontSize: 11,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '${next.workerName} • ${iraqiDayMonth(next.date)} — ${next.timeSlot}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w800,
                                          fontSize: 13.5,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const Icon(
                                  Icons.chevron_left_rounded,
                                  color: Colors.white70,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),

            // ── Stories ──────────────────────────────────────────────────────────
            SliverToBoxAdapter(
              child: Reveal(
                index: 2,
                child: SizedBox(
                  height: 90,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
                    itemCount: _stories.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 12),
                    itemBuilder: (_, i) {
                      final s = _stories[i];
                      final color = Color(s['color'] as int);
                      return Column(
                        children: [
                          Container(
                            width: 52,
                            height: 52,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: LinearGradient(
                                colors: [color, color.withAlpha(160)],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              border: Border.all(
                                color: color.withAlpha(120),
                                width: 2.5,
                              ),
                            ),
                            child: Icon(
                              AppIcons.quickAction(s['icon'] as String),
                              size: 22,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            s['label'] as String,
                            style: TextStyle(
                              color: context.ink,
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ),

            // ── Auto-Scrolling Banners ──────────────────────────────────────────
            SliverToBoxAdapter(
              child: Reveal(
                index: 3,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                  child: Column(
                    children: [
                      SizedBox(
                        height: 212,
                        child: PageView.builder(
                          controller: _bannerController,
                          onPageChanged: (i) {
                            if (!mounted) return;
                            setState(() => _currentBannerIndex = i);
                          },
                          itemCount: _banners.length,
                          itemBuilder: (_, i) {
                            return Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 2,
                              ),
                              child: Semantics(
                                button: true,
                                label: _banners[i].title,
                                child: PressableScale(
                                  onTap: () {
                                    Haptics.light();
                                    switch (i) {
                                      case 0:
                                        context.push('/booking');
                                        break;
                                      case 1:
                                        context.push('/offers');
                                        break;
                                      default:
                                        context.push('/search');
                                    }
                                  },
                                  child: _HeroBannerCard(data: _banners[i]),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: List.generate(
                          _banners.length,
                          (i) => AnimatedContainer(
                            duration: const Duration(milliseconds: 260),
                            margin: const EdgeInsets.symmetric(horizontal: 3),
                            width: _currentBannerIndex == i ? 24 : 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: _currentBannerIndex == i
                                  ? AppColors.primary
                                  : AppColors.primary.withValues(alpha: 0.24),
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // ── Recommendations section ──────────────────────────────────────
            SliverToBoxAdapter(
              child: Reveal(
                index: 4,
                child: Consumer(
                  builder: (context, ref, _) {
                    final recommended = ref.watch(recommendationsProvider);
                    if (recommended.isEmpty) return const SizedBox.shrink();
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.star_rounded,
                                  size: 20,
                                  color: AppColors.accent,
                                ),
                                const SizedBox(width: 8),
                                const Text(
                                  'مناسب لك',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 16,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          SizedBox(
                            height: 130,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 20,
                              ),
                              itemCount: recommended.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(width: 10),
                              itemBuilder: (context, i) {
                                final w = recommended[i];
                                return Semantics(
                                  button: true,
                                  label: 'عرض ملف ${w.name}',
                                  child: PressableScale(
                                    // مسار موحّد بدل دفع الشاشة مباشرة:
                                    // الانتقال fadeThrough بلا انزلاق يقاتل الطيران.
                                    onTap: () =>
                                        context.push('/worker/${w.id}'),
                                    child: Container(
                                      width: 110,
                                      padding: const EdgeInsets.all(10),
                                      decoration: BoxDecoration(
                                        color: AppColors.accent.withValues(
                                          alpha: 0.06,
                                        ),
                                        borderRadius: BorderRadius.circular(16),
                                        border: Border.all(
                                          color: AppColors.accent.withValues(
                                            alpha: 0.2,
                                          ),
                                        ),
                                      ),
                                      child: Column(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          AppAvatar(
                                            url: w.imageUrl,
                                            radius: 24,
                                            label: w.name,
                                          ),
                                          const SizedBox(height: 6),
                                          Text(
                                            w.name.split(' ').first,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                          Text(
                                            '${ref.watch(currencyProvider).format(w.hourlyRate)}/س',
                                            style: const TextStyle(
                                              fontSize: 10,
                                              color: AppColors.accent,
                                              fontWeight: FontWeight.w600,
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
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),

            // ── Section title ─────────────────────────────────────────────────
            SliverToBoxAdapter(
              child: Reveal(
                index: 5,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 24, 20, 12),
                  child: Row(
                    children: [
                      const Text(
                        'اكتشف المزيد',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 18,
                          letterSpacing: 0.3,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.primaryLight,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: AppColors.primary.withAlpha(50),
                          ),
                        ),
                        child: Text(
                          '${filtered.length}',
                          style: const TextStyle(
                            color: AppColors.primary,
                            fontWeight: FontWeight.w800,
                            fontSize: 13,
                          ),
                        ),
                      ),
                      // اللقطة المحفوظة تُعرض حين لا شبكة، ويجب أن تُسمّى
                      // باسمها بدل أن توهم المستخدم أنها حالة اليوم.
                      if (Catalog.isStale) ...[
                        const SizedBox(width: 8),
                        _StaleChip(cachedAt: Catalog.cachedAt),
                      ],
                    ],
                  ),
                ),
              ),
            ),

            // ── Worker cards ──────────────────────────────────────────────────
            SliverPadding(
              // آخر بطاقة يجب أن تخرج كاملة فوق شريط التنقل: المحتوى يمتد
              // خلفه لأن extendBody مفعّل، فرقم ثابت لا يكفي — الجهاز
              // ذو الشريط السفلي المدمج يحتاج هامشه فوق ارتفاع الشريط.
              padding: EdgeInsets.fromLTRB(
                AppSpace.gutter,
                0,
                AppSpace.gutter,
                MediaQuery.paddingOf(context).bottom +
                    AppTabMetrics.customerHeight,
              ),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate(
                  (ctx, i) => Padding(
                    padding: const EdgeInsets.only(bottom: AppSpace.md),
                    child: WorkerCard(
                      worker: filtered[i],
                      staggerIndex: i,
                      // المسار الموحّد /worker/:id: الـ Hero في البطاقة يطير
                      // إلى ترويسة الملف مع انتقال fadeThrough بلا انزلاق.
                      onTap: () => context.push('/worker/${filtered[i].id}'),
                    ),
                  ),
                  childCount: filtered.length,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeroBannerData {
  final String title;
  final String subtitle;
  final String chip;
  final String statLabel;
  final String statValue;
  final IconData icon;
  final LinearGradient gradient;
  final String ctaPrimary;
  final String ctaSecondary;

  const _HeroBannerData({
    required this.title,
    required this.subtitle,
    required this.chip,
    required this.statLabel,
    required this.statValue,
    required this.icon,
    required this.gradient,
    required this.ctaPrimary,
    required this.ctaSecondary,
  });
}

class _HeroBannerCard extends ConsumerWidget {
  final _HeroBannerData data;

  const _HeroBannerCard({required this.data});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Container(
      decoration: BoxDecoration(
        gradient: data.gradient,
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [
          BoxShadow(
            color: Color(0x334F46E5),
            blurRadius: 18,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            left: -30,
            top: -24,
            child: Container(
              width: 130,
              height: 130,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.08),
                shape: BoxShape.circle,
              ),
            ),
          ),
          Positioned(
            right: -18,
            bottom: -20,
            child: Container(
              width: 110,
              height: 110,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(32),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        data.chip,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const Spacer(),
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(data.icon, color: Colors.white, size: 22),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  data.title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 19,
                    height: 1.3,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  data.subtitle,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.9),
                    fontSize: 13,
                    height: 1.45,
                  ),
                ),
                const Spacer(),
                Row(
                  children: [
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              data.statLabel,
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.8),
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              data.statValue,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        data.ctaPrimary,
                        style: const TextStyle(
                          color: AppColors.primary,
                          fontWeight: FontWeight.w800,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        data.ctaSecondary,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// وسم صدق بجانب عدد العاملات: المعروض لقطة محفوظة، وقتها معروف للمستخدم.
class _StaleChip extends StatelessWidget {
  final DateTime? cachedAt;
  const _StaleChip({required this.cachedAt});

  @override
  Widget build(BuildContext context) {
    final at = cachedAt;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.warning.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.warning.withValues(alpha: 0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.cloud_off_rounded,
            size: 13,
            color: AppColors.warning,
          ),
          const SizedBox(width: 5),
          Text(
            at == null ? 'محفوظة' : 'محفوظة • ${timeAgo(at)}',
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: AppColors.warning,
            ),
          ),
        ],
      ),
    );
  }
}
