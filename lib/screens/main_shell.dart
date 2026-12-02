import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../core/api/outbox.dart';
import '../core/theme/app_theme.dart';
import '../core/theme/adaptive.dart';
import '../core/theme/tokens.dart';
import '../data/models.dart';
import '../l10n/app_localizations.dart';
import '../providers/auth_provider.dart';
import '../providers/booking_provider.dart';
import '../providers/health_provider.dart';
import '../providers/notifications_provider.dart';
import '../providers/platform_provider.dart';
import '../providers/reminders_provider.dart';
import '../widgets/app_image.dart';
import '../widgets/motion.dart';
import '../widgets/pending_writes_bar.dart';
import 'chat_list_screen.dart';
import 'home_screen.dart';
import 'my_bookings_screen.dart';
import 'profile_screen.dart';
import 'search_screen.dart';
import 'worker_dashboard_screen.dart';
import 'worker_requests_screen.dart';
import 'worker_schedule_screen.dart';
import 'unsupported_role_screen.dart';
import '../core/nav/app_nav.dart';

class MainShell extends ConsumerStatefulWidget {
  const MainShell({super.key});

  @override
  ConsumerState<MainShell> createState() => _MainShellState();
}

class _MainShellState extends ConsumerState<MainShell>
    with WidgetsBindingObserver {
  int _index = 0;
  final _shellKey = GlobalKey<ScaffoldState>();

  /// القائمة الجانبية هي مركز التنقل؛ أيقونة الصورة الشخصية تفتحها،
  /// لأن السحب من الحافة غير مكتشَف ولا يعمل على المتصفح.
  void _openMenu() {
    Haptics.light();
    _shellKey.currentState?.openDrawer();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      NotificationsBus.sink = (title, body, icon) {
        ref
            .read(notificationsProvider.notifier)
            .addNotification(
              AppNotification(
                id: DateTime.now().millisecondsSinceEpoch.toString(),
                title: title,
                body: body,
                icon: icon,
                time: DateTime.now(),
              ),
            );
      };
      for (final p in NotificationsBus.drain()) {
        NotificationsBus.sink!(p.title, p.body, p.icon);
      }
      ref
          .read(remindersProvider.notifier)
          .scanUpcoming(ref.read(myBookingsProvider));
    });
  }

  /// رجوع التطبيق للأمام هو أكثر إشارة تعتمد أن الشبكة رجعّت على الجوال:
  /// لا يحتاج المستخدم يفتح الشاشة ويضغط زرّاً ليُكتشف الانقطاع.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    if (ref.read(outboxProvider).isEmpty) return;
    ref.read(outboxSyncProvider.notifier).sync();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _openBooking() {
    context.push('/booking');
  }

  @override
  Widget build(BuildContext context) {
    // منقطعة → متصلة: هذه اللحظة هي وقت تصريف صف الكتابات، بلا انتظار زرّ
    // من المستخدم. المستمع هنا لا داخل الـ notifier لأن بناء ذلك الـ provider
    // لا يسمح بـ ref.listen فيه.
    ref.listen(backendHealthProvider, (previous, next) {
      final wasDown = previous?.reachable == false;
      if (!wasDown || next.reachable != true) return;
      ref.read(outboxSyncProvider.notifier).sync();
    });
    final authState = ref.watch(authProvider);
    // الزائر: تصفح الخدمات والأسعار بدون حساب (App Store 5.1.1(v)).
    final user = authState.user;
    if (user == null) return const GuestShell();
    final health = ref.watch(backendHealthProvider);
    final showOfflineBanner = !health.reachable;
    final maintenance = ref.watch(maintenanceBannerProvider);
    final flags = ref.watch(platformFlagsProvider);
    final isWebDashboardRole =
        user.role == AppRole.company || user.role == AppRole.admin;

    if (isWebDashboardRole) {
      // لوحة الشركات والإدارة على موقع Servi: صفحة واحدة صريحة بدل
      // شريط تبويبات فيه لوحة فارغة.
      return Scaffold(
        appBar: AppBar(
          title: Text(
            user.role == AppRole.company ? 'حساب شركة' : 'حساب إدارة',
          ),
        ),
        drawer: _AppDrawer(user: user),
        body: Column(
          children: [
            if (maintenance != null) MaintenanceBar(message: maintenance),
            if (showOfflineBanner)
              OfflineBar(
                onRetry: () => ref.read(backendHealthProvider.notifier).check(),
              ),
            const PendingWritesBar(),
            Expanded(child: UnsupportedRoleScreen(role: user.role)),
          ],
        ),
      );
    }

    final tabs = _tabsForRole(user.role, flags);
    final safeIndex = _index < tabs.length ? _index : 0;
    final showPrimaryAction = user.role == AppRole.customer;

    return Scaffold(
      key: _shellKey,
      appBar: _bannerAppBar(showOfflineBanner, maintenance),
      drawer: _AppDrawer(user: user),
      body: Column(
        children: [
          // شريط الكتابات المعلّقة: لا يختفي إلا حين يفرغ الصف فعلاً.
          const PendingWritesBar(),
          Expanded(
            child: IndexedStack(
              index: safeIndex,
              children: tabs.map((t) => t.screen).toList(),
            ),
          ),
        ],
      ),
      extendBody: true,
      // الفعل الأساسي داخل الشريط نفسه لا عائم فوقه: الزر العائم كان يُحسب
      // على أربعة مواضع فتقع تحتها خمسة، فيُبتلع تبويب «الحجوزات».
      bottomNavigationBar: _AppTabBar(
        tabs: tabs,
        selectedIndex: safeIndex,
        onTap: (i) => setState(() => _index = i),
        onPrimaryAction: showPrimaryAction ? _openBooking : null,
      ),
    );
  }

  /// شريطا الصيانة وانقطاع الشبكة فوق المحتوى مباشرة: لا يستبدلان الـ AppBar
  /// حين لا سبب لعرضهما، وإلا بقيت الشاشة بلا عنوان فارغة.
  PreferredSizeWidget? _bannerAppBar(
    bool showOfflineBanner,
    String? maintenance,
  ) {
    if (maintenance == null && !showOfflineBanner) return null;
    final height =
        (maintenance != null ? 40 : 0) + (showOfflineBanner ? 34 : 0);
    return PreferredSize(
      preferredSize: Size.fromHeight(height.toDouble()),
      child: Column(
        children: [
          if (maintenance != null) MaintenanceBar(message: maintenance),
          if (showOfflineBanner)
            OfflineBar(
              onRetry: () => ref.read(backendHealthProvider.notifier).check(),
            ),
        ],
      ),
    );
  }

  List<_Tab> _tabsForRole(AppRole role, PlatformFlags flags) {
    final t = AppLocalizations.of(context)!;
    final chat = flags.chatEnabled
        ? _Tab(
            t.tabChat,
            Icons.chat_bubble_outline_rounded,
            Icons.chat_bubble_rounded,
            const ChatListScreen(),
          )
        : null;
    if (role != AppRole.worker) {
      return [
        _Tab(
          t.tabHome,
          Icons.home_outlined,
          Icons.home_rounded,
          HomeScreen(onOpenMenu: _openMenu),
        ),
        _Tab(
          t.tabServices,
          Icons.search_rounded,
          Icons.manage_search_rounded,
          const SearchScreen(),
        ),
        _Tab(
          t.tabBookings,
          Icons.book_online_outlined,
          Icons.book_online_rounded,
          const MyBookingsScreen(),
        ),
        ?chat,
        _Tab(
          t.tabProfile,
          Icons.person_outline_rounded,
          Icons.person_rounded,
          const ProfileScreen(),
        ),
      ];
    }
    return [
      _Tab(
        t.tabDashboard,
        Icons.dashboard_outlined,
        Icons.dashboard_rounded,
        const WorkerDashboardScreen(),
      ),
      _Tab(
        t.tabSchedule,
        Icons.calendar_month_outlined,
        Icons.calendar_month_rounded,
        const WorkerScheduleScreen(),
      ),
      _Tab(
        t.tabRequests,
        Icons.mark_email_unread_outlined,
        Icons.mark_email_read_rounded,
        const WorkerRequestsScreen(),
      ),
      ?chat,
      _Tab(
        t.tabProfile,
        Icons.person_outline_rounded,
        Icons.person_rounded,
        const ProfileScreen(),
      ),
    ];
  }
}

/// تبويب واحد في شريط التنقل السفلي. «حجز جديد» ليس تبويبًا بل فعل فوق
/// الشريط، فعدّ المواضع يبقى مساويًا لعدد الشاشات بلا فجوات.
class _Tab {
  final String label;
  final IconData icon;
  final IconData? selectedIcon;
  final Widget screen;

  const _Tab(this.label, this.icon, this.selectedIcon, this.screen);
}

/// بانر وضع الصيانة: نصه يأتي من أعلام الخادم، ولا يُعرض حين لا صيانة معلنة.
class MaintenanceBar extends StatelessWidget {
  final String message;
  const MaintenanceBar({super.key, required this.message});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.primary,
      child: SafeArea(
        bottom: false,
        // الارتفاع من المضمون: مع تكبير النص الصفّ يمدّ بدل ما يُقصّ الرسالة.
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.construction_rounded,
                size: 15,
                color: Colors.white,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  message,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class OfflineBar extends StatelessWidget {
  final VoidCallback onRetry;
  const OfflineBar({super.key, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.warning.withValues(alpha: 0.15),
      child: SafeArea(
        bottom: false,
        // ارتفاع من المضمون لا رقم ثابت: مع تكبير النص الصفّ يمدّ، و«إعادة
        // المحاولة» تحتاج ٤٨ قابلة للضغط لا زاوية صغيرة مقصوصة.
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.wifi_off_rounded,
                size: 14,
                color: AppColors.warning,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  'لا يوجد اتصال بالخادم — قد لا تُحمَل بعض البيانات',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: context.ink,
                  ),
                ),
              ),
              TextButton(
                onPressed: onRetry,
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  minimumSize: const Size(56, 44),
                ),
                child: const Text(
                  'إعادة المحاولة',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// شريط التبويب السفلي بأسلوب التنقل في Apple: سطح زجاجي يمتد بعرض الشاشة،
/// خط فاصل شعري أعلى، ومواضع متساوية بلا فجوة ولا انقطاع، وفوقها فعل واحد.
///
/// الشكل القديم كان جزيرةً عائمة بفجوة وسطى بعرض ٥٦ تحسبها على أربعة مواضع
/// بينما التبويبات خمسة، فيقع الزر العائم فوق تبويب «الحجوزات» ويغطي
/// أيقونته واسمه. المواضع هنا `Expanded` بحتة: لا حساب موضع يمكن أن يخطئ.
class _AppTabBar extends StatelessWidget {
  final List<_Tab> tabs;
  final int selectedIndex;
  final ValueChanged<int> onTap;

  /// زر «حجز جديد»: يُعرض للعميل فقط، ولا مكان له في شريط العامل.
  final VoidCallback? onPrimaryAction;

  const _AppTabBar({
    required this.tabs,
    required this.selectedIndex,
    required this.onTap,
    this.onPrimaryAction,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
        child: Container(
          decoration: BoxDecoration(
            color: context.surface.withValues(alpha: isDark ? 0.76 : 0.86),
            border: Border(
              top: BorderSide(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.10)
                    : AppColors.stroke,
                width: 0.7,
              ),
            ),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (onPrimaryAction != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpace.lg,
                      AppTabMetrics.actionTop,
                      AppSpace.lg,
                      AppTabMetrics.actionBottom,
                    ),
                    child: _PrimaryAction(onPressed: onPrimaryAction!),
                  ),
                SizedBox(
                  height: AppTabMetrics.row,
                  child: Row(
                    children: [
                      for (var i = 0; i < tabs.length; i++)
                        Expanded(child: _buildItem(context, i)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildItem(BuildContext context, int i) {
    final item = tabs[i];
    final selected = selectedIndex == i;
    final icon = selected ? (item.selectedIcon ?? item.icon) : item.icon;

    return Semantics(
      button: true,
      label: 'فتح ${item.label}',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.lightImpact();
          onTap(i);
        },
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // التكبير في Apple إشارة هادئة لا قفزة: مقدار صغير ومنحنى بلا
            // ارتداد، لأن الشريط يبقى على الشاشة دائماً والحركة المتكررة
            // فيه تتعب أسرع من أي مكان آخر.
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 1, end: selected ? 1.06 : 1),
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOutCubic,
              builder: (context, scale, child) =>
                  Transform.scale(scale: scale, child: child),
              child: Icon(
                icon,
                size: 21,
                color: selected ? AppColors.primary : context.mutedText,
              ),
            ),
            const SizedBox(height: 4),
            AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 200),
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                color: selected ? AppColors.primary : context.mutedText,
              ),
              child: Text(
                item.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// زر «حجز جديد»: فعل بلا حشو ولا حدود — النص وأيقونته يطفوان فوق الشريط
/// الزجاجي، فكل ما خلفهما يبقى مرئياً كما هو. الموضع والارتفاع يبقيان
/// محجوزين في `AppTabMetrics` حتى لا تتغير مساحة ما تغطيه الشاشة.
class _PrimaryAction extends StatelessWidget {
  final VoidCallback onPressed;

  const _PrimaryAction({required this.onPressed});

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    // بلا خلفية فلا يوجد خط فاصل يعرّف الزر: اللون وحده يحمله، وفي الوضع
    // الداكن يحتاج درجة أفتح من نفس العلامة وإلا اختفى فوق الخلفية.
    final tint = context.isDark ? AppColors.primarySoft : AppColors.primary;
    return Semantics(
      button: true,
      label: t.newBooking,
      child: PressableScale(
        onTap: onPressed,
        child: SizedBox(
          height: AppTabMetrics.action,
          child: Center(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.add_rounded, size: 19, color: tint),
                const SizedBox(width: 7),
                Text(
                  t.newBooking,
                  style: TextStyle(
                    color: tint,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    height: 1,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// سحبرة التطبيق: مجموعات واضحة بدل قائمة مسطّحة، وكل عنصر يفتح مسار
/// راوتر — حتى يعمل حارس الأدوار ويتحدّث الرابط في نسخة الويب.
class _AppDrawer extends ConsumerWidget {
  final AppUser user;

  const _AppDrawer({required this.user});

  void _open(BuildContext context, String path) {
    Navigator.pop(context);
    Haptics.light();
    context.push(path);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context)!;
    final role = user.role;
    // الأقسام المعطّلة على الخادم لا تظهر أصلاً: عنصر يفتح شاشة بلا بيانات
    // أسوأ من عنصر غير موجود.
    final flags = ref.watch(platformFlagsProvider);

    final account = <_DrawerLink>[
      _DrawerLink(Icons.favorite_rounded, t.favorites, '/favorites'),
      _DrawerLink(Icons.location_on_rounded, t.myAddresses, '/addresses'),
      if (flags.walletEnabled)
        _DrawerLink(Icons.account_balance_wallet_rounded, t.wallet, '/wallet'),
      if (flags.loyaltyEnabled)
        _DrawerLink(Icons.emoji_events_rounded, t.loyaltyPoints, '/loyalty'),
      if (flags.offersEnabled)
        _DrawerLink(Icons.card_giftcard_rounded, t.offersCoupons, '/offers'),
      if (flags.referralEnabled)
        _DrawerLink(Icons.people_alt_rounded, 'إحالة الأصدقاء', '/referral'),
      _DrawerLink(Icons.gavel_rounded, 'نزاعاتي', '/disputes'),
    ];
    final work = <_DrawerLink>[
      _DrawerLink(
        Icons.savings_rounded,
        'أرباحي ومستحقاتي',
        '/settlements',
        roles: const {AppRole.worker, AppRole.company},
      ),
      _DrawerLink(
        Icons.verified_user_outlined,
        'التحقق من الهوية',
        '/kyc',
        roles: const {AppRole.worker},
      ),
      _DrawerLink(
        Icons.admin_panel_settings_rounded,
        'مركز الإدارة',
        '/admin',
        roles: const {AppRole.admin},
      ),
      _DrawerLink(
        Icons.article_outlined,
        'سجل التدقيق',
        '/admin/audit',
        roles: const {AppRole.admin},
      ),
    ];
    final help = <_DrawerLink>[
      _DrawerLink(Icons.help_outline_rounded, t.faq, '/faq'),
      _DrawerLink(Icons.support_agent_rounded, 'تذكرة دعم', '/support'),
      _DrawerLink(Icons.lightbulb_rounded, 'نصائح التنظيف', '/tips'),
      _DrawerLink(Icons.accessibility_new_rounded, 'الإتاحة', '/accessibility'),
    ];

    return Drawer(
      backgroundColor: context.pageBg,
      child: SafeArea(
        child: Column(
          children: [
            _DrawerHeader(user: user),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.only(bottom: 12),
                children: [
                  _drawerSection(context, 'حسابي', account, role, _open),
                  if (_visibleLinks(work, role).isNotEmpty)
                    _drawerSection(context, 'عملي', work, role, _open),
                  _drawerSection(context, 'المساعدة والدعم', help, role, _open),
                ],
              ),
            ),
            _DrawerFooter(
              settingsLabel: t.settings,
              onSettings: () => _open(context, '/settings'),
              onLogout: () => _logout(context, ref),
            ),
          ],
        ),
      ),
    );
  }

  Widget _drawerSection(
    BuildContext context,
    String title,
    List<_DrawerLink> links,
    AppRole role,
    void Function(BuildContext, String) open,
  ) {
    final visible = _visibleLinks(links, role);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 14, 24, 6),
          child: Text(
            title,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.4,
              color: context.mutedText,
            ),
          ),
        ),
        for (final link in visible)
          _DrawerItem(link: link, onTap: () => open(context, link.path)),
      ],
    );
  }

  static List<_DrawerLink> _visibleLinks(
    List<_DrawerLink> links,
    AppRole role,
  ) => [
    for (final l in links)
      if (l.roles == null || l.roles!.contains(role)) l,
  ];

  /// الخروج من السحب بنفس تأكيد شاشة الإعدادات — لا مسار أسهل بلا موافقة.
  Future<void> _logout(BuildContext context, WidgetRef ref) async {
    final navigator = Navigator.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تسجيل الخروج'),
        content: const Text('هل تريد الخروج من حسابك الحالي؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('خروج', style: TextStyle(color: AppColors.error)),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    navigator.pop();
    await ref.read(authProvider.notifier).logout();
  }
}

class _DrawerLink {
  final IconData icon;
  final String label;
  final String path;

  /// null = لكل الأدوار؛ وإلا يظهر العنصر للأدوار المذكورة فقط، حتى لا يضغط
  /// المستخدم على عنصر يرفضه الممرّر فيبدو التطبيق مكسوراً.
  final Set<AppRole>? roles;

  const _DrawerLink(this.icon, this.label, this.path, {this.roles});
}

class _DrawerHeader extends StatelessWidget {
  final AppUser user;
  const _DrawerHeader({required this.user});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: const BoxDecoration(gradient: AppColors.heroGradient),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ClipOval(
                child: SizedBox(
                  width: 56,
                  height: 56,
                  child: AppImage(url: user.imageUrl, width: 56, height: 56),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      user.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      user.email,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              user.role.arabicLabel,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DrawerFooter extends StatelessWidget {
  final String settingsLabel;
  final VoidCallback onSettings;
  final VoidCallback onLogout;

  const _DrawerFooter({
    required this.settingsLabel,
    required this.onSettings,
    required this.onLogout,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: context.surface,
        border: Border(top: BorderSide(color: context.stroke)),
      ),
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      child: Column(
        children: [
          _DrawerItem(
            link: _DrawerLink(Icons.settings_rounded, settingsLabel, ''),
            onTap: onSettings,
          ),
          _DrawerItem(
            link: _DrawerLink(
              Icons.logout_rounded,
              AppLocalizations.of(context)!.logout,
              '',
            ),
            onTap: onLogout,
            destructive: true,
          ),
        ],
      ),
    );
  }
}

class _DrawerItem extends StatelessWidget {
  final _DrawerLink link;
  final VoidCallback onTap;
  final bool destructive;

  const _DrawerItem({
    required this.link,
    required this.onTap,
    this.destructive = false,
  });

  @override
  Widget build(BuildContext context) {
    final accent = destructive ? AppColors.error : AppColors.primary;
    return Semantics(
      button: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
        child: Material(
          color: context.surface,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(14),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              child: Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(link.icon, color: accent, size: 18),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      link.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: destructive ? accent : context.ink,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// واجهة الزائر: تصفح الخدمات والأسعار، وزر تسجيل الدخول عند الحجز.
class GuestShell extends ConsumerStatefulWidget {
  const GuestShell({super.key});

  @override
  ConsumerState<GuestShell> createState() => _GuestShellState();
}

class _GuestShellState extends ConsumerState<GuestShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    // نفس شريط التنقل المستخدم بعد الدخول: اختلاف الشكل بين حالتي
    // الزائر والعضو يوحي بأن أحدهما غير مكتمل.
    final tabs = [
      _Tab(
        t.tabHome,
        Icons.home_outlined,
        Icons.home_rounded,
        const HomeScreen(),
      ),
      _Tab(
        t.tabServices,
        Icons.search_rounded,
        Icons.manage_search_rounded,
        const SearchScreen(),
      ),
      _Tab(
        t.tabProfile,
        Icons.person_outline_rounded,
        Icons.person_rounded,
        const _GuestProfileTab(),
      ),
    ];

    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: tabs.map((x) => x.screen).toList(),
      ),
      extendBody: true,
      bottomNavigationBar: _AppTabBar(
        tabs: tabs,
        selectedIndex: _index,
        onTap: (i) {
          if (i == 2) {
            context.push('/login');
            return;
          }
          setState(() => _index = i);
        },
      ),
    );
  }
}

class _GuestProfileTab extends StatelessWidget {
  const _GuestProfileTab();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.lock_outline_rounded,
                size: 56,
                color: AppColors.muted,
              ),
              const SizedBox(height: 16),
              const Text(
                'سجّل الدخول لإتمام الحجز',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              const Text(
                'يمكنك تصفح الخدمات والأسعار بدون حساب.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.muted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
