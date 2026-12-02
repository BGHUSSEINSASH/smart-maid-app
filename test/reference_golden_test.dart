import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_maid_app/core/theme/app_theme.dart';
import 'package:smart_maid_app/data/models.dart';
import 'package:smart_maid_app/screens/worker_profile_screen.dart';
import 'package:smart_maid_app/widgets/worker_card.dart';

/// Renders the reference language to PNGs so the visual result can be
/// inspected without a phone or emulator attached.
///
/// Skipped in the normal suite: the PNGs depend on the host rasteriser, so
/// they drift between machines. Regenerate deliberately with
/// `RECORD_GOLDENS=1 flutter test --update-goldens test/reference_golden_test.dart`
final _record = Platform.environment['RECORD_GOLDENS'] == '1';

void main() {
  setUpAll(() async {
    // flutter_test substitutes Ahem; loading the real font is what makes the
    // PNGs readable as Arabic type rather than as grey boxes.
    final data = await rootBundle.load('assets/fonts/Cairo-Variable.ttf');
    final loader = FontLoader('Cairo')..addFont(Future.value(data));
    await loader.load();
  });

  const worker = WorkerModel(
    id: 'w-golden',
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
      theme: AppTheme.lightTheme,
      debugShowCheckedModeBanner: false,
      home: MediaQuery(
        data: const MediaQueryData(size: Size(390, 844)),
        child: child,
      ),
    ),
  );

  testWidgets('worker card golden', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 200));
    await tester.pumpWidget(
      wrap(
        Scaffold(
          body: ListView(
            children: [WorkerCard(worker: worker, onTap: () {})],
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 900));
    await expectLater(
      find.byType(WorkerCard),
      matchesGoldenFile('goldens/worker_card.png'),
    );
  }, skip: !_record);

  testWidgets('worker profile golden', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    await tester.pumpWidget(wrap(WorkerProfileScreen(worker: worker)));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
    await expectLater(
      find.byType(WorkerProfileScreen),
      matchesGoldenFile('goldens/profile_top.png'),
    );

    final state = tester.state<ScrollableState>(find.byType(Scrollable).first);
    state.position.jumpTo(620);
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
    await expectLater(
      find.byType(WorkerProfileScreen),
      matchesGoldenFile('goldens/profile_mid.png'),
    );
  }, skip: !_record);
}
