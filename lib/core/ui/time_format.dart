import '../../data/iraq.dart';

/// كل ما يُعرض للمستخدم من تواريخ ووقت يمر من هنا، بقائمة أسماء واحدة.
///
/// الاعتماد على `DateFormat(pattern, 'ar')` وحده كان يعطي يناير وفبراير
/// وأكتوبر — أسماء المشرق — بينما يقرأ المستخدم في بغداد كانون الأول وتشرين
/// الأول، وكانت أنماط الشاشات تختلف من شاشة لأخرى (`yyyy/MM/dd` في الفاتورة،
/// `d/MM/y -- HH:mm` في المحفظة، `EEE، d MMMM` في حجوزاتي) فتنكسر له نفس
/// المعلومة بصيغتين. الأرقام تبقى لاتينية كبقية التطبيق.
String iraqiMonthName(int month) => kIraqiMonths[month - 1];

/// «6 تشرين الثاني»
String iraqiDayMonth(DateTime date) =>
    '${date.day} ${iraqiMonthName(date.month)}';

/// «6 تشرين الثاني 2026»
String iraqiDayMonthYear(DateTime date) =>
    '${iraqiDayMonth(date)} ${date.year}';

/// «السبت، 6 تشرين الثاني»
String iraqiWeekdayDayMonth(DateTime date) =>
    '${kArabicWeekdays[date.weekday]}، ${iraqiDayMonth(date)}';

/// «السبت، 6 تشرين الثاني 2026»
String iraqiWeekdayFullDate(DateTime date) =>
    '${kArabicWeekdays[date.weekday]}، ${iraqiDayMonthYear(date)}';

/// «14:30»
String iraqiTime(DateTime date) =>
    '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';

/// «6 تشرين الثاني 2026، 14:30»
String iraqiDateTime(DateTime date) =>
    '${iraqiDayMonthYear(date)}، ${iraqiTime(date)}';

/// «تشرين الثاني 2026» — الشهر وسنته وحدهما، لفترات الكشف الشهري وتجميع المقالات.
String iraqiMonthYear(DateTime date) =>
    '${iraqiMonthName(date.month)} ${date.year}';

/// فترة الخادم بصيغة `YYYY-MM` (أو تاريخ كامل `YYYY-MM-DD`) باسم الشهر العراقي.
/// الصيغة غير المتوقعة تُعرض كما هي: مصدر الخادم أحسن من شهر مُختلَق.
String iraqiMonthPeriod(String raw) {
  final parts = raw.split('-');
  if (parts.length < 2) return raw;
  final year = int.tryParse(parts[0]);
  final month = int.tryParse(parts[1]);
  if (year == null || month == null || month < 1 || month > 12) return raw;
  return '${iraqiMonthName(month)} $year';
}

String timeAgo(DateTime dt) {
  final diff = DateTime.now().difference(dt);
  if (diff.inMinutes < 1) return 'الآن';
  if (diff.inMinutes < 60) return 'منذ ${diff.inMinutes} د';
  if (diff.inHours < 24) return 'منذ ${diff.inHours} س';
  if (diff.inDays == 1) return 'أمس';
  if (diff.inDays < 7) return 'منذ ${diff.inDays} أيام';
  return iraqiDayMonth(dt);
}

String daySeparatorLabel(DateTime dt) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final that = DateTime(dt.year, dt.month, dt.day);
  if (that == today) return 'اليوم';
  if (that == today.subtract(const Duration(days: 1))) return 'أمس';
  if (that.year == today.year) return iraqiWeekdayDayMonth(dt);
  // غير السنة: بدون السنة يصير التاريخ مبهمًا، والفاصل في المحادثة يُقرأ وحده.
  return iraqiWeekdayFullDate(dt);
}
