import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/api/api_client.dart';
import '../core/storage/local_store.dart';

enum LoyaltyTier { bronze, silver, gold }

extension LoyaltyTierX on LoyaltyTier {
  String get label => switch (this) {
    LoyaltyTier.bronze => 'برونزي',
    LoyaltyTier.silver => 'فضي',
    LoyaltyTier.gold => 'ذهبي',
  };

  double get earnRate => switch (this) {
    LoyaltyTier.bronze => 1.0,
    LoyaltyTier.silver => 1.25,
    LoyaltyTier.gold => 1.5,
  };
}

typedef LoyaltyHistoryItem = ({String title, int points, DateTime date});

class LoyaltyState {
  final int points;
  final List<LoyaltyHistoryItem> history;
  final bool loading;
  final String? error;

  const LoyaltyState({
    this.points = 0,
    this.history = const [],
    this.loading = false,
    this.error,
  });

  /// عتبات المستويات مطابقة لـ `GET /loyalty` في الخادم.
  LoyaltyTier get tier {
    if (points >= 1500) return LoyaltyTier.gold;
    if (points >= 500) return LoyaltyTier.silver;
    return LoyaltyTier.bronze;
  }

  LoyaltyTier get nextTier => tier == LoyaltyTier.gold
      ? LoyaltyTier.gold
      : tier == LoyaltyTier.silver
      ? LoyaltyTier.gold
      : LoyaltyTier.silver;

  int get nextTierAt => nextTier == LoyaltyTier.silver ? 500 : 1500;

  double get progressToNext =>
      nextTier == tier ? 1 : (points / nextTierAt).clamp(0.0, 1.0);

  /// كل 20 نقطة = وحدة خصم واحدة — نفس `POINTS_PER_UNIT` على الخادم.
  static const int pointsPerUsdRedeem = 20;

  int pointsForDiscount(double discountUsd) =>
      (discountUsd * pointsPerUsdRedeem).round();

  bool canRedeem(double discountUsd) =>
      discountUsd > 0 && points >= pointsForDiscount(discountUsd);

  LoyaltyState copyWith({
    int? points,
    List<LoyaltyHistoryItem>? history,
    bool? loading,
    String? error,
    bool clearError = false,
  }) => LoyaltyState(
    points: points ?? this.points,
    history: history ?? this.history,
    loading: loading ?? this.loading,
    error: clearError ? null : (error ?? this.error),
  );
}

/// النقاط تُحسب على الخادم وتُقرأ من `GET /loyalty`؛ الكاش المحلي يُعرض فقط
/// أثناء التحميل. لا يوجد في التطبيق أي كود يضيف نقاطاً محلياً.
class LoyaltyNotifier extends StateNotifier<LoyaltyState> {
  LoyaltyNotifier()
    : super(
        LoyaltyState(
          points: LocalStore.loyaltyPointsCache ?? 0,
          history: LocalStore.loyaltyHistCache ?? const [],
        ),
      );

  Future<void> syncFromServer() async {
    state = state.copyWith(loading: true, clearError: true);
    try {
      final res = await ApiClient.get('/loyalty');
      final list = (res['history'] as List?) ?? const [];
      state = state.copyWith(
        loading: false,
        clearError: true,
        points: (res['points'] as num?)?.toInt() ?? state.points,
        history: list
            .whereType<Map<String, dynamic>>()
            .map(_historyFromJson)
            .toList(),
      );
      LocalStore.persistLoyalty(state.points, state.history);
    } on ApiException catch (e) {
      state = state.copyWith(loading: false, error: e.message);
    }
  }

  static LoyaltyHistoryItem _historyFromJson(Map<String, dynamic> json) => (
    title: json['title']?.toString() ?? '',
    points: (json['points'] as num?)?.toInt() ?? 0,
    date: DateTime.tryParse(json['at']?.toString() ?? '') ?? DateTime.now(),
  );
}

final loyaltyProvider = StateNotifierProvider<LoyaltyNotifier, LoyaltyState>(
  (ref) => LoyaltyNotifier(),
);

class ReferralState {
  final String code;
  final int invitedCount;

  /// نقاط، لا دولارات: مكافأة الإحالة على الخادم تُمنح كنقاط ولاء.
  final int pointsEarned;
  final bool isLoading;
  final String? error;

  const ReferralState({
    this.code = '',
    this.invitedCount = 0,
    this.pointsEarned = 0,
    this.isLoading = false,
    this.error,
  });

  ReferralState copyWith({
    String? code,
    int? invitedCount,
    int? pointsEarned,
    bool? isLoading,
    String? error,
    bool clearError = false,
  }) => ReferralState(
    code: code ?? this.code,
    invitedCount: invitedCount ?? this.invitedCount,
    pointsEarned: pointsEarned ?? this.pointsEarned,
    isLoading: isLoading ?? this.isLoading,
    error: clearError ? null : (error ?? this.error),
  );
}

/// إحصاءات الإحالة تُقرأ من الخادم: الكود مشتق من معرّف المستخدم، وعدد
/// المدعوّين ونقاطهم محسوبة من سجل النقاط نفسه — لا أعداد تقديرية.
class ReferralNotifier extends StateNotifier<ReferralState> {
  ReferralNotifier() : super(const ReferralState());

  Future<String?> load() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final res = await ApiClient.get('/referrals/me');
      state = ReferralState(
        code: res['code']?.toString() ?? '',
        invitedCount: (res['invitedCount'] as num?)?.toInt() ?? 0,
        pointsEarned: (res['pointsEarned'] as num?)?.toInt() ?? 0,
      );
      return null;
    } on ApiException catch (e) {
      state = state.copyWith(isLoading: false, error: e.message);
      return e.message;
    }
  }
}

final referralProvider = StateNotifierProvider<ReferralNotifier, ReferralState>(
  (ref) => ReferralNotifier(),
);
