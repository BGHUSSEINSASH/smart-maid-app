import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_maid_app/core/nav/app_nav.dart';
import 'package:smart_maid_app/core/nav/shared_axis.dart';
import 'package:smart_maid_app/core/theme/app_theme.dart';

/// المحور المشترك حركة تُقاس لا تُرى: الداخلة والخارجة تزيحان من نفس المحور في
/// اتجاهين متقابلين، وهي النقطة التي أخفق فيها الانزلاق القديم — الصفحة
/// المغطّاة كانت تبقى ثابتة لأن secondaryAnimation لم تكن تُقرأ. القياس من
/// إحداثيات الرسم نفسها، لا من أنواع ودجات داخلية.
///
/// المسارين مغطّيان: صفحات الراوتر (SharedAxisPage) وpush المباشر الذي يأخذ
/// حركته من pageTransitionsTheme.
void main() {
  const screen = Size(400, 800);
  const rest = Offset(200, 400);

  Future<void> pumpPair(
    WidgetTester tester, {
    SharedAxisKind kind = SharedAxisKind.horizontal,
    bool reduceMotion = false,
    bool rawPush = false,
  }) async {
    tester.view.physicalSize = screen;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        // builder فوق الـNavigator: اتجاه القراءة ومعلّم تقليل الحركة يسريان
        // على انتقالات كل المسارات كما يسريان في التطبيق الحقيقي.
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(disableAnimations: reduceMotion),
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: child!,
          ),
        ),
        home: rawPush ? _PushHome() : _PagesHome(kind: kind),
      ),
    );

    await tester.tap(find.text('ادفع'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
  }

  testWidgets('الداخلة تأتي من اليسار والخارجة تخرج إلى اليمين', (
    tester,
  ) async {
    await pumpPair(tester);

    final a = tester.getCenter(find.text('الأولى'));
    final b = tester.getCenter(find.text('الثانية'));

    // العربية RTL: الجديد يدخل من يسار المحور والقديم يخرج يمينه.
    expect(b.dx, lessThan(rest.dx - 15));
    expect(a.dx, greaterThan(rest.dx + 15));
    expect(a.dy, closeTo(rest.dy, 1));
    expect(b.dy, closeTo(rest.dy, 1));

    await tester.pumpAndSettle();
    expect(tester.getCenter(find.text('الثانية')), rest);
  });

  testWidgets('المحور الرأسي يزيح رأسيًا بلا أفقية', (tester) async {
    await pumpPair(tester, kind: SharedAxisKind.vertical);

    final a = tester.getCenter(find.text('الأولى'));
    final b = tester.getCenter(find.text('الثانية'));

    expect(b.dy, greaterThan(rest.dy + 15)); // الجديدة تصعد من تحت
    expect(a.dy, lessThan(rest.dy - 15)); // القديمة تخرج من فوق
    expect(a.dx, closeTo(rest.dx, 1));
    expect(b.dx, closeTo(rest.dx, 1));
  });

  testWidgets('المسار العميق يكبر بلا إزاحة ليترك مكانه لرحلة Hero', (
    tester,
  ) async {
    await pumpPair(tester, kind: SharedAxisKind.depth);

    expect(tester.getCenter(find.text('الأولى')), rest);

    final entering = find.text('الثانية');
    // مركز النص لا يتغير تحت التكبير المركزي، أما أطرافه فتنكمش.
    final mid = tester.getTopLeft(entering);
    await tester.pumpAndSettle();
    final settled = tester.getTopLeft(entering);

    expect(mid.dx, greaterThan(settled.dx));
    expect(mid.dy, greaterThan(settled.dy));
  });

  testWidgets('تقليل الحركة ينقل فورًا بلا إزاحة معلّقة', (tester) async {
    await pumpPair(tester, reduceMotion: true);

    expect(find.text('الثانية'), findsOneWidget);
    expect(tester.getCenter(find.text('الثانية')), rest);
  });

  testWidgets('push المباشر يحرّك الصفحتين كما يحرّكهما الراوتر', (
    tester,
  ) async {
    await pumpPair(tester, rawPush: true);

    final a = tester.getCenter(find.text('الأولى'));
    final b = tester.getCenter(find.text('الثانية'));

    // هذا هو الفرق الذي دفع لترك PageRouteBuilder: عنه لا تُربط
    // secondaryAnimation فتبقى الصفحة القديمة جامدة تحت الجديدة.
    expect(a.dx, greaterThan(rest.dx + 15));
    expect(b.dx, lessThan(rest.dx - 15));
  });
}

/// مسار بصفحات، كما يركّبها الراوتر فعلًا.
class _PagesHome extends StatefulWidget {
  const _PagesHome({required this.kind});

  final SharedAxisKind kind;

  @override
  State<_PagesHome> createState() => _PagesHomeState();
}

class _PagesHomeState extends State<_PagesHome> {
  List<Page<void>> pages = const [];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (pages.isEmpty) pages = [page('a')];
  }

  Page<void> page(String key) => SharedAxisPage<void>.of(
    context: context,
    key: ValueKey(key),
    kind: widget.kind,
    // النص وحده في الوسط والزر في FloatingActionButton: لو جلس الزر داخل
    // العمود لتغيّر مركز نصّ الصفحة الأولى عن الثانية فقرأنا الفرق حركةً وهمية.
    child: Scaffold(
      body: Center(child: Text(key == 'a' ? 'الأولى' : 'الثانية')),
      floatingActionButton: key == 'a'
          ? FloatingActionButton(
              onPressed: () => setState(() {
                pages = [...pages, page('b')];
              }),
              child: const Text('ادفع'),
            )
          : null,
    ),
  );

  @override
  Widget build(BuildContext context) => Navigator(
    pages: pages,
    onDidRemovePage: (page) => pages.removeWhere((p) => p.key == page.key),
  );
}

/// مسار بـpush مباشر من نفس AppNav الذي تستخدمه الشاشات.
class _PushHome extends StatelessWidget {
  const _PushHome();

  @override
  @override
  Widget build(BuildContext context) => Scaffold(
    body: const Center(child: Text('الأولى')),
    floatingActionButton: FloatingActionButton(
      onPressed: () => AppNav.push(
        context,
        const Scaffold(body: Center(child: Text('الثانية'))),
      ),
      child: const Text('ادفع'),
    ),
  );
}
