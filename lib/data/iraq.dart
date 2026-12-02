/// المرجع الجغرافي العراقي الوحيد في التطبيق.
///
/// المدن كانت تُشتق من `w.location` القادم من الخادم، فأي اختلاف في الكتابة
/// (`بغداد - الكرادة` مقابل `بغداد`) يُسقط نتيجة الفلتر نهائياً. القائمة هنا
/// هي العقد بين التطبيق والخادم، و`normalizeCity` هي المطابقة.
library;

/// مراكز المحافظات بالأسماء التي يستخدمها العراقيون فعلياً، لا أسماء المحافظات.
const List<String> kIraqiCities = [
  'بغداد',
  'البصرة',
  'الموصل',
  'أربيل',
  'النجف',
  'كربلاء',
  'السليمانية',
  'كركوك',
  'الناصرية',
  'الحلة',
  'العمارة',
  'السماوة',
  'الديوانية',
  'الكوت',
  'تكريت',
  'بعقوبة',
  'الرمادي',
  'الفلوجة',
  'دهوك',
];

/// أقسام بغداد — أكثر سوق خدمة منزلية كثافة، وتُعرض كاختيار ثانٍ بعد المدينة.
const List<String> kBaghdadDistricts = [
  'الكرادة',
  'المنصور',
  'زيونة',
  'الدورة',
  'الزعفرانية',
  'مدينة الصدر',
  'الأعظمية',
  'الغزالية',
  'الشعلة',
  'اليقظة',
  'العبيدي',
  'الجادرية',
  'البتاوين',
  'الطوبجي',
];

/// أسماء أحياء معروفة خارج بغداد.
const List<String> kOtherDistricts = [
  'جزيرة الأندلس', // الموصل
  'عنكاوا', // أربيل
  'كراج المنصور', // بغداد
  'بركة', // البصرة
  'العشار', // البصرة
];

/// رقم العراق الدولي — وحده المقبول في حقول الهاتف.
const String kIraqDialCode = '+964';

/// الجوال العراقي: 07 ثم تسعة أرقام (شبكة واحدة لكل الأرقام المحلية).
final RegExp kIraqiMobileRegex = RegExp(r'^07\d{9}$');

/// يحوّل أي صيغة محلية إلى الصيغة القابلة للمقارنة:
/// `+964 770 123 4567` و`009647701234567` و`07701234567` كلها تمر.
String? normalizeIraqiPhone(String raw) {
  final digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.startsWith('00964')) {
    return '0${digits.substring(5)}';
  }
  if (digits.startsWith('964') && digits.length > 11) {
    return '0${digits.substring(3)}';
  }
  return digits;
}

bool isValidIraqiMobile(String raw) {
  final n = normalizeIraqiPhone(raw);
  return n != null && kIraqiMobileRegex.hasMatch(n);
}

/// تطبيع اسم المكان للمقارنة: إزالة التشكيل و`ال-` والشرطات والهمزات البديلة.
/// لا يحاول هذا الدالة أن يكون محللاً نحوياً؛ هدفه أن يتطابق
/// `بغداد - الكرادة` مع `بغداد` و`الكرادة` مع `كرادة`.
String normalizeCity(String value) {
  var v = value.trim().toLowerCase();
  v = v.replaceAll(RegExp(r'[\u064B-\u0652\u0640]'), ''); // تشكيل وتطويل
  v = v.replaceAll(RegExp(r'[\s\-–—,،./]+'), ' ');
  v = v.replaceAll('أ', 'ا').replaceAll('إ', 'ا').replaceAll('آ', 'ا');
  v = v.replaceAll('ؤ', 'و').replaceAll('ئ', 'ي').replaceAll('ة', 'ه');
  v = v.replaceAll(RegExp(r'^ال'), '');
  return v.trim();
}

/// هل يذكر النص مدينة من [kIraqiCities]؟ يُستخدم للفلترة النصية الحرة.
String? cityIn(String value) {
  final hay = normalizeCity(value);
  for (final c in kIraqiCities) {
    if (hay.contains(normalizeCity(c))) return c;
  }
  return null;
}

/// أسماء الأيام بالأسماء العراقية، مفهرسة بـ `DateTime.weekday` (الفهرس صفر محجوز،
/// والأول هو الاثنين).
const List<String> kArabicWeekdays = [
  '',
  'الاثنين',
  'الثلاثاء',
  'الأربعاء',
  'الخميس',
  'الجمعة',
  'السبت',
  'الأحد',
];

/// أسماء الأشهر بالتقويم العراقي المستعمل في الدوائر والكتابة اليومية:
/// كانون الثاني … كانون الأول. تقويم Intl لسان `ar` يعطي يناير/فبراير/…
/// وهي أسماء المشرق العربي، فيظهر تاريخٌ على الشاشة بلغة لا يقرؤها المستخدم
/// من أوراقه الرسمية. مفهرسة بـ `DateTime.month` (الفهرس صفر = كانون الثاني).
const List<String> kIraqiMonths = [
  'كانون الثاني',
  'شباط',
  'آذار',
  'نيسان',
  'أيار',
  'حزيران',
  'تموز',
  'آب',
  'أيلول',
  'تشرين الأول',
  'تشرين الثاني',
  'كانون الأول',
];

/// يوم الراحة الأسبوعي في العراق: الجمعة وحدها عطلة ثابتة لكل المهن،
/// والسبت يوم عمل طبيعي في الخدمة المنزلية.
bool isIraqiRestDay(DateTime date) => date.weekday == DateTime.friday;

/// مفتاح التاريخ بصيغة `YYYY-MM-DD` المستخدمة في `leaveDates` على الخادم.
String dateKey(DateTime date) =>
    '${date.year}-${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';
