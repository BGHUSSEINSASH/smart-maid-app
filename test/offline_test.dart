import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_maid_app/core/api/api_client.dart';
import 'package:smart_maid_app/core/api/outbox.dart';
import 'package:smart_maid_app/core/storage/local_store.dart';
import 'package:smart_maid_app/data/catalog.dart';
import 'package:smart_maid_app/providers/holidays_provider.dart';

/// شبكة وهمية تمرّ من نفس ApiClient ونفس شفرة الأخطاء: ما يُختبر هو سلوك
/// التطبيق لا سلوك خادم حقيقي.
class _FakeNetwork {
  bool online = true;
  int status = 200;
  List<Map<String, Object?>> holidays = const [];
  final List<String> paths = [];
  final List<String> bodies = [];

  late final MockClient client = MockClient((request) async {
    if (!online) throw const SocketException('no route to host');
    paths.add(request.url.path);
    if (request.method != 'GET') bodies.add(utf8.decode(request.bodyBytes));
    return http.Response(
      jsonEncode(_bodyFor(request.url.path)),
      status,
      // بلا charset صريح يترتب أن الجسم العربي يُرمَّز بـ ASCII فتفقد
      // الاستجابة — خطأ الوهم لا خطأ التطبيق.
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
  });

  Object _bodyFor(String path) {
    if (path.endsWith('/holidays')) {
      return {'holidays': holidays, 'total': holidays.length};
    }
    if (path.endsWith('/workers/search')) {
      return [
        {
          'id': 'w1',
          'name': 'زينب',
          'category': 'تنظيف',
          'rating': 4.7,
          'reviewsCount': 12,
          'hourlyRate': 6,
          'city': 'بغداد',
          'available': true,
          'bio': 'عاملة منزلية',
        },
      ];
    }
    return {'ok': true};
  }
}

void main() {
  late _FakeNetwork net;

  setUp(() {
    net = _FakeNetwork();
    ApiClient.debugSetClient(net.client);
    SharedPreferences.setMockInitialValues({});
  });

  tearDown(() => ApiClient.debugSetClient(null));

  /// كل كتابة مؤجَّلة تعد المستخدم أنها «ستُرسل عند عودة الشبكة» — وهذا
  /// الاختبار إما يثبت الوعد أو يكشف أنه كان نصاً جميلاً بلا فعل.
  test(
    'queued write stays queued while offline and is sent when the network returns',
    () async {
      await LocalStore.hydrate();
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final outbox = container.read(outboxProvider.notifier);
      outbox.enqueue(
        method: 'POST',
        path: '/reviews',
        label: 'تقييم خدمة',
        body: {'bookingId': 'b1', 'rating': 5, 'comment': 'ممتاز'},
      );

      expect(container.read(outboxProvider).length, 1);
      expect(net.paths, isEmpty, reason: 'بلا شبكة: لا يجب أن يصل أي إرسال');

      net.online = false;
      final offline = await outbox.flush();
      expect(offline.stillOffline, isTrue);
      expect(container.read(outboxProvider).length, 1);

      net.online = true;
      final result = await outbox.flush();
      expect(result.sent, 1);
      expect(container.read(outboxProvider), isEmpty);
      expect(net.paths, contains('/api/v1/reviews'));
      expect(
        net.bodies.single,
        contains('ممتاز'),
        reason: 'نفس جسم الكتابة المؤجَّلة يصل، لا نسخة ناقصة منه',
      );
    },
  );

  test(
    'queued writes keep their order and a server rejection is reported',
    () async {
      await LocalStore.hydrate();
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final outbox = container.read(outboxProvider.notifier);
      outbox.enqueue(
        method: 'POST',
        path: '/reviews',
        label: 'تقييم',
        body: {'rating': 5},
      );
      outbox.enqueue(
        method: 'DELETE',
        path: '/addresses/a1',
        label: 'حذف عنوان',
      );

      // رفض الخادم (لا انقطاع): الكتابة تسقط من الصف وسببها يصل للمستخدم.
      net.status = 400;
      final result = await outbox.flush();
      expect(result.sent, 0);
      expect(result.stillOffline, isFalse);
      expect(result.rejected.length, 2);
      expect(result.rejected.first, contains('تقييم'));
      expect(container.read(outboxProvider), isEmpty);
      expect(net.paths, ['/api/v1/reviews', '/api/v1/addresses/a1']);
    },
  );

  test('the outbox survives a restart from disk', () async {
    await LocalStore.hydrate();
    final first = ProviderContainer();
    first
        .read(outboxProvider.notifier)
        .enqueue(
          method: 'PATCH',
          path: '/auth/me',
          label: 'تعديل الملف الشخصي',
          body: {'name': 'أم علي'},
        );
    // محاولة في انقطاع: الكتابة تبقى في الصف وعلى القرص.
    net.online = false;
    await first.read(outboxProvider.notifier).flush();
    first.dispose();

    LocalStore.outboxCache = null;
    await LocalStore.hydrate();
    final second = ProviderContainer();
    addTearDown(second.dispose);

    expect(
      second.read(outboxProvider).single.label,
      'تعديل الملف الشخصي',
      reason: 'الكتابة المعلّقة تُقرأ بعد إعادة التشغيل، ولا تُنسى معها الوعود',
    );

    net.online = true;
    final result = await second.read(outboxProvider.notifier).flush();
    expect(result.sent, 1);
    expect(net.paths, contains('/api/v1/auth/me'));
  });

  test(
    'sync drains the queue automatically once connectivity returns',
    () async {
      await LocalStore.hydrate();
      final container = ProviderContainer();
      addTearDown(container.dispose);

      container
          .read(outboxProvider.notifier)
          .enqueue(
            method: 'POST',
            path: '/addresses',
            label: 'إضافة عنوان',
            body: {'city': 'بغداد'},
          );
      net.online = false;
      await container.read(outboxSyncProvider.notifier).sync();
      expect(container.read(outboxProvider).length, 1);
      expect(
        container.read(outboxSyncProvider).message,
        contains('منقطعة'),
        reason: 'البانر يقول الحقيقة: لم يُرسل شيء',
      );

      net.online = true;
      await container.read(outboxSyncProvider.notifier).sync();
      expect(container.read(outboxProvider), isEmpty);
      expect(container.read(outboxSyncProvider).running, isFalse);
      expect(
        container.read(outboxSyncProvider).message,
        contains('أُرسلت'),
        reason: 'النتيجة تُروى بعد نجاح الإرسال، بلا «تم» كاذب',
      );
    },
  );

  test(
    'catalog keeps its snapshot through a failed refresh and a cold start',
    () async {
      await LocalStore.hydrate();

      await Catalog.hydrate();
      expect(Catalog.workers.map((w) => w.name), ['زينب']);
      expect(Catalog.isStale, isFalse);
      expect(Catalog.cachedAt, isNotNull);

      net.online = false;
      await Catalog.hydrate();
      expect(
        Catalog.workers.length,
        1,
        reason: 'انقطاع التحديث لا يمسح قائمة يعرفها الجهاز فعلاً',
      );
      expect(
        Catalog.isStale,
        isTrue,
        reason: 'والعرض المحفوظ يجب أن يُسمّى محفوظاً',
      );
      expect(Catalog.loadError, isNotNull);

      // إقلاع بارد: لا شيء في الذاكرة، والقرص وحده يحمل اللقطة.
      Catalog.workers = const [];
      Catalog.isStale = false;
      LocalStore.catalogCache = null;
      await LocalStore.hydrate();
      Catalog.hydrateFromCache();
      expect(Catalog.workers.single.name, 'زينب');
      expect(Catalog.isStale, isTrue);
    },
  );

  test(
    'declared holidays reach the picker from the server and survive offline',
    () async {
      await LocalStore.hydrate();
      net.holidays = const [
        {'id': 'h2', 'date': '2027-01-01', 'name': 'رأس السنة الميلادية'},
        {'id': 'h1', 'date': '2026-12-24', 'name': 'عيد الميلاد'},
      ];

      final container = ProviderContainer();
      addTearDown(container.dispose);
      expect(await container.read(holidaysProvider.notifier).load(), isNull);
      expect(
        container.read(holidaysProvider).map((h) => h.date).toList(),
        ['2026-12-24', '2027-01-01'],
        reason: 'منتقي الموعد يقرأ القائمة مرتبة بالتاريخ',
      );
      expect(
        holidayNameFor(
          DateTime(2026, 12, 24),
          container.read(holidayByDateProvider),
        ),
        'عيد الميلاد',
      );

      // إقلاع بارد في انقطاع: القرص وحده يحمل ما أعلنه الخادم سابقاً.
      net.online = false;
      LocalStore.holidaysCache = null;
      await LocalStore.hydrate();
      final restarted = ProviderContainer();
      addTearDown(restarted.dispose);
      expect(
        restarted.read(holidaysProvider),
        hasLength(2),
        reason: 'الكاش يُغذّي الشاشة قبل أول نداء شبكة',
      );

      expect(
        await restarted.read(holidaysProvider.notifier).load(),
        isNotNull,
        reason: 'الفشل يصل رسالةً لا صمتاً',
      );
      expect(
        restarted.read(holidaysProvider),
        hasLength(2),
        reason: 'وفشل التحديث لا يمسح عطلة معلنة ولا يخترع واحدة',
      );
    },
  );

  test('an undeclared year shows no holiday at all', () async {
    await LocalStore.hydrate();
    net.holidays = const [];
    final container = ProviderContainer();
    addTearDown(container.dispose);

    expect(await container.read(holidaysProvider.notifier).load(), isNull);
    expect(container.read(holidaysProvider), isEmpty);
    expect(
      holidayNameFor(
        DateTime(2026, 1, 1),
        container.read(holidayByDateProvider),
      ),
      isNull,
      reason: 'عطل لم تُعلنها الإدارة: الشاشة تقول أيام عمل عادية، لا أكثر',
    );
  });
}
