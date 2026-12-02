import '../core/api/api_client.dart';
import '../core/storage/local_store.dart';
import 'models.dart';

/// كتالوج المنصة الفعلي — يُحمَّل من الخادم، ويبدأ فارغاً.
///
/// لا توجد بيانات تجريبية هنا: لا وجوه أشخاص حقيقيين، ولا تقييمات ولا
/// أعداد عاملات مُختلقة. أي شاشة تعرض هذا الكتالوج تعرض ما يخدمه الخادم.
///
/// النمط stale-while-revalidate: عند الإقلاع تُعرض آخر لقطة خدمها الخادم
/// فعلياً (إن وُجدت) ثم يُستبدل بها الأحدث؛ وحين تفقد الشبكة التحديث تبقى
/// نفس اللقطة مع [isStale] علامةً صادقة، بدل قائمة فارغة أو وعد ببيانات.
class Catalog {
  Catalog._();

  static List<WorkerModel> workers = const [];
  static List<WorkerModel> companyWorkers = const [];
  static List<CompanyModel> companies = const [];

  static bool loaded = false;
  static String? loadError;

  /// متى خدم الخادم هذه القائمة آخر مرة؛ null حين لا لقطة على الجهاز.
  static DateTime? get cachedAt => LocalStore.catalogCachedAt;

  /// true حين المعروض لقطة محفوظة ولم يتأكد الخادم أنها الأحدث.
  static bool isStale = false;

  static WorkerModel? byId(String id) {
    for (final worker in [...workers, ...companyWorkers]) {
      if (worker.id == id) return worker;
    }
    return null;
  }

  /// يملأ الشاشة من اللقطة المحلية قبل أول رد شبكة، حتى لا تُعرض فارغة
  /// ثانيةً على جهاز يحفظ بيانات حقيقية.
  static void hydrateFromCache() {
    final cached = LocalStore.catalogCache;
    if (cached == null || cached.isEmpty) return;
    workers = cached;
    loaded = true;
    isStale = true;
  }

  static Future<void> hydrate() async {
    try {
      final items = await ApiClient.getList('/workers/search');
      workers = items
          .whereType<Map<String, dynamic>>()
          .map(_workerFromJson)
          .toList();
      loaded = true;
      isStale = false;
      loadError = null;
      await LocalStore.persistCatalog(workers);
    } on ApiException catch (e) {
      loadError = e.message;
      // اللقطة المحفوظة تبقى معروضة إن وُجدت؛ بلا ذلك كانت الشبكة المنقطعة
      // تمحو قائمة خدمات يعرفها الجهاز فعلاً.
      isStale = workers.isNotEmpty;
      if (workers.isEmpty) loaded = false;
    } catch (_) {
      loadError = 'تعذر تحميل الخدمات';
      isStale = workers.isNotEmpty;
      if (workers.isEmpty) loaded = false;
    }
  }

  static WorkerModel _workerFromJson(Map<String, dynamic> json) => WorkerModel(
    id: json['id']?.toString() ?? '',
    name: json['name']?.toString() ?? '',
    category: json['category']?.toString() ?? '',
    imageUrl: '',
    rating: (json['rating'] as num?)?.toDouble() ?? 0,
    reviewCount: (json['reviewsCount'] as num?)?.toInt() ?? 0,
    jobsCompleted: 0,
    hourlyRate: (json['hourlyRate'] as num?)?.toDouble() ?? 0,
    location: json['city']?.toString() ?? '',
    isAvailable: json['available'] == true,
    skills: const [],
    about: json['bio']?.toString() ?? '',
    experienceYears: (json['experienceYears'] as num?)?.toInt(),
  );

  /// خدمات إضافية اختيارية بأسعار معلنة في التطبيق.
  static const extraServices = <ExtraService>[
    ExtraService(id: 'deep', name: 'تنظيف عميق', priceUsd: 20),
    ExtraService(id: 'laundry', name: 'غسيل ملابس', priceUsd: 15),
    ExtraService(id: 'iron', name: 'كي الملابس', priceUsd: 10),
    ExtraService(id: 'cooking', name: 'طبخ', priceUsd: 25),
    ExtraService(id: 'baby', name: 'رعاية أطفال', priceUsd: 20),
    ExtraService(id: 'shopping', name: 'تسوق ومشتريات', priceUsd: 15),
    ExtraService(id: 'elderly', name: 'رعاية مسنين', priceUsd: 20),
    ExtraService(id: 'plants', name: 'رعاية النباتات', priceUsd: 8),
  ];

  static const categories = ['تنظيف', 'أطفال', 'طبخ', 'مسنون', 'عميق', 'مكاتب'];

  static const timeSlots = [
    '08:00 صباحاً',
    '09:00 صباحاً',
    '10:00 صباحاً',
    '11:00 صباحاً',
    '12:00 ظهراً',
    '01:00 مساءً',
    '02:00 مساءً',
    '03:00 مساءً',
    '04:00 مساءً',
    '05:00 مساءً',
  ];

  /// أول وآخر موعد بداية متاح في [timeSlots]. جدول العاملة يعرض النص نفسه
  /// حتى لا يختلف ما تُظهره العاملة عمّا يحجزه العميل.
  static String get workingWindowLabel =>
      '${timeSlots.first} — ${timeSlots.last} (آخر بداية)';
}
