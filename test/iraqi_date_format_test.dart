import 'package:flutter_test/flutter_test.dart';
import 'package:smart_maid_app/core/ui/time_format.dart';
import 'package:smart_maid_app/data/iraq.dart';

/// التوحيد مقصود: كان كل مكان يكتب التاريخ بنمطه — `yyyy/MM/dd` في الفاتورة،
/// `d/MM/y -- HH:mm` في المحفظة — وكان `DateFormat(_, 'ar')` يعطي أسماء المشرق
/// (يناير، أكتوبر) لا أسماء العراق التي يقرأها المستخدم في أوراقه. الأرقام
/// تبقى لاتينية، فلا تحويل أرقام ولا نطاق زمني في الصيغة.
void main() {
  group('أسماء الأشهر العراقية', () {
    test('اثنا عشر شهرًا بترتيبها من كانون الثاني إلى كانون الأول', () {
      expect(kIraqiMonths, hasLength(12));
      expect(kIraqiMonths.first, 'كانون الثاني');
      expect(kIraqiMonths[1], 'شباط');
      expect(kIraqiMonths[5], 'حزيران');
      expect(kIraqiMonths[9], 'تشرين الأول');
      expect(kIraqiMonths.last, 'كانون الأول');
    });

    test('كل شهر يأخذ اسمه العراقي ولا اسم مشرقي في القائمة', () {
      const mashriq = [
        'يناير',
        'فبراير',
        'مارس',
        'أبريل',
        'مايو',
        'يونيو',
        'يوليو',
        'أغسطس',
        'سبتمبر',
        'أكتوبر',
        'نوفمبر',
        'ديسمبر',
      ];
      for (final month in List.generate(12, (i) => i + 1)) {
        expect(iraqiMonthName(month), kIraqiMonths[month - 1]);
        expect(mashriq, isNot(contains(iraqiMonthName(month))));
      }
    });
  });

  group('صيغ التواريخ', () {
    // 6 تشرين الثاني 2026 هو الجمعة.
    final date = DateTime(2026, 11, 6, 4, 7);

    test('اليوم والشهر والسنة والوقت', () {
      expect(iraqiDayMonth(date), '6 تشرين الثاني');
      expect(iraqiDayMonthYear(date), '6 تشرين الثاني 2026');
      expect(iraqiWeekdayDayMonth(date), 'الجمعة، 6 تشرين الثاني');
      expect(iraqiWeekdayFullDate(date), 'الجمعة، 6 تشرين الثاني 2026');
      expect(iraqiTime(date), '04:07');
      expect(iraqiDateTime(date), '6 تشرين الثاني 2026، 04:07');
    });

    test('الوقت بصيغتان رقميتان لا يختلط نهارٌ بليل', () {
      expect(iraqiTime(DateTime(2026, 1, 1, 0, 0)), '00:00');
      expect(iraqiTime(DateTime(2026, 1, 1, 12, 30)), '12:30');
      expect(iraqiTime(DateTime(2026, 1, 1, 23, 59)), '23:59');
      expect(iraqiMonthYear(DateTime(2026, 1, 1)), 'كانون الثاني 2026');
    });

    test('طرفا السنة لا يدخَران في منتصفها', () {
      expect(iraqiDayMonth(DateTime(2026, 12, 31)), '31 كانون الأول');
      expect(iraqiDayMonth(DateTime(2026, 1, 1)), '1 كانون الثاني');
    });
  });

  group('فترة الخادم YYYY-MM', () {
    test('اسم الشهر مع سنته', () {
      expect(iraqiMonthPeriod('2026-11'), 'تشرين الثاني 2026');
      // تاريخ كامل: اليوم لا معنى له في تسمية فترة، والشهر والسنة يكفيان.
      expect(iraqiMonthPeriod('2026-11-06'), 'تشرين الثاني 2026');
      expect(iraqiMonthPeriod('2025-12'), 'كانون الأول 2025');
    });

    test('صيغة غير متوقعة تُعرض كما هي بدل اختراع شهر', () {
      expect(iraqiMonthPeriod(''), '');
      expect(iraqiMonthPeriod('11-2026'), '11-2026');
      expect(iraqiMonthPeriod('2026-13'), '2026-13');
      expect(iraqiMonthPeriod('2026-00'), '2026-00');
      expect(iraqiMonthPeriod('تشرين'), 'تشرين');
    });
  });

  group('ما تبقّى من timeAgo وفاصل المحادثة', () {
    test('الأقدم من أسبوع يأخذ اسم الشهر العراقي', () {
      final old = DateTime.now().subtract(const Duration(days: 30));
      expect(timeAgo(old), iraqiDayMonth(old));
    });

    test('فاصل اليوم: بغير سنة في السنة الجارية، وبالسنة في غيرها', () {
      final now = DateTime.now();
      // شهرٌ غير الشهر الجاري: لا يقع على «اليوم» ولا على «أمس» مهما كان التاريخ.
      final sameYear = DateTime(
        now.year,
        now.month == 12 ? 11 : now.month + 1,
        28,
      );
      final label = daySeparatorLabel(sameYear);
      expect(label, iraqiWeekdayDayMonth(sameYear));
      expect(label, isNot(contains('${now.year}')));

      final otherYear = DateTime(now.year + 1, 3, 10);
      expect(daySeparatorLabel(otherYear), iraqiWeekdayFullDate(otherYear));
    });
  });
}
