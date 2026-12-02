import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../data/models.dart';
import '../../providers/wallet_provider.dart';
import '../../providers/address_provider.dart';

class BookingJson {
  static Map<String, dynamic> toJson(BookingModel b) => {
    'id': b.id,
    'workerId': b.workerId,
    'workerName': b.workerName,
    'workerImage': b.workerImage,
    'userId': b.userId,
    'date': b.date.millisecondsSinceEpoch,
    'timeSlot': b.timeSlot,
    'service': b.service,
    'total': b.total,
    'status': b.status.index,
    'paymentStatus': b.paymentStatus.index,
    'notes': b.notes,
    'cancelReason': b.cancelReason,
    // الكود يبقى على الجهاز: العميل يقوله للعاملة عند الباب حتى بلا شبكة.
    if (b.completionCode.isNotEmpty) 'completionCode': b.completionCode,
  };

  static BookingModel fromJson(Map<String, dynamic> j) => BookingModel(
    id: j['id'],
    workerId: j['workerId'],
    workerName: j['workerName'],
    workerImage: j['workerImage'],
    userId: j['userId'],
    date: DateTime.fromMillisecondsSinceEpoch(j['date']),
    timeSlot: j['timeSlot'],
    service: j['service'],
    total: (j['total'] as num).toDouble(),
    status: BookingStatus.values[j['status'] ?? 0],
    paymentStatus: PaymentStatus.values[j['paymentStatus'] ?? 0],
    notes: j['notes']?.toString() ?? '',
    cancelReason: j['cancelReason']?.toString() ?? '',
    completionCode: j['completionCode']?.toString() ?? '',
  );
}

class WalletTxJson {
  static Map<String, dynamic> toJson(WalletTransaction t) => {
    'id': t.id,
    'title': t.title,
    'amountUsd': t.amountUsd,
    'type': t.type.index,
    'date': t.date.millisecondsSinceEpoch,
  };

  static WalletTransaction fromJson(Map<String, dynamic> j) =>
      WalletTransaction(
        id: j['id'],
        title: j['title'],
        amountUsd: (j['amountUsd'] as num).toDouble(),
        type: WalletTxType.values[j['type'] ?? 0],
        date: DateTime.fromMillisecondsSinceEpoch(j['date']),
      );
}

class AddressJson {
  static Map<String, dynamic> toJson(AddressModel a) => {
    'id': a.id,
    'label': a.label,
    'city': a.city,
    'details': a.details,
    'isDefault': a.isDefault,
    if (a.district != null) 'district': a.district,
    if (a.street != null) 'street': a.street,
    if (a.alley != null) 'alley': a.alley,
    if (a.landmark != null) 'landmark': a.landmark,
    if (a.lat != null) 'lat': a.lat,
    if (a.lon != null) 'lon': a.lon,
  };

  static AddressModel fromJson(Map<String, dynamic> j) =>
      AddressModel.fromJson(j);
}

class LoyaltyHistJson {
  static Map<String, dynamic> toJson(
    ({String title, int points, DateTime date}) h,
  ) => {
    'title': h.title,
    'points': h.points,
    'date': h.date.millisecondsSinceEpoch,
  };

  static ({String title, int points, DateTime date}) fromJson(
    Map<String, dynamic> j,
  ) => (
    title: j['title'],
    points: j['points'],
    date: DateTime.fromMillisecondsSinceEpoch(j['date']),
  );
}

/// لقطة الكتالوج كما خدمها الخادم آخر مرة، كي تعرضها شاشة الخدمات بلا شبكة.
/// الحقول المُخزَّنة هي ما تُبنيه الشاشة فعلاً؛ لا يُخزَّن ما لا يُقرأ.
class WorkerJson {
  static Map<String, dynamic> toJson(WorkerModel w) => {
    'id': w.id,
    'name': w.name,
    'category': w.category,
    'imageUrl': w.imageUrl,
    'rating': w.rating,
    'reviewCount': w.reviewCount,
    'jobsCompleted': w.jobsCompleted,
    'hourlyRate': w.hourlyRate,
    'location': w.location,
    'isAvailable': w.isAvailable,
    'skills': w.skills,
    'about': w.about,
    'verified': w.verified,
    if (w.companyId != null) 'companyId': w.companyId,
    if (w.experienceYears != null) 'experienceYears': w.experienceYears,
  };

  static WorkerModel fromJson(Map<String, dynamic> j) => WorkerModel(
    id: j['id']?.toString() ?? '',
    name: j['name']?.toString() ?? '',
    category: j['category']?.toString() ?? '',
    imageUrl: j['imageUrl']?.toString() ?? '',
    rating: (j['rating'] as num?)?.toDouble() ?? 0,
    reviewCount: (j['reviewCount'] as num?)?.toInt() ?? 0,
    jobsCompleted: (j['jobsCompleted'] as num?)?.toInt() ?? 0,
    hourlyRate: (j['hourlyRate'] as num?)?.toDouble() ?? 0,
    location: j['location']?.toString() ?? '',
    isAvailable: j['isAvailable'] == true,
    skills:
        (j['skills'] as List?)?.map((e) => e.toString()).toList() ?? const [],
    about: j['about']?.toString() ?? '',
    companyId: j['companyId']?.toString(),
    verified: j['verified'] == true,
    experienceYears: (j['experienceYears'] as num?)?.toInt(),
  );
}

/// In-memory caches hydrated once at startup; providers read them
/// synchronously in their constructors and write through on every change.
class LocalStore {
  LocalStore._();

  static List<BookingModel>? bookingsCache;
  static Set<String>? favoritesCache;
  static double? walletBalanceCache;
  static List<WalletTransaction>? walletTxCache;
  static int? loyaltyPointsCache;
  static List<({String title, int points, DateTime date})>? loyaltyHistCache;
  static List<AddressModel>? addressesCache;
  static String? currencyCodeCache;
  static Map<String, dynamic>? platformFlagsCache;
  static List<Map<String, dynamic>>? outboxCache;
  static List<WorkerModel>? catalogCache;
  static DateTime? catalogCachedAt;
  static List<IraqiHoliday>? holidaysCache;

  static Future<void> hydrate() async {
    try {
      final sp = await SharedPreferences.getInstance();
      bookingsCache = _decodeList(
        sp,
        'sm.bookings',
      )?.map(BookingJson.fromJson).toList();
      favoritesCache = (sp.getStringList('sm.favorites'))?.toSet();
      walletBalanceCache = sp.getDouble('sm.wallet.balance');
      walletTxCache = _decodeList(
        sp,
        'sm.wallet.tx',
      )?.map(WalletTxJson.fromJson).toList();
      loyaltyPointsCache = sp.getInt('sm.loyalty.points');
      loyaltyHistCache = _decodeList(
        sp,
        'sm.loyalty.hist',
      )?.map(LoyaltyHistJson.fromJson).toList();
      addressesCache = _decodeList(
        sp,
        'sm.addresses',
      )?.map(AddressJson.fromJson).toList();
      currencyCodeCache = sp.getString('sm.currency');
      platformFlagsCache = _decodeMap(sp, 'sm.platform.flags');
      outboxCache = _decodeList(sp, 'sm.outbox');
      catalogCache = _decodeList(
        sp,
        'sm.catalog.workers',
      )?.map(WorkerJson.fromJson).toList();
      final catalogAt = sp.getInt('sm.catalog.at');
      catalogCachedAt = catalogAt == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(catalogAt);
      holidaysCache = _decodeList(
        sp,
        'sm.holidays',
      )?.map(IraqiHoliday.fromJson).toList();
    } catch (_) {}
  }

  static List<Map<String, dynamic>>? _decodeList(
    SharedPreferences sp,
    String key,
  ) {
    final raw = sp.getString(key);
    if (raw == null || raw.isEmpty) return null;
    final decoded = jsonDecode(raw) as List<dynamic>;
    return decoded.cast<Map<String, dynamic>>();
  }

  static Map<String, dynamic>? _decodeMap(SharedPreferences sp, String key) {
    final raw = sp.getString(key);
    if (raw == null || raw.isEmpty) return null;
    return jsonDecode(raw) as Map<String, dynamic>;
  }

  static Future<void> persistBookings(List<BookingModel> list) async {
    try {
      final sp = await SharedPreferences.getInstance();
      await sp.setString(
        'sm.bookings',
        jsonEncode(list.take(50).map(BookingJson.toJson).toList()),
      );
    } catch (_) {}
  }

  static Future<void> persistFavorites(Set<String> set) async {
    try {
      final sp = await SharedPreferences.getInstance();
      await sp.setStringList('sm.favorites', set.toList());
    } catch (_) {}
  }

  static Future<void> persistWallet(
    double balance,
    List<WalletTransaction> txs,
  ) async {
    try {
      final sp = await SharedPreferences.getInstance();
      await sp.setDouble('sm.wallet.balance', balance);
      await sp.setString(
        'sm.wallet.tx',
        jsonEncode(txs.take(100).map(WalletTxJson.toJson).toList()),
      );
    } catch (_) {}
  }

  static Future<void> persistLoyalty(
    int points,
    List<({String title, int points, DateTime date})> hist,
  ) async {
    try {
      final sp = await SharedPreferences.getInstance();
      await sp.setInt('sm.loyalty.points', points);
      await sp.setString(
        'sm.loyalty.hist',
        jsonEncode(hist.take(60).map(LoyaltyHistJson.toJson).toList()),
      );
    } catch (_) {}
  }

  static Future<void> persistAddresses(List<AddressModel> list) async {
    try {
      final sp = await SharedPreferences.getInstance();
      await sp.setString(
        'sm.addresses',
        jsonEncode(list.map(AddressJson.toJson).toList()),
      );
    } catch (_) {}
  }

  static Future<void> persistCurrency(String code) async {
    try {
      final sp = await SharedPreferences.getInstance();
      await sp.setString('sm.currency', code);
    } catch (_) {}
  }

  /// آخر أعلام منصة معروفة — تُطبَّق فور الإقلاع قبل وصول الرد الجديد.
  static Future<void> persistPlatformFlags(Map<String, dynamic> flags) async {
    try {
      final sp = await SharedPreferences.getInstance();
      await sp.setString('sm.platform.flags', jsonEncode(flags));
      platformFlagsCache = flags;
    } catch (_) {}
  }

  /// سجل الكتابات المعلّقة (حجز/تقييم/عنوان) التي لم يقبلها الخادم بعد.
  static Future<void> persistOutbox(List<Map<String, dynamic>> items) async {
    try {
      final sp = await SharedPreferences.getInstance();
      await sp.setString('sm.outbox', jsonEncode(items));
      outboxCache = items;
    } catch (_) {}
  }

  /// لقطة الكتالوج مع وقتها: الشاشة تفرّق بين «محفوظ قبل ساعة» و«محفوظ قبل
  /// شهر» بدل أن تبيع نفس القائمة على أنها حديثة.
  static Future<void> persistCatalog(List<WorkerModel> list) async {
    try {
      final sp = await SharedPreferences.getInstance();
      await sp.setString(
        'sm.catalog.workers',
        jsonEncode(list.take(120).map(WorkerJson.toJson).toList()),
      );
      await sp.setInt('sm.catalog.at', DateTime.now().millisecondsSinceEpoch);
      catalogCache = list;
      catalogCachedAt = DateTime.now();
    } catch (_) {}
  }

  /// قائمة العطل كما وصلت آخر مرة: منتقي الموعد يعمل بها بلا شبكة، وفارغة
  /// إن لم تُعلن الإدارة شيئًا — لا تُخترع العطلة محليًا.
  static Future<void> persistHolidays(List<IraqiHoliday> list) async {
    try {
      final sp = await SharedPreferences.getInstance();
      await sp.setString(
        'sm.holidays',
        jsonEncode(list.map((h) => h.toJson()).toList()),
      );
      holidaysCache = list;
    } catch (_) {}
  }

  static Future<void> saveBookingDraft(Map<String, dynamic> draft) async {
    try {
      final sp = await SharedPreferences.getInstance();
      await sp.setString('sm.booking.draft', jsonEncode(draft));
    } catch (_) {}
  }

  static Map<String, dynamic>? loadBookingDraftSyncCache;

  static Future<Map<String, dynamic>?> loadBookingDraft() async {
    try {
      final sp = await SharedPreferences.getInstance();
      final raw = sp.getString('sm.booking.draft');
      if (raw == null || raw.isEmpty) return null;
      return jsonDecode(raw) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  static Future<void> clearBookingDraft() async {
    try {
      final sp = await SharedPreferences.getInstance();
      await sp.remove('sm.booking.draft');
    } catch (_) {}
  }

  static Future<void> saveProfileFields({
    String? name,
    String? phone,
    String? location,
    String? imageUrl,
  }) async {
    try {
      final sp = await SharedPreferences.getInstance();
      if (name != null) await sp.setString('sm.profile.name', name);
      if (phone != null) await sp.setString('sm.profile.phone', phone);
      if (location != null) await sp.setString('sm.profile.location', location);
      if (imageUrl != null) await sp.setString('sm.profile.image', imageUrl);
    } catch (_) {}
  }

  static Future<Map<String, dynamic>> loadProfileFields() async {
    try {
      final sp = await SharedPreferences.getInstance();
      return {
        if (sp.getString('sm.profile.name') != null)
          'name': sp.getString('sm.profile.name'),
        if (sp.getString('sm.profile.phone') != null)
          'phone': sp.getString('sm.profile.phone'),
        if (sp.getString('sm.profile.location') != null)
          'location': sp.getString('sm.profile.location'),
        if (sp.getString('sm.profile.image') != null)
          'imageUrl': sp.getString('sm.profile.image'),
      };
    } catch (_) {
      return {};
    }
  }

  /// مسح كل البيانات المحلية المخزّنة — يُستدعى عند الخروج أو حذف الحساب
  /// حتى لا يرى المستخدم التالي بيانات المستخدم السابق.
  static Future<void> clearAll() async {
    try {
      final sp = await SharedPreferences.getInstance();
      final keys = sp.getKeys().where((k) => k.startsWith('sm.')).toList();
      for (final k in keys) {
        await sp.remove(k);
      }
      // تصفير الـ caches في الذاكرة.
      bookingsCache = null;
      favoritesCache = null;
      walletBalanceCache = null;
      walletTxCache = null;
      loyaltyPointsCache = null;
      loyaltyHistCache = null;
      addressesCache = null;
      currencyCodeCache = null;
      outboxCache = null;
      catalogCache = null;
      catalogCachedAt = null;
      holidaysCache = null;
    } catch (_) {
      // تجاهل أخطاء التخزين — لا نريد أن نُفشل الخروج بسببها.
    }
  }

  /// مسح بيانات الحساب وحدها عند دخول حساب جديد فوق جلسة سابقة.
  ///
  /// الخروج يمسح كل شيء، لكن الدخول بلا مسح لا يكفي: متحكّم «حجوزاتي» يُبنى
  /// من `bookingsCache` لحظة إنشائه، فإبطال المزوّد وحده يعيد نفس الكاش إلى
  /// الشاشة — حجوزات الحساب السابق وعناوينه واسمه تظهر لصاحب الحساب الجديد.
  /// التفضيلات التي تخصّ الجهاز لا الحساب (العملة، أعلام المنصة، كتالوج
  /// الخدمات، العطل الرسمية) تبقى كما هي.
  static Future<void> clearUserData() async {
    try {
      final sp = await SharedPreferences.getInstance();
      for (final key in const [
        'sm.bookings',
        'sm.favorites',
        'sm.wallet.balance',
        'sm.wallet.tx',
        'sm.loyalty.points',
        'sm.loyalty.hist',
        'sm.addresses',
        'sm.outbox',
        'sm.booking.draft',
        'sm.profile.name',
        'sm.profile.phone',
        'sm.profile.location',
        'sm.profile.image',
      ]) {
        await sp.remove(key);
      }
      bookingsCache = null;
      favoritesCache = null;
      walletBalanceCache = null;
      walletTxCache = null;
      loyaltyPointsCache = null;
      loyaltyHistCache = null;
      addressesCache = null;
      outboxCache = null;
    } catch (_) {}
  }
}

final hydratedProvider = Provider<bool>((ref) => true);
