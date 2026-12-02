import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_maid_app/widgets/app_sheet.dart';

/// نوافذ القوائم كانت اثنتي عشرة نسخة يدوية بترتيبات مختلفة، واثنتان منها
/// معطّلتان فعلياً: قائمة عناوين تفيض وتُخفي زر الإضافة، ومنتقي موعد محشور في
/// 72 بكسلاً. الاختبارات هنا تثبّت ما وُحّدت لأجله السحابة: ترتيب واحد،
/// جسم يتمرّر دائماً، قدم ثابتة خارج التمرير، ورسالة في الفراغ.
void main() {
  /// السحابة تُبنى في جذر الـ Navigator، فتكبير الخط يجب أن يُحقن عبر
  /// `MaterialApp.builder` وإلا قرأت السحابة مقياس النظام الافتراضي.
  Widget host({required void Function(BuildContext) open, double scale = 1}) {
    return MaterialApp(
      locale: const Locale('ar'),
      debugShowCheckedModeBanner: false,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
      home: Scaffold(
        body: Center(
          child: Builder(
            builder: (context) => FilledButton(
              onPressed: () => open(context),
              child: const Text('افتح السحابة'),
            ),
          ),
        ),
      ),
    );
  }

  List<SheetOption<String>> options(int count) => [
    for (var i = 1; i <= count; i++)
      SheetOption<String>(
        value: 'a$i',
        icon: Icons.home_rounded,
        label: 'العنوان $i',
        subtitle: 'بغداد — الكرادة، شارع $i',
        badge: i == 1 ? 'افتراضي' : '',
        selected: i == 2,
      ),
  ];

  Future<void> openSheet(WidgetTester tester) async {
    await tester.tap(find.text('افتح السحابة'));
    await tester.pumpAndSettle();
  }

  group('showOptionSheet', () {
    testWidgets('الترتيب واحد: عنوان ثم وصف ثم خيارات ثم قدم', (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      await tester.pumpWidget(
        host(
          open: (context) => showOptionSheet<String>(
            context: context,
            title: 'اختر عنوان الخدمة',
            subtitle: 'العنوان يصل للعاملة مع تفاصيل الوصول',
            options: options(3),
            footer: const Text('قدم السحابة'),
          ),
        ),
      );
      await openSheet(tester);

      final title = tester.getTopLeft(find.text('اختر عنوان الخدمة')).dy;
      final subtitle = tester
          .getTopLeft(find.text('العنوان يصل للعاملة مع تفاصيل الوصول'))
          .dy;
      final first = tester.getTopLeft(find.text('العنوان 1')).dy;
      final second = tester.getTopLeft(find.text('العنوان 2')).dy;
      final third = tester.getTopLeft(find.text('العنوان 3')).dy;
      final footer = tester.getTopLeft(find.text('قدم السحابة')).dy;

      expect(title, lessThan(subtitle));
      expect(subtitle, lessThan(first));
      expect(first, lessThan(second));
      expect(second, lessThan(third));
      expect(third, lessThan(footer));
      expect(tester.takeException(), isNull);
    });

    testWidgets('قائمة طويلة تتمرّر عند 200% والقدم تبقى ثابتة', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      await tester.pumpWidget(
        host(
          scale: 2,
          open: (context) => showOptionSheet<String>(
            context: context,
            title: 'اختر عنوان الخدمة',
            subtitle: 'العنوان يصل للعاملة مع تفاصيل الوصول',
            options: options(8),
            footer: const Text('إضافة عنوان جديد'),
          ),
        ),
      );
      await openSheet(tester);

      // الفيضان يرمي استثناءً في RenderFlex؛ absence هو الدليل لا الصورة.
      expect(tester.takeException(), isNull);

      // السحابة لا تبتلع الشاشة: سقفها 86% من ارتفاعها.
      final sheet = tester.getRect(find.byType(BottomSheet));
      expect(sheet.height, lessThan(726));

      // القدم خارج التمرير، فلا تتحرك حين يتحرك الجسم.
      final footerBefore = tester.getTopLeft(find.text('إضافة عنوان جديد'));
      final footerTop = footerBefore.dy;
      // `SingleChildScrollView` يبني أبناءه كلها، فالخيار الثامن موجود في الشجرة
      // لكنه تحت حافة السحابة — الموضع هو دليل الرؤية لا وجود الودجت.
      expect(
        tester.getTopLeft(find.text('العنوان 8')).dy,
        greaterThan(sheet.bottom),
      );

      final body = find.byType(SingleChildScrollView);
      for (var i = 0; i < 8; i++) {
        if (tester.getTopLeft(find.text('العنوان 8')).dy < footerTop) break;
        await tester.drag(body, const Offset(0, -300));
        await tester.pumpAndSettle();
      }

      expect(tester.takeException(), isNull);
      expect(tester.getTopLeft(find.text('العنوان 8')).dy, lessThan(footerTop));
      expect(tester.getTopLeft(find.text('إضافة عنوان جديد')), footerBefore);
    });

    testWidgets('القائمة الفارغة رسالة وطريق خروج، لا سحابة صامتة', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      await tester.pumpWidget(
        host(
          open: (context) => showOptionSheet<String>(
            context: context,
            title: 'اختر عنوان الخدمة',
            options: const [],
            emptyMessage: 'لا عنوان محفوظاً على حسابك بعد',
            footer: const Text('إضافة عنوان الآن'),
          ),
        ),
      );
      await openSheet(tester);

      expect(find.text('لا عنوان محفوظاً على حسابك بعد'), findsOneWidget);
      expect(find.text('إضافة عنوان الآن'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('الاختيار يعيد قيمة الخيار ويغلق السحابة', (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      String? picked;
      await tester.pumpWidget(
        host(
          open: (context) async {
            picked = await showOptionSheet<String>(
              context: context,
              title: 'اختر عنوان الخدمة',
              options: options(3),
            );
          },
          scale: 1,
        ),
      );
      await openSheet(tester);

      await tester.tap(find.text('العنوان 3'));
      await tester.pumpAndSettle();

      expect(picked, 'a3');
      expect(find.byType(BottomSheet), findsNothing);
    });
  });

  group('showAppSheet', () {
    testWidgets('العنوان يبقى ظاهراً حين يتمرّر جسم طويل', (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      await tester.pumpWidget(
        host(
          open: (context) => showAppSheet<void>(
            context: context,
            title: 'بانتظار الإرسال',
            subtitle: 'هذه الإجراءات محفوظة على جهازك',
            builder: (_) => Column(
              children: [
                for (var i = 1; i <= 30; i++)
                  SizedBox(height: 60, child: Text('سطر $i')),
              ],
            ),
            footer: const Text('أرسل الآن'),
          ),
        ),
      );
      await openSheet(tester);

      expect(tester.takeException(), isNull);
      final titleTop = tester.getTopLeft(find.text('بانتظار الإرسال'));
      final footerTop = tester.getTopLeft(find.text('أرسل الآن')).dy;

      await tester.drag(
        find.byType(SingleChildScrollView),
        const Offset(0, -500),
      );
      await tester.pumpAndSettle();

      expect(find.text('بانتظار الإرسال'), findsOneWidget);
      expect(tester.getTopLeft(find.text('بانتظار الإرسال')), titleTop);
      expect(tester.getTopLeft(find.text('أرسل الآن')).dy, footerTop);
      // السطر الأول صار فوق حافة السحابة: الجسم تحرك والعنوان لم يتحرك.
      expect(tester.getTopLeft(find.text('سطر 1')).dy, lessThan(titleTop.dy));
      expect(tester.takeException(), isNull);
    });
  });
}
