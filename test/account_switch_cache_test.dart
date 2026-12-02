import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_maid_app/core/storage/local_store.dart';
import 'package:smart_maid_app/data/models.dart';
import 'package:smart_maid_app/providers/booking_provider.dart';

/// الكاش المحلي نعمة حين تنقطع الشبكة، ونقمة حين ينتقل الحساب: متحكّم
/// «حجوزاتي» يبنى من `LocalStore.bookingsCache` في منشئه، فإبطال المزوّدات
/// وحده عند دخول حساب جديد يعيد بناء المتحكّم من كاش الحساب السابق. النتيجة
/// أن يرى الجديد حجوزات السابق وعناوينه واسمه — بلا شبكة أصلاً.
void main() {
  final previousBooking = BookingModel(
    id: 'b_prev_account',
    workerId: 'w_prev',
    workerName: 'عاملة الحساب السابق',
    workerImage: '',
    userId: 'u_prev',
    date: DateTime(2026, 11, 20, 10),
    timeSlot: '10:00 صباحاً',
    service: 'تنظيف منزلي',
    total: 24,
    status: BookingStatus.pending,
    paymentStatus: PaymentStatus.unpaid,
  );

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test(
    'switching accounts drops the previous account personal cache',
    () async {
      await LocalStore.hydrate();
      await LocalStore.persistBookings([previousBooking]);
      await LocalStore.persistCurrency('IQD');
      await LocalStore.hydrate();
      expect(LocalStore.bookingsCache, isNotNull);

      await LocalStore.clearUserData();

      expect(LocalStore.bookingsCache, isNull);
      expect(LocalStore.addressesCache, isNull);
      // تفضيل الجهاز لا الحساب: يبقى بعد الانتقال وإلا استيقظ المستخدم على عملة
      // لم يخترها.
      expect(LocalStore.currencyCodeCache, 'IQD');

      final container = ProviderContainer();
      addTearDown(container.dispose);
      expect(container.read(myBookingsProvider), isEmpty);
    },
  );
}
