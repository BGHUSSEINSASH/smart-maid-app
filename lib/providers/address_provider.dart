import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/api/api_client.dart';
import '../core/api/outbox.dart';
import '../core/storage/local_store.dart';

class AddressModel {
  final String id;
  final String label;
  final String city;
  final String details;

  /// العنوان العراقي المُهيكَل: القضاء ثم الحيّ فالشارع فالزقاق، مع علامة دالة.
  final String? district;
  final String? street;
  final String? alley;
  final String? landmark;
  final bool isDefault;
  final double? lat;
  final double? lon;

  const AddressModel({
    required this.id,
    required this.label,
    required this.city,
    required this.details,
    this.district,
    this.street,
    this.alley,
    this.landmark,
    this.isDefault = false,
    this.lat,
    this.lon,
  });

  AddressModel copyWith({
    String? id,
    String? label,
    String? city,
    String? details,
    String? district,
    String? street,
    String? alley,
    String? landmark,
    bool? isDefault,
    double? lat,
    double? lon,
  }) => AddressModel(
    id: id ?? this.id,
    label: label ?? this.label,
    city: city ?? this.city,
    details: details ?? this.details,
    district: district ?? this.district,
    street: street ?? this.street,
    alley: alley ?? this.alley,
    landmark: landmark ?? this.landmark,
    isDefault: isDefault ?? this.isDefault,
    lat: lat ?? this.lat,
    lon: lon ?? this.lon,
  );

  factory AddressModel.fromJson(Map<String, dynamic> j) => AddressModel(
    id: j['id'].toString(),
    label: j['label']?.toString() ?? '',
    city: j['city']?.toString() ?? '',
    details: j['details']?.toString() ?? '',
    district: _text(j['district']),
    street: _text(j['street']),
    alley: _text(j['alley']),
    landmark: _text(j['landmark']),
    isDefault: j['isDefault'] == true,
    lat: j['lat'] is num ? (j['lat'] as num).toDouble() : null,
    lon: j['lon'] is num ? (j['lon'] as num).toDouble() : null,
  );

  static String? _text(Object? v) {
    final s = v?.toString().trim();
    return (s == null || s.isEmpty) ? null : s;
  }

  /// جسم الطلب للخادم: الحقول الفارغة تُرسل نصاً فارغاً حتى يُمحى التعديل.
  /// حقل `details` إلزامي على الخادم، فيُبنى من العنوان المُهيكَل عند absence
  /// الوصف الحر — يبقى النسخة القديمة من التطبيق قادرة على عرض العنوان.
  Map<String, dynamic> toPayload() => {
    if (id.isNotEmpty && !id.startsWith('local-')) 'id': id,
    'label': label,
    'city': city,
    'details': details.trim().isEmpty ? displayLine : details.trim(),
    'isDefault': isDefault,
    'district': district ?? '',
    'street': street ?? '',
    'alley': alley ?? '',
    'landmark': landmark ?? '',
    if (lat != null) 'lat': lat,
    if (lon != null) 'lon': lon,
  };

  /// سطر عرض واحد مرتّب من العام إلى الخاص. «التفاصيل» هي الوصف الحر الذي
  /// يدخله المستخدم أو الذي يلتقطه من الخرائط، فلا تُكرَّر أجزاء العنوان فيها.
  String get displayLine {
    final parts = <String?>[
      city,
      district,
      street,
      alley,
      landmark,
    ].map((p) => p?.trim() ?? '').where((p) => p.isNotEmpty).toList();
    final structured = parts.join('، ');
    final extra = details.trim();
    if (extra.isEmpty || extra == structured) {
      return structured.isEmpty ? city : structured;
    }
    return structured.isEmpty ? extra : '$structured، $extra';
  }
}

class AddressState {
  final List<AddressModel> list;
  final bool isLoading;
  final String? error;

  const AddressState({
    this.list = const [],
    this.isLoading = false,
    this.error,
  });

  AddressState copyWith({
    List<AddressModel>? list,
    bool? isLoading,
    String? error,
    bool clearError = false,
  }) => AddressState(
    list: list ?? this.list,
    isLoading: isLoading ?? this.isLoading,
    error: clearError ? null : (error ?? this.error),
  );
}

/// العناوين تُخزَّن على الخادم لمتابعة المستخدم لها من أي هاتف؛ النسخة
/// المحلية تبقى للاطلاع الفوري عند انقطاع الشبكة.
class AddressNotifier extends StateNotifier<AddressState> {
  AddressNotifier(this._ref)
    : super(AddressState(list: LocalStore.addressesCache ?? const []));

  final Ref _ref;

  void _persistLocal() => LocalStore.persistAddresses(state.list);

  Future<String?> load() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final res = await ApiClient.get('/addresses');
      final list = ((res['addresses'] as List?) ?? const [])
          .whereType<Map>()
          .map((j) => AddressModel.fromJson(j.cast<String, dynamic>()))
          .toList();
      state = state.copyWith(list: list, isLoading: false);
      _persistLocal();
      return null;
    } on ApiException catch (e) {
      state = state.copyWith(isLoading: false);
      if (e.isNetwork) {
        return 'لا يوجد اتصال. تُعرض العناوين المحفوظة على هذا الجهاز.';
      }
      state = state.copyWith(error: e.message);
      return e.message;
    }
  }

  Future<String?> save(AddressModel address) async {
    final isNew = address.id.isEmpty || address.id.startsWith('local-');
    final payload = address.toPayload();
    if (isNew) payload.remove('id');

    try {
      final res = await ApiClient.post('/addresses', payload);
      final saved = AddressModel.fromJson(res);
      // الخادم يُلغي الافتراضية عن البقية عند تعيين عنوان جديد كافتراضي.
      final list = state.list.map((a) {
        if (a.id == saved.id) return saved;
        return saved.isDefault ? a.copyWith(isDefault: false) : a;
      }).toList();
      if (!list.any((a) => a.id == saved.id)) list.add(saved);
      state = state.copyWith(list: _redefault(list));
      _persistLocal();
      return null;
    } on ApiException catch (e) {
      if (!e.isNetwork) return e.message;
      _ref
          .read(outboxProvider.notifier)
          .enqueue(
            method: 'POST',
            path: '/addresses',
            label: isNew ? 'إضافة عنوان' : 'تعديل عنوان',
            body: payload,
          );
      if (isNew) {
        final temp = address.copyWith(
          id: 'local-${DateTime.now().microsecondsSinceEpoch}',
        );
        state = state.copyWith(list: _redefault([...state.list, temp]));
        _persistLocal();
      }
      return 'حُفظ العنوان على جهازك وسيُرسل عند عودة الشبكة.';
    }
  }

  Future<String?> remove(String id) async {
    final previous = state.list;
    final next = previous.where((a) => a.id != id).toList();
    state = state.copyWith(list: _redefault(next));
    _persistLocal();

    if (id.startsWith('local-')) return null;
    try {
      await ApiClient.delete('/addresses/$id');
      return null;
    } on ApiException catch (e) {
      if (!e.isNetwork) {
        state = state.copyWith(list: previous);
        _persistLocal();
        return e.message;
      }
      _ref
          .read(outboxProvider.notifier)
          .enqueue(
            method: 'DELETE',
            path: '/addresses/$id',
            label: 'حذف عنوان',
          );
      return 'حُذف العنوان محلياً وستُستكمل تسويته عند عودة الشبكة.';
    }
  }

  Future<String?> setDefault(String id) async {
    final target = state.list.where((a) => a.id == id).firstOrNull;
    if (target == null) return 'العنوان لم يعد موجوداً.';
    if (id.startsWith('local-')) {
      state = state.copyWith(
        list: state.list.map((a) => a.copyWith(isDefault: a.id == id)).toList(),
      );
      _persistLocal();
      return null;
    }
    return save(target.copyWith(isDefault: true));
  }

  /// أول عنوان في القائمة يصبح الافتراضي تلقائياً إذا لم يكن هناك افتراضي.
  List<AddressModel> _redefault(List<AddressModel> list) {
    if (list.isEmpty || list.any((a) => a.isDefault)) return list;
    return [list.first.copyWith(isDefault: true), ...list.skip(1)];
  }
}

final addressProvider = StateNotifierProvider<AddressNotifier, AddressState>(
  (ref) => AddressNotifier(ref),
);

/// القائمة وحدها — لتبسيط الشاشات التي لا تهتم بالتحميل والخطأ.
final addressesProvider = Provider<List<AddressModel>>(
  (ref) => ref.watch(addressProvider.select((s) => s.list)),
);

final selectedAddressIdProvider = StateProvider<String?>((ref) => null);

final selectedAddressProvider = Provider<AddressModel?>((ref) {
  final list = ref.watch(addressesProvider);
  final sel = ref.watch(selectedAddressIdProvider);
  return list.where((a) => a.id == sel).firstOrNull ??
      list.where((a) => a.isDefault).firstOrNull ??
      list.firstOrNull;
});
