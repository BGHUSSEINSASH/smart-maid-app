import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/api/api_client.dart';
import 'currency_provider.dart';

class CouponModel {
  final String code;
  final String title;
  final String description;
  final double discountPercent;
  final double minTotalUsd;

  const CouponModel({
    required this.code,
    required this.title,
    required this.description,
    required this.discountPercent,
    this.minTotalUsd = 0,
  });

  double discountFor(double total) =>
      total >= minTotalUsd ? total * discountPercent / 100 : 0;
}

class AppliedCoupon {
  final CouponModel coupon;
  final double savedUsd;

  const AppliedCoupon({required this.coupon, required this.savedUsd});
}

class CouponNotifier extends StateNotifier<CouponModel?> {
  CouponNotifier(this._formatUsd) : super(null);

  /// أرقام الخادم بالدولار؛ العرض بعملة المستخدم يتم من هنا وحده.
  final String Function(double usd) _formatUsd;

  void clear() => state = null;

  /// التحقق من الكوبون على الخادم — يشمل كوبونات النقاط (LOYAL…) وشروطها
  /// (حد أدنى، حجز أول، ملكية الكوبون). لا قبول محلي للكود.
  Future<({bool ok, String message})> apply(
    String rawCode,
    double total,
  ) async {
    final code = rawCode.trim().toUpperCase();
    if (code.isEmpty) {
      return (ok: false, message: 'أدخل كود الخصم');
    }
    try {
      final res = await ApiClient.post('/offers/apply', {
        'code': code,
        'total': total,
      });
      final percent = (res['discountPercent'] as num?)?.toDouble() ?? 0;
      final title = res['title']?.toString() ?? 'خصم';
      state = CouponModel(
        code: code,
        title: title,
        description: title,
        discountPercent: percent,
        minTotalUsd: 0,
      );
      final discount = (res['discount'] as num?)?.toDouble() ?? 0;
      return (
        ok: true,
        message:
            'خصم ${percent.toStringAsFixed(0)}% — وفّرت ${_formatUsd(discount)}',
      );
    } on ApiException catch (e) {
      if (e.statusCode == 404) {
        return (ok: false, message: 'كود الخصم غير صحيح أو منتهي');
      }
      final minTotal = (e.data?['minTotal'] as num?)?.toDouble();
      if (minTotal != null) {
        return (
          ok: false,
          message: 'هذا العرض يبدأ من ${_formatUsd(minTotal)}',
        );
      }
      return (ok: false, message: e.message);
    }
  }
}

final couponProvider = StateNotifierProvider<CouponNotifier, CouponModel?>(
  (ref) => CouponNotifier((usd) => ref.read(currencyProvider).format(usd)),
);

double discountedTotal(double subtotal, CouponModel? coupon) => coupon == null
    ? subtotal
    : (subtotal - coupon.discountFor(subtotal)).clamp(0, double.infinity);

double couponDiscountFor(double subtotal, {CouponModel? coupon}) =>
    coupon?.discountFor(subtotal) ?? 0;

final usedCouponFlagProvider = StateProvider<bool>((ref) => false);

/// كوبون منشور على الخادم — تُقرأ الأكواد من `GET /offers` وحدها، فلا تبقى
/// نسخة ثابتة في التطبيق قد تتناقض مع ما يغيّره المشغّل.
class PublishedCoupon {
  final String code;
  final String title;
  final double discountPercent;
  final double minTotalUsd;
  final bool firstBookingOnly;

  const PublishedCoupon({
    required this.code,
    required this.title,
    required this.discountPercent,
    required this.minTotalUsd,
    required this.firstBookingOnly,
  });

  static PublishedCoupon? tryParse(Map<String, dynamic> json) {
    final code = json['code']?.toString().toUpperCase();
    if (code == null || code.isEmpty) return null;
    return PublishedCoupon(
      code: code,
      title: json['title']?.toString() ?? code,
      discountPercent: (json['discountPercent'] as num?)?.toDouble() ?? 0,
      minTotalUsd: (json['minTotal'] as num?)?.toDouble() ?? 0,
      firstBookingOnly: json['firstBookingOnly'] == true,
    );
  }
}

class PublishedCouponsState {
  final List<PublishedCoupon> records;
  final bool loading;
  final String? error;

  const PublishedCouponsState({
    this.records = const [],
    this.loading = false,
    this.error,
  });
}

class PublishedCouponsNotifier extends StateNotifier<PublishedCouponsState> {
  PublishedCouponsNotifier() : super(const PublishedCouponsState()) {
    _load();
  }

  Future<void> _load() async {
    state = PublishedCouponsState(records: state.records, loading: true);
    try {
      final res = await ApiClient.get('/offers');
      final list = (res['coupons'] as List?) ?? const [];
      state = PublishedCouponsState(
        records: list
            .whereType<Map<String, dynamic>>()
            .map(PublishedCoupon.tryParse)
            .whereType<PublishedCoupon>()
            .toList(),
      );
    } on ApiException catch (e) {
      state = PublishedCouponsState(error: e.message);
    }
  }

  Future<void> refresh() => _load();
}

final publishedCouponsProvider =
    StateNotifierProvider<PublishedCouponsNotifier, PublishedCouponsState>(
      (ref) => PublishedCouponsNotifier(),
    );
