import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/api/api_client.dart';
import '../core/session/session_store.dart';
import '../core/storage/local_store.dart';
import '../data/models.dart';
import '../features/auth/data/auth_service.dart';
import 'achievements_provider.dart';
import 'address_provider.dart';
import 'block_provider.dart';
import 'booking_provider.dart';
import 'chat_provider.dart';
import 'favorites_provider.dart';
import 'loyalty_provider.dart';
import 'notifications_provider.dart';
import 'offers_provider.dart';
import 'recommendations_provider.dart';
import 'reminders_provider.dart';
import 'review_provider.dart';
import 'support_provider.dart';
import 'trust_provider.dart';
import 'wallet_provider.dart';

class AuthState {
  final AppUser? user;
  final bool isLoading;
  final String? error;
  final String? otpRequiredEmail;
  /// رسالة تُعرض بجانب الإنجاز (مثل كود إحالة مرفوض) — غير ممنوعة عن الدخول.
  final String? notice;
  const AuthState({
    this.user,
    this.isLoading = false,
    this.error,
    this.otpRequiredEmail,
    this.notice,
  });
  bool get isLoggedIn => user != null;
  AuthState copyWith({
    AppUser? user,
    bool? isLoading,
    String? error,
    String? otpRequiredEmail,
    String? notice,
  }) => AuthState(
      user: user ?? this.user,
      isLoading: isLoading ?? this.isLoading,
      error: error,
      otpRequiredEmail: otpRequiredEmail ?? this.otpRequiredEmail,
      notice: notice,
    );
}

final authServiceProvider = Provider<AuthService>((ref) => ApiAuthService());

class AuthNotifier extends StateNotifier<AuthState> {
  final AuthService _service;
  final Ref _ref;
  AuthNotifier(this._service, this._ref) : super(const AuthState());

  Future<void> restoreSession() async {
    final token = await SessionStore.loadToken();
    final user = await SessionStore.loadUser();
    if (token != null && user != null) {
      ApiClient.setToken(token);
      // نتأكد أن الجلسة ما زالت صالحة على الخادم قبل عرض البيانات.
      try {
        final fresh = await (ApiAuthService()).refreshProfile();
        await SessionStore.saveUser(fresh);
        state = AuthState(user: fresh);
        return;
      } on ApiException catch (e) {
        if (e.isUnauthorized) {
          await SessionStore.clear();
          ApiClient.setToken(null);
          return;
        }
        if (e.isSuspended) {
          // الحساب موقوف: الجلسة صالحة لكن إبقاءها يعني الرفض في كل
          // تشغيل، والسبب يجب أن يصل المستخدم لا أن يبقى في الخادم.
          await SessionStore.clear();
          ApiClient.setToken(null);
          state = AuthState(error: e.message);
          return;
        }
        // فشل شبكة: نُبقي الجلسة المحفوظة ونعرض بيانات المستخدم المخزّنة.
      }
      state = AuthState(user: user);
    }
  }

  /// تصفير كل الحالات المرتبطة بالمستخدم عند الخروج أو الدخول (X7):
  /// بلا هذا تبقى مفضلات وعناوين ونقاط ومحفظة المستخدم السابق في الذاكرة
  /// حتى إعادة تشغيل التطبيق.
  void _resetUserState() {
    final providers = <ProviderOrFamily>[
      favoritesProvider,
      addressProvider,
      selectedAddressIdProvider,
      selectedAddressProvider,
      loyaltyProvider,
      referralProvider,
      walletProvider,
      chatProvider,
      blockProvider,
      notificationsProvider,
      myBookingsProvider,
      achievementsProvider,
      reviewsProvider,
      settlementsProvider,
      ticketsProvider,
      recommendationsProvider,
      remindersProvider,
      couponProvider,
      usedCouponFlagProvider,
    ];
    for (final p in providers) {
      _ref.invalidate(p);
    }
  }

  Future<bool> login(String email, String password) async {
    state = state.copyWith(isLoading: true, error: null);
    final res = await _service.signInWithEmail(email, password);
    return _apply(res);
  }

  Future<bool> register({
    required String name,
    required String email,
    required String password,
    required AppRole role,
    String phone = '',
    String referralCode = '',
  }) async {
    state = state.copyWith(isLoading: true, error: null);
    final res = await _service.signUp(
      name: name,
      email: email,
      password: password,
      role: role,
      phone: phone,
      referralCode: referralCode,
    );
    return _apply(res);
  }

  Future<bool> _apply(AuthResult res) async {
    if (res.ok) {
      ApiClient.setToken(res.token);
      await SessionStore.saveUser(res.user!, token: res.token);
      // جلسة جديدة: بيانات الحساب السابق تُحذف من الجهاز قبل أن تُبطل
      // المزوّدات، وإلا أعاد كل متحكّم بناء نفسه من كاش صاحبه القديم.
      await LocalStore.clearUserData();
      // جلسة جديدة: كل حالات المستخدم السابق تُصفَّر قبل العرض (X7).
      _resetUserState();
      state = AuthState(user: res.user, notice: res.notice);
      return true;
    }
    if (res.otpRequiredEmail != null) {
      state = state.copyWith(
        isLoading: false,
        otpRequiredEmail: res.otpRequiredEmail,
      );
      return false;
    }
    state = state.copyWith(
      isLoading: false,
      error: res.error ?? 'تعذر تسجيل الدخول',
    );
    return false;
  }

  Future<bool> loginWithOtp(String email, String code) async {
    state = state.copyWith(isLoading: true, otpRequiredEmail: null);
    final res = await _service.verifyOtp(email, code);
    return _apply(res);
  }

  Future<void> updateProfile(AppUser user) async {
    if (state.user == null) return;
    await SessionStore.saveUser(user);
    state = state.copyWith(user: user);
  }

  /// حذف الحساب نهائياً من الخادم ثم مسح كل شيء من الجهاز.
  Future<({bool ok, String? error})> deleteAccount() async {
    try {
      await _service.deleteAccount();
    } on ApiException catch (e) {
      if (!e.isUnauthorized) {
        return (ok: false, error: e.message);
      }
    }
    await LocalStore.clearAll();
    await SessionStore.clear();
    ApiClient.setToken(null);
    state = const AuthState();
    return (ok: true, error: null);
  }

  Future<void> logout() async {
    ApiClient.setToken(null);
    await SessionStore.clear();
    // لا يرى المستخدم التالي بيانات المستخدم السابق.
    await LocalStore.clearAll();
    state = const AuthState();
    // المفضلات والعناوين والنقاط والمحفظة تبقى في الذاكرة بعد الخروج
    // ما لم تُبطل — تُصفَّر هنا أيضاً لا عند إعادة التشغيل فقط (X7).
    _resetUserState();
  }
}

final authProvider = StateNotifierProvider<AuthNotifier, AuthState>(
  (ref) => AuthNotifier(ref.read(authServiceProvider), ref),
);
