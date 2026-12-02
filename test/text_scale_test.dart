import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_maid_app/data/models.dart';
import 'package:smart_maid_app/widgets/state_views.dart';
import 'package:smart_maid_app/widgets/worker_card.dart';

/// تكبير النص خيار مطبّق من إعدادات التطبيق نفسه ومن نظام التشغيل، ولا تُعرف
/// استجابته بالعين بل بتمرير الشاشات على مقياس كبير داخل اختبار.
///
/// المعيار هنا WCAG 1.4.4 مع حجم النظام «كبير جداً»: ٢٠٠٪ على الشاشات
/// القصيرة و١٦٠٪ على الهاتف الكامل. التمرير بلا الانزلاق خارج الحدود هو
/// المطلوب؛ أي RenderFlex يفيض يرمي استثناءً يمسكه takeException.
void main() {
  const worker = WorkerModel(
    id: 'w-scale',
    name: 'امينة عبدالله',
    category: 'تنظيف',
    imageUrl: '',
    rating: 4.7,
    reviewCount: 18,
    jobsCompleted: 120,
    hourlyRate: 12,
    location: 'بغداد - الكرادة',
    isAvailable: true,
    skills: ['تنظيف عميق', 'غسيل وكي'],
    about: 'عاملة تنظيف ذات خبرة طويلة في البيوت والمكاتب.',
    verified: true,
    experienceYears: 6,
  );

  Widget wrap(
    Widget child, {
    required double scale,
    Size size = const Size(390, 844),
  }) => ProviderScope(
    child: MaterialApp(
      locale: const Locale('ar'),
      debugShowCheckedModeBanner: false,
      home: MediaQuery(
        data: MediaQueryData(size: size, textScaler: TextScaler.linear(scale)),
        child: child,
      ),
    ),
  );

  testWidgets('the empty state scrolls instead of clipping at 200% text', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    await tester.pumpWidget(
      wrap(
        Scaffold(
          body: AppEmptyState(
            icon: Icons.notifications_off_rounded,
            title: 'لا إشعارات بعد',
            subtitle:
                'تصلك هنا تحديثات الحجز والرسائل والردود من الدعم عند توفّرها',
            primaryLabel: 'تصفّح الخدمات',
            onPrimary: () {},
          ),
        ),
        scale: 2.0,
      ),
    );
    await tester.pump(const Duration(milliseconds: 700));
    expect(tester.takeException(), isNull);
    expect(find.text('لا إشعارات بعد'), findsOneWidget);
  });

  testWidgets(
    'an empty state inside a scrolling column does not force infinite height',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      await tester.pumpWidget(
        wrap(
          Scaffold(
            body: SingleChildScrollView(
              child: Column(
                children: [
                  const Text('سجل النقاط'),
                  AppEmptyState(
                    icon: Icons.history_rounded,
                    title: 'لا سجل نقاط بعد',
                    subtitle: 'تُضاف النقاط بعد إتمام الحجز أو تقييم الخدمة',
                    primaryLabel: 'تصفّح الخدمات',
                    onPrimary: () {},
                  ),
                ],
              ),
            ),
          ),
          scale: 1.6,
        ),
      );
      await tester.pump(const Duration(milliseconds: 700));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('the error state keeps its retry action reachable at 200%', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 568));
    await tester.pumpWidget(
      wrap(
        Scaffold(
          body: AsyncStateView(
            phase: AsyncPhase.error,
            errorTitle: 'تعذّر تحميل تذاكرك',
            errorSubtitle: 'تحقق من اتصالك بالإنترنت وحاول مجدداً',
            onRetry: () async {},
          ),
        ),
        scale: 2.0,
        size: const Size(320, 568),
      ),
    );
    await tester.pump(const Duration(milliseconds: 700));
    expect(tester.takeException(), isNull);
    expect(find.text('إعادة المحاولة'), findsOneWidget);
  });

  testWidgets('worker card survives 160% text on a 320dp phone', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    await tester.pumpWidget(
      wrap(
        Scaffold(
          body: ListView(
            children: [WorkerCard(worker: worker, onTap: () {})],
          ),
        ),
        scale: 1.6,
        size: const Size(320, 640),
      ),
    );
    await tester.pump(const Duration(milliseconds: 700));
    expect(tester.takeException(), isNull);
    expect(find.text('امينة عبدالله'), findsOneWidget);
  });
}
