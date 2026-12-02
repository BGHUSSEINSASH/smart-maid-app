import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_maid_app/data/models.dart';
import 'package:smart_maid_app/widgets/worker_card.dart';
import 'package:smart_maid_app/screens/worker_profile_screen.dart';

void main() {
  const worker = WorkerModel(
    id: 'w-ref',
    name: 'امينة عبدالله',
    category: 'تنظيف',
    imageUrl: '',
    rating: 4.7,
    reviewCount: 18,
    jobsCompleted: 120,
    hourlyRate: 12,
    location: 'بغداد - الكرادة',
    isAvailable: true,
    skills: ['تنظيف عميق', 'غسيل وكي', 'ترتيب'],
    about:
        'عاملة تنظيف ذات خبرة طويلة في البيوت والمكاتب، أهتم بالتفاصيل '
        'والتعقيم وألتزام بالمواعيد.',
    verified: true,
    experienceYears: 6,
  );

  Widget wrap(Widget child) => ProviderScope(
    child: MaterialApp(
      locale: const Locale('ar'),
      debugShowCheckedModeBanner: false,
      home: MediaQuery(
        data: const MediaQueryData(size: Size(390, 844)),
        child: child,
      ),
    ),
  );

  testWidgets('WorkerCard renders inside a narrow phone width', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    await tester.pumpWidget(
      wrap(
        Scaffold(
          body: ListView(
            children: [WorkerCard(worker: worker, onTap: () {})],
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 700));
    expect(tester.takeException(), isNull);
    expect(find.text('امينة عبدالله'), findsOneWidget);
  });

  testWidgets('WorkerCard renders on a very narrow 320dp phone', (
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
      ),
    );
    await tester.pump(const Duration(milliseconds: 700));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Worker profile renders and scrolls to the end', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    await tester.pumpWidget(wrap(WorkerProfileScreen(worker: worker)));
    // نبض «متاحة الآن» مستمر، لذا مضخّات محدودة بدل pumpAndSettle.
    await tester.pump(const Duration(milliseconds: 700));
    expect(tester.takeException(), isNull);

    final state = tester.state<ScrollableState>(find.byType(Scrollable).first);
    state.position.jumpTo(2000);
    await tester.pump(const Duration(milliseconds: 700));
    expect(tester.takeException(), isNull);
    expect(find.text('احجز الآن'), findsOneWidget);
  });

  testWidgets('Worker profile renders at 320dp without overflow', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    await tester.pumpWidget(wrap(WorkerProfileScreen(worker: worker)));
    await tester.pump(const Duration(milliseconds: 700));
    expect(tester.takeException(), isNull);
  });
}
