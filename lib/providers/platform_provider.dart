import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/api/api_client.dart';
import '../core/storage/local_store.dart';

/// أعلام المنصة القادمة من `/platform/flags`.
///
/// القيم الافتراضية هنا هي نفسها المنزرعة في الخادم، وتُستخدم فقط عندما
/// لا يوجد كاش ولا شبكة: الافتراض المتحفظ يُخفي القسم بدل عرضه بلا بيانات.
class PlatformFlags {
  final bool offersEnabled;
  final bool loyaltyEnabled;
  final bool referralEnabled;
  final bool walletEnabled;
  final bool chatEnabled;
  final bool aiChatEnabled;
  final bool voiceSearchEnabled;
  final bool annualBookingEnabled;
  final bool cardPaymentEnabled;
  final bool cashPaymentEnabled;
  final bool maintenanceMode;
  final String maintenanceMessage;
  final String maintenanceEndTime;
  final double minimumBookingAmount;
  final double maximumBookingAmount;

  const PlatformFlags({
    this.offersEnabled = true,
    this.loyaltyEnabled = true,
    this.referralEnabled = true,
    this.walletEnabled = false,
    this.chatEnabled = true,
    this.aiChatEnabled = false,
    this.voiceSearchEnabled = false,
    this.annualBookingEnabled = false,
    this.cardPaymentEnabled = false,
    this.cashPaymentEnabled = true,
    this.maintenanceMode = false,
    this.maintenanceMessage = '',
    this.maintenanceEndTime = '',
    this.minimumBookingAmount = 10,
    this.maximumBookingAmount = 2000,
  });

  static const PlatformFlags offlineDefaults = PlatformFlags();

  bool get anyPaymentMethod => cashPaymentEnabled || cardPaymentEnabled;

  factory PlatformFlags.fromJson(Map<String, dynamic> json) {
    const d = PlatformFlags.offlineDefaults;
    bool flag(String key, bool fallback) =>
        json[key] is bool ? json[key] as bool : fallback;
    double amount(String key, double fallback) =>
        json[key] is num ? (json[key] as num).toDouble() : fallback;
    String text(String key) => json[key] is String ? json[key] as String : '';
    return PlatformFlags(
      offersEnabled: flag('offersEnabled', d.offersEnabled),
      loyaltyEnabled: flag('loyaltyEnabled', d.loyaltyEnabled),
      referralEnabled: flag('referralEnabled', d.referralEnabled),
      walletEnabled: flag('walletEnabled', d.walletEnabled),
      chatEnabled: flag('chatEnabled', d.chatEnabled),
      aiChatEnabled: flag('aiChatEnabled', d.aiChatEnabled),
      voiceSearchEnabled: flag('voiceSearchEnabled', d.voiceSearchEnabled),
      annualBookingEnabled: flag(
        'annualBookingEnabled',
        d.annualBookingEnabled,
      ),
      cardPaymentEnabled: flag('cardPaymentEnabled', d.cardPaymentEnabled),
      cashPaymentEnabled: flag('cashPaymentEnabled', d.cashPaymentEnabled),
      maintenanceMode: flag('maintenanceMode', d.maintenanceMode),
      maintenanceMessage: text('maintenanceMessage'),
      maintenanceEndTime: text('maintenanceEndTime'),
      minimumBookingAmount: amount(
        'minimumBookingAmount',
        d.minimumBookingAmount,
      ),
      maximumBookingAmount: amount(
        'maximumBookingAmount',
        d.maximumBookingAmount,
      ),
    );
  }
}

class PlatformState {
  final PlatformFlags flags;
  final bool isLoaded;

  /// true حين تأتي الأعلام من الخادم الآن، لا من الكاش المحلي.
  final bool isLive;
  final String? error;

  const PlatformState({
    this.flags = PlatformFlags.offlineDefaults,
    this.isLoaded = false,
    this.isLive = false,
    this.error,
  });

  PlatformState copyWith({
    PlatformFlags? flags,
    bool? isLoaded,
    bool? isLive,
    String? error,
  }) => PlatformState(
    flags: flags ?? this.flags,
    isLoaded: isLoaded ?? this.isLoaded,
    isLive: isLive ?? this.isLive,
    error: error,
  );
}

/// يقرأ `/platform/flags` ويخزّنها: الأعلام تُطبَّق فوراً على الواجهة،
/// وعند انقطاع الشبكة تُستعمل آخر نسخة معروفة بدل إسقاط الأقسام.
class PlatformNotifier extends StateNotifier<PlatformState> {
  PlatformNotifier() : super(_fromCache());

  static PlatformState _fromCache() {
    final cached = LocalStore.platformFlagsCache;
    return PlatformState(
      flags: cached == null
          ? PlatformFlags.offlineDefaults
          : PlatformFlags.fromJson(cached),
      isLoaded: cached != null,
      isLive: false,
    );
  }

  Future<String?> load() async {
    try {
      final res = await ApiClient.get('/platform/flags');
      final raw = res['flags'];
      if (raw is! Map) return null;
      final json = raw.cast<String, dynamic>();
      await LocalStore.persistPlatformFlags(json);
      state = state.copyWith(
        flags: PlatformFlags.fromJson(json),
        isLoaded: true,
        isLive: true,
      );
      return null;
    } on ApiException catch (e) {
      state = state.copyWith(error: e.message);
      return e.message;
    }
  }
}

final platformProvider = StateNotifierProvider<PlatformNotifier, PlatformState>(
  (ref) => PlatformNotifier(),
);

final platformFlagsProvider = Provider<PlatformFlags>(
  (ref) => ref.watch(platformProvider).flags,
);

/// نص بانر الصيانة، أو null حين لا صيانة معلنة.
final maintenanceBannerProvider = Provider<String?>((ref) {
  final flags = ref.watch(platformFlagsProvider);
  if (!flags.maintenanceMode) return null;
  final message = flags.maintenanceMessage.trim();
  final end = flags.maintenanceEndTime.trim();
  final base = message.isEmpty ? 'التطبيق في وضع الصيانة.' : message;
  return end.isEmpty ? base : '$base — $end';
});
