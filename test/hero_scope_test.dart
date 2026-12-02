import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_maid_app/data/models.dart';
import 'package:smart_maid_app/screens/worker_profile_screen.dart';
import 'package:smart_maid_app/widgets/worker_card.dart';

/// الواجهة الرئيسية تبقي تبويب «الرئيسية» وتبويب «الخدمات» حيّين معاً داخل
/// `IndexedStack` واحد، أي في PageRoute واحدة. Flutter يشترط أن لا يتكرر وسم
/// الـ Hero داخل المسار نفسه، فوسمٌ مبني على معرّف العاملة وحده كان يرمي
/// «multiple heroes that share the same tag» بمجرد وجود العاملة في القائمتين.
///
/// الاختبار يثبّت شيئين: أن القائمتين المتزامنتين لا تتصادمان، وأن البطاقة
/// والملف الذي تُفتح منه يتفقان على الوسم نفسه وإلا لا يطير شيء.
void main() {
  const worker = WorkerModel(
    id: 'w_hero_shared',
    name: 'امينة عبدالله',
    category: 'تنظيف',
    imageUrl: '',
    rating: 4.7,
    reviewCount: 18,
    jobsCompleted: 120,
    hourlyRate: 12,
    location: 'بغداد - الكرادة',
    isAvailable: true,
    skills: ['تنظيف عميق'],
    about: 'عاملة تنظيف ذات خبرة طويلة في البيوت والمكاتب.',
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

  /// كل وسوم الـ Hero الموجودة في الشجرة الحالية.
  List<String> heroTags(WidgetTester tester) => tester
      .widgetList<Hero>(find.byType(Hero))
      .map((h) => h.tag as String)
      .toList();

  testWidgets(
    'the same worker in two live tab lists does not collide on hero tags',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      await tester.pumpWidget(
        wrap(
          Scaffold(
            body: ListView(
              children: [
                WorkerCard(worker: worker, onTap: () {}, heroScope: 'home'),
                WorkerCard(worker: worker, onTap: () {}, heroScope: 'search'),
              ],
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 700));

      expect(tester.takeException(), isNull);
      final tags = heroTags(tester);
      expect(
        tags.toSet().length,
        tags.length,
        reason: 'لا وسم مكرر في مسار واحد',
      );
      expect(tags, containsAll(<String>['worker-avatar-home-w_hero_shared']));
    },
  );

  testWidgets('the card and the profile opened from it agree on one tag', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    await tester.pumpWidget(
      wrap(
        Scaffold(
          body: WorkerCard(worker: worker, onTap: () {}, heroScope: 'search'),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 700));
    final cardTags = heroTags(tester);

    await tester.pumpWidget(
      wrap(WorkerProfileScreen(worker: worker, heroScope: 'search')),
    );
    await tester.pump(const Duration(milliseconds: 700));
    final profileTags = heroTags(tester);

    expect(tester.takeException(), isNull);
    // الوسم المشترك هو كل الطيران: إن اختلفت الصيغة في أحد الملفين بَحِر
    // الانتقال بلا رسالة خطأ، فلا بد من مطابقة حرفية.
    for (final tag in <String>[
      'worker-avatar-search-w_hero_shared',
      'worker-name-search-w_hero_shared',
    ]) {
      expect(cardTags, contains(tag));
      expect(profileTags, contains(tag));
    }
  });

  testWidgets('a cold link still renders without a hero source', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    await tester.pumpWidget(wrap(const WorkerProfileScreen(worker: worker)));
    await tester.pump(const Duration(milliseconds: 700));

    expect(tester.takeException(), isNull);
    expect(heroTags(tester), contains('worker-avatar-home-w_hero_shared'));
  });
}
