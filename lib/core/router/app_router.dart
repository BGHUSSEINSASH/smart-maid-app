import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../nav/shared_axis.dart';
import '../../data/catalog.dart';
import '../../data/models.dart';
import '../../screens/booking_screen.dart';
import '../../screens/address_screen.dart';
import '../../screens/catalog_screen.dart';
import '../../screens/chat_list_screen.dart';
import '../../screens/edit_profile_screen.dart';
import '../../screens/faq_screen.dart';
import '../../screens/favorites_screen.dart';
import '../../features/auth/presentation/login_screen.dart';
import '../../features/auth/presentation/register_screen.dart';
import '../../features/auth/presentation/security_settings_screen.dart';
import '../../screens/loyalty_screen.dart';
import '../../screens/main_shell.dart';
import '../../screens/my_bookings_screen.dart';
import '../../screens/blocked_users_screen.dart';
import '../../screens/my_disputes_screen.dart';
import '../../screens/notifications_screen.dart';
import '../../screens/settings_screen.dart';
import '../../screens/admin_audit_screen.dart';
import '../../screens/offers_screen.dart';
import '../../screens/onboarding_screen.dart';
import '../../screens/payment_screen.dart';
import '../../screens/referral_screen.dart';
import '../../screens/search_screen.dart';
import '../../screens/splash_screen.dart';
import '../../screens/wallet_screen.dart';
import '../../screens/worker_profile_screen.dart';
import '../../screens/active_booking_screen.dart';
import '../../screens/compare_screen.dart';
import '../../screens/tips_screen.dart';
import '../../screens/support_ticket_screen.dart';
import '../../screens/accessibility_screen.dart';
import '../../screens/settlements_screen.dart';
import '../../screens/statement_screen.dart';
import '../../screens/kyc_screen.dart';
import '../../screens/admin_console_screen.dart';
import '../../screens/articles_screen.dart';
import '../../screens/article_reader_screen.dart';
import '../../screens/my_tickets_screen.dart';
import '../../screens/not_found_screen.dart';
import '../../screens/legal_screen.dart';

final rootNavigatorKey = GlobalKey<NavigatorState>();

/// المسارات المقيّدة بأدوار محددة. أي مسار غير مذكور هنا متاح لكل الأدوار.
///
/// `/admin` هو مركز الإدارة بكل أقسامه. أما `/settlements/:month` (الكشف
/// الشهري) فلا يُقفل هنا بالمسار: الكشف يُحمَّل من `GET /settlements/:month`
/// والخادم يشترط دور العاملة عليه وترفضه الرسالة العربية نفسها لغيرها.
const Map<String, Set<AppRole>> _roleRestrictedRoutes = {
  '/admin': {AppRole.admin},
  '/admin/audit': {AppRole.admin},
  '/settlements': {AppRole.worker, AppRole.company},
  '/kyc': {AppRole.worker},
};

/// مسارات تتطلب تسجيل الدخول. ما عداها يُتاح للزائر (تصفح الخدمات
/// والأسعار قبل التسجيل — متطلب App Store 5.1.1(v)).
/// `/help/articles` و`/article/:id` مقصود عدمهما هنا: مركز المساعدة عام
/// على الخادم ولا يحتاج جلسة.
const Set<String> _authRequiredPrefixes = {
  '/booking',
  '/bookings',
  '/payment',
  '/chat',
  '/wallet',
  '/loyalty',
  '/favorites',
  '/addresses',
  '/address',
  '/referral',
  '/settings',
  '/active-booking',
  '/subscription',
  '/support',
  '/security',
  '/blocked',
  '/settlements',
  '/company',
  '/admin',
  '/tips',
  '/assistant',
  '/sos',
  '/kyc',
  '/compare',
  '/accessibility',
  '/invoice',
  '/edit-profile',
  '/notifications',
  '/disputes',
};

bool _requiresAuth(String location) => _authRequiredPrefixes.any(
  (prefix) => location == prefix || location.startsWith('$prefix/'),
);

GoRouter buildRouter(
  bool Function() isLoggedIn, {
  AppRole? Function()? currentRole,
  BookingModel? Function(String id)? bookingById,
}) {
  return GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: '/splash',
    redirect: (context, state) {
      final loggedIn = isLoggedIn();
      final loc = state.matchedLocation;
      if (!loggedIn && _requiresAuth(loc)) {
        return '/login';
      }
      if (loggedIn && (loc == '/splash' || loc == '/login')) {
        return '/';
      }
      // حارس الأدوار: منع وصول دور لمسار مخصص لدور آخر.
      if (loggedIn) {
        final allowed = _roleRestrictedRoutes[loc];
        if (allowed != null) {
          final role = currentRole?.call();
          if (role != null && !allowed.contains(role)) {
            return '/';
          }
        }
      }
      return null;
    },
    routes: [
      GoRoute(
        path: '/splash',
        name: 'splash',
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: '/onboarding',
        name: 'onboarding',
        builder: (context, state) => const OnboardingScreen(),
      ),
      GoRoute(
        path: '/login',
        name: 'login',
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: '/register',
        name: 'register',
        builder: (context, state) => const RegisterScreen(),
      ),
      GoRoute(
        path: '/',
        name: 'shell',
        builder: (context, state) => const MainShell(),
      ),
      GoRoute(
        path: '/worker/:id',
        name: 'worker',
        // محور العمق لا الأفقي: بطاقة العاملة تُطير الصورة والاسم بحركة Hero إلى
        // ترويسة الملف، فأي انزلاق أفقي معها يكون حركتين متنافرتين على نفس
        // البكسل. الروابط الباردة (من الويب أو الإشعار) لا مصدر Hero لها،
        // فالتلاشٍ وحده يعمل بأمان.
        pageBuilder: (context, state) => SharedAxisPage.of(
          context: context,
          key: state.pageKey,
          kind: SharedAxisKind.depth,
          child: () {
            final id = state.pathParameters['id'] ?? '';
            final worker = Catalog.byId(id);
            if (worker == null) {
              return const NotFoundScreen(
                message: 'هذه الخدمة غير متاحة حالياً.',
              );
            }
            return WorkerProfileScreen(
              worker: worker,
              // أي قائمة نقر منها المستخدم تعطي الملف نطاقها، فيطير الوسم
              // الصحيح وحده. بلا بارامتر (رابط بارد أو إشعار) لا مصدر للطيران.
              heroScope: state.uri.queryParameters['scope'] ?? 'home',
            );
          }(),
        ),
      ),
      GoRoute(
        path: '/booking',
        name: 'booking',
        pageBuilder: (context, state) =>
            axis(context, state, const BookingScreen(), sequence: true),
      ),
      GoRoute(
        path: '/bookings',
        name: 'bookings',
        pageBuilder: (context, state) =>
            axis(context, state, const MyBookingsScreen()),
      ),
      GoRoute(
        path: '/payment',
        name: 'payment',
        pageBuilder: (context, state) =>
            axis(context, state, const PaymentScreen(), sequence: true),
      ),
      GoRoute(
        path: '/chat',
        name: 'chat',
        pageBuilder: (context, state) =>
            axis(context, state, const ChatListScreen()),
      ),
      GoRoute(
        path: '/wallet',
        name: 'wallet',
        pageBuilder: (context, state) =>
            axis(context, state, const WalletScreen()),
      ),
      GoRoute(
        path: '/loyalty',
        name: 'loyalty',
        pageBuilder: (context, state) =>
            axis(context, state, const LoyaltyScreen()),
      ),
      GoRoute(
        path: '/offers',
        name: 'offers',
        pageBuilder: (context, state) =>
            axis(context, state, const OffersScreen()),
      ),
      GoRoute(
        path: '/favorites',
        name: 'favorites',
        pageBuilder: (context, state) =>
            axis(context, state, const FavoritesScreen()),
      ),
      GoRoute(
        path: '/addresses',
        name: 'addresses',
        pageBuilder: (context, state) =>
            axis(context, state, const AddressScreen()),
      ),
      GoRoute(
        path: '/settings',
        name: 'settings',
        pageBuilder: (context, state) =>
            axis(context, state, const SettingsScreen()),
      ),
      GoRoute(
        path: '/notifications',
        name: 'notifications',
        pageBuilder: (context, state) =>
            axis(context, state, const NotificationsScreen()),
      ),
      GoRoute(
        path: '/edit-profile',
        name: 'edit-profile',
        pageBuilder: (context, state) =>
            axis(context, state, const EditProfileScreen()),
      ),
      GoRoute(
        path: '/search',
        name: 'search',
        pageBuilder: (context, state) {
          final q = state.uri.queryParameters['q'] ?? '';
          return axis(context, state, SearchScreen(initialQuery: q));
        },
      ),
      GoRoute(
        path: '/legal/privacy',
        name: 'legal-privacy',
        pageBuilder: (context, state) =>
            axis(context, state, const LegalScreen(isPrivacy: true)),
      ),
      GoRoute(
        path: '/legal/terms',
        name: 'legal-terms',
        pageBuilder: (context, state) =>
            axis(context, state, const LegalScreen(isPrivacy: false)),
      ),
      GoRoute(
        path: '/catalog',
        name: 'catalog',
        pageBuilder: (context, state) =>
            axis(context, state, const CatalogScreen()),
      ),
      GoRoute(
        path: '/faq',
        name: 'faq',
        pageBuilder: (context, state) =>
            axis(context, state, const FaqScreen()),
      ),
      GoRoute(
        path: '/active-booking/:id',
        name: 'active-booking',
        pageBuilder: (context, state) {
          final id = state.pathParameters['id'] ?? '';
          final booking = bookingById?.call(id);
          if (booking == null) {
            return axis(
              context,
              state,
              const NotFoundScreen(message: 'هذا الحجز غير موجود.'),
              sequence: true,
            );
          }
          return axis(
            context,
            state,
            ActiveBookingScreen(booking: booking),
            sequence: true,
          );
        },
      ),
      GoRoute(
        path: '/compare',
        name: 'compare',
        pageBuilder: (context, state) {
          final w1 = state.uri.queryParameters['w1'];
          final w2 = state.uri.queryParameters['w2'];
          return axis(
            context,
            state,
            CompareScreen(worker1Id: w1, worker2Id: w2),
            sequence: true,
          );
        },
      ),
      GoRoute(
        path: '/tips',
        name: 'tips',
        pageBuilder: (context, state) =>
            axis(context, state, const TipsScreen()),
      ),
      GoRoute(
        path: '/support',
        name: 'support',
        pageBuilder: (context, state) =>
            axis(context, state, const SupportTicketScreen()),
      ),
      GoRoute(
        path: '/accessibility',
        name: 'accessibility',
        pageBuilder: (context, state) =>
            axis(context, state, const AccessibilityScreen()),
      ),
      GoRoute(
        path: '/security',
        name: 'security',
        pageBuilder: (context, state) =>
            axis(context, state, const SecuritySettingsScreen()),
      ),
      GoRoute(
        path: '/blocked',
        name: 'blocked',
        pageBuilder: (context, state) =>
            axis(context, state, const BlockedUsersScreen()),
      ),
      GoRoute(
        path: '/referral',
        name: 'referral',
        pageBuilder: (context, state) =>
            axis(context, state, const ReferralScreen()),
      ),
      GoRoute(
        path: '/settlements',
        name: 'settlements',
        pageBuilder: (context, state) =>
            axis(context, state, const SettlementsScreen()),
      ),
      GoRoute(
        path: '/kyc',
        name: 'kyc',
        pageBuilder: (context, state) =>
            axis(context, state, const KycScreen()),
      ),
      GoRoute(
        path: '/admin/audit',
        name: 'admin-audit',
        pageBuilder: (context, state) =>
            axis(context, state, const AdminAuditScreen()),
      ),
      GoRoute(
        path: '/admin',
        name: 'admin-console',
        pageBuilder: (context, state) =>
            axis(context, state, const AdminConsoleScreen()),
      ),
      GoRoute(
        path: '/help/articles',
        name: 'help-articles',
        pageBuilder: (context, state) =>
            axis(context, state, const ArticlesScreen()),
      ),
      GoRoute(
        path: '/article/:id',
        name: 'article',
        pageBuilder: (context, state) => axis(
          context,
          state,
          ArticleReaderScreen(id: state.pathParameters['id'] ?? ''),
          sequence: true,
        ),
      ),
      GoRoute(
        path: '/support/tickets',
        name: 'support-tickets',
        pageBuilder: (context, state) =>
            axis(context, state, const MyTicketsScreen()),
      ),
      GoRoute(
        path: '/settlements/:month',
        name: 'statement',
        pageBuilder: (context, state) => axis(
          context,
          state,
          StatementScreen(month: state.pathParameters['month'] ?? ''),
          sequence: true,
        ),
      ),
      GoRoute(
        path: '/disputes',
        name: 'disputes',
        pageBuilder: (context, state) =>
            axis(context, state, const MyDisputesScreen()),
      ),
    ],
  );
}

/// صفحة بمحور مشترك، تُختار علاقتها بالسابقة مرة واحدة عند المسار:
///
/// - `sequence: true` → أفقي: تتابع في نفس المهمة (حجز ← دفع، قائمة ← تفصيل).
///   الاتجاه يقلب نفسه تلقائيًا للعربية، فـ«التالي» يدخل من اليسار.
/// - الافتراضي → رأسي: مستوى جديد فوق لوحة غير مرتبطة مكانية بالسابقة
///   (الرئيسية ← المحفظة، الملف ← الإعدادات).
Page<T> axis<T>(
  BuildContext context,
  GoRouterState state,
  Widget child, {
  bool sequence = false,
}) => SharedAxisPage<T>.of(
  context: context,
  key: state.pageKey,
  child: child,
  kind: sequence ? SharedAxisKind.horizontal : SharedAxisKind.vertical,
);
