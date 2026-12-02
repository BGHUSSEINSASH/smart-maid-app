import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_maid_app/data/models.dart';
import 'package:smart_maid_app/providers/booking_provider.dart';
import 'package:smart_maid_app/providers/favorites_provider.dart';
import 'package:smart_maid_app/providers/holidays_provider.dart';
import 'package:smart_maid_app/providers/loyalty_provider.dart';
import 'package:smart_maid_app/providers/offers_provider.dart';

ProviderContainer makeContainer() => ProviderContainer();

const testWorker = WorkerModel(
  id: 'w_test',
  name: 'خدمة تنظيف',
  category: 'تنظيف منزلي',
  imageUrl: '',
  rating: 0,
  reviewCount: 0,
  jobsCompleted: 0,
  hourlyRate: 25,
  location: 'بغداد',
  isAvailable: true,
  skills: [],
  about: '',
);

void main() {
  group('Booking pricing', () {
    test('daily = hourly × 8', () {
      const flow = BookingFlowState(
        worker: testWorker,
        bookingType: BookingType.daily,
      );
      expect(flow.baseTotal, 200);
    });

    test('weekly gets 10% discount', () {
      const flow = BookingFlowState(
        worker: testWorker,
        bookingType: BookingType.weekly,
      );
      expect(flow.baseTotal, closeTo(25 * 40 * 0.9, 0.01));
    });

    test('monthly gets 20% discount', () {
      const flow = BookingFlowState(
        worker: testWorker,
        bookingType: BookingType.monthly,
      );
      expect(flow.baseTotal, closeTo(25 * 176 * 0.8, 0.01));
    });

    test('extras add to total', () {
      var flow = const BookingFlowState();
      expect(flow.total, 0);
      flow = const BookingFlowState(selectedExtras: ['deep', 'iron']);
      expect(flow.extrasTotal, 30);
    });

    test('time slot parsing keeps 24h hours', () {
      expect(slotHour('10:00 صباحاً'), 10);
      expect(slotHour('12:00 ظهراً'), 12);
      expect(slotHour('02:00 مساءً'), 14);
    });
  });

  group('Coupons', () {
    test('discount math is applied to the subtotal', () {
      const coupon = CouponModel(
        code: 'SMART50',
        title: 'خصم النصف',
        description: '',
        discountPercent: 50,
        minTotalUsd: 50,
      );
      expect(discountedTotal(200, coupon), 100);
      expect(couponDiscountFor(200, coupon: coupon), 100);
      expect(discountedTotal(200, null), 200);
    });

    test('an unknown coupon code is always rejected', () async {
      // كود غير موجود: يُرفض من الخادم (404) ومن دون شبكة (خطأ اتصال) —
      // النتيجة واحدة: لا قبول للكود local.
      final container = makeContainer();
      addTearDown(container.dispose);
      final r = await container
          .read(couponProvider.notifier)
          .apply('NOPE123', 200);
      expect(r.ok, isFalse);
      expect(container.read(couponProvider), isNull);
    });

    test('clear resets applied coupon', () {
      final container = makeContainer();
      addTearDown(container.dispose);
      container.read(couponProvider.notifier).clear();
      expect(container.read(couponProvider), isNull);
    });
  });

  group('Loyalty tiers', () {
    test('tier thresholds', () {
      expect(const LoyaltyState(points: 100).tier, LoyaltyTier.bronze);
      expect(const LoyaltyState(points: 700).tier, LoyaltyTier.silver);
      expect(const LoyaltyState(points: 2000).tier, LoyaltyTier.gold);
    });

    test('a fresh account starts with no points', () {
      final container = makeContainer();
      addTearDown(container.dispose);
      expect(container.read(loyaltyProvider).points, 0);
    });

    test('only the server balance unlocks a redemption', () {
      expect(const LoyaltyState().canRedeem(5), isFalse);
      expect(const LoyaltyState(points: 100).canRedeem(5), isTrue);
    });
  });

  group('Favorites', () {
    test('toggle adds and removes', () {
      final container = makeContainer();
      addTearDown(container.dispose);
      container.read(favoritesProvider.notifier).toggle('w_test');
      expect(container.read(favoritesProvider).contains('w_test'), isTrue);
      container.read(favoritesProvider.notifier).toggle('w_test');
      expect(container.read(favoritesProvider).contains('w_test'), isFalse);
    });
  });

  group('My bookings', () {
    test('a new account starts with no bookings', () {
      final container = makeContainer();
      addTearDown(container.dispose);
      expect(container.read(myBookingsProvider), isEmpty);
    });
  });

  group('Iraqi public holidays', () {
    // قائمة الخادم وحدها مصدر العطل: لا اسم ولا تاريخ يُخترع في التطبيق.
    test('with no server list and no cache, no day is a holiday', () {
      final container = makeContainer();
      addTearDown(container.dispose);
      expect(container.read(holidaysProvider), isEmpty);
      expect(
        holidayNameFor(
          DateTime(2026, 1, 1),
          container.read(holidayByDateProvider),
        ),
        isNull,
      );
    });

    test('a day matches only through the server date key', () {
      const holiday = IraqiHoliday(
        id: 'h1',
        date: '2026-01-01',
        name: 'رأس السنة الميلادية',
      );
      final byDate = {
        holiday.date: const [holiday],
      };
      expect(holidayNameFor(DateTime(2026, 1, 1), byDate), holiday.name);
      // الشهر واليوم بلا حشو لا يطابقان المفتاح نفسه.
      expect(holidayNameFor(DateTime(2026, 1, 2), byDate), isNull);
      expect(holidayNameFor(DateTime(2026, 11, 1), byDate), isNull);
    });

    test('two names on one day are shown together', () {
      const byDate = {
        '2027-05-01': [
          IraqiHoliday(id: 'h1', date: '2027-05-01', name: 'عيد الفطر المبارك'),
          IraqiHoliday(id: 'h2', date: '2027-05-01', name: 'عيد العمال'),
        ],
      };
      expect(
        holidayNameFor(DateTime(2027, 5, 1), byDate),
        'عيد الفطر المبارك، عيد العمال',
      );
    });

    test('grouping reads the server list by date', () {
      const declared = [
        IraqiHoliday(id: 'h2', date: '2026-12-25', name: 'عيد الميلاد'),
        IraqiHoliday(id: 'h1', date: '2026-01-01', name: 'رأس السنة'),
      ];
      final container = ProviderContainer(
        overrides: [
          holidaysProvider.overrideWith((_) => _DeclaredHolidays(declared)),
        ],
      );
      addTearDown(container.dispose);
      final grouped = container.read(holidayByDateProvider);
      expect(grouped.keys, containsAll(<String>['2026-01-01', '2026-12-25']));
      expect(grouped['2026-12-25'], hasLength(1));
      expect(holidayNameFor(DateTime(2026, 12, 25), grouped), 'عيد الميلاد');
    });
  });
}

/// قائمة معلنة تُحقن بدل شبكة: الاختبار يتحقق من التجميع لا من التحميل.
class _DeclaredHolidays extends HolidaysNotifier {
  _DeclaredHolidays(List<IraqiHoliday> declared) {
    state = declared;
  }
}
