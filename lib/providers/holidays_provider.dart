import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/api/api_client.dart';
import '../core/storage/local_store.dart';
import '../data/iraq.dart';
import '../data/models.dart';

/// العطل الرسمية كما تعلنها الدولة وتُدخلها الإدارة على الخادم.
///
/// القائمة تُجلب كاملة لا بنافذة تاريخ: لا يزيد العراق عن بضعة عشر يومًا في
/// السنة، والنافذة كانت تجعل الكاش المحلي جزءًا من السنة فيتغيّر منتقي الموعد
/// بحسب آخر شاشة زارها المستخدم.
class HolidaysNotifier extends StateNotifier<List<IraqiHoliday>> {
  HolidaysNotifier() : super(LocalStore.holidaysCache ?? const []);

  /// يعيد رسالة الخطأ للعرض، أو null عند النجاح. الفشل بلا شبكة لا يمسح ما
  /// في الحالة: الكاش يبقى معروضًا بدل أن تصبح الأيام كلها عادية زورًا.
  Future<String?> load() async {
    try {
      final res = await ApiClient.get('/holidays');
      final raw = res['holidays'];
      if (raw is! List) return null;
      final list =
          raw
              .whereType<Map<String, dynamic>>()
              .map(IraqiHoliday.fromJson)
              .where((h) => h.day != null)
              .toList()
            ..sort((a, b) => a.date.compareTo(b.date));
      state = list;
      await LocalStore.persistHolidays(list);
      return null;
    } on ApiException catch (e) {
      return e.message;
    }
  }
}

final holidaysProvider =
    StateNotifierProvider<HolidaysNotifier, List<IraqiHoliday>>(
      (ref) => HolidaysNotifier(),
    );

/// مفتاح التاريخ (`YYYY-MM-DD`) إلى عطلة ذلك اليوم. يومٌ واحد قد يحمل أكثر من
/// اسم، يُعرض أولها والباقي في التفصيل.
final holidayByDateProvider = Provider<Map<String, List<IraqiHoliday>>>((ref) {
  final grouped = <String, List<IraqiHoliday>>{};
  for (final h in ref.watch(holidaysProvider)) {
    grouped.putIfAbsent(h.date, () => []).add(h);
  }
  return grouped;
});

/// عطلة يوم بعينه أو null — الاسم وحده يكفي للشاشة، والقائمة الكاملة للخادم.
String? holidayNameFor(DateTime date, Map<String, List<IraqiHoliday>> byDate) {
  final list = byDate[dateKey(date)];
  if (list == null || list.isEmpty) return null;
  return list.map((h) => h.name).join('، ');
}
