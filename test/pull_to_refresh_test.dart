import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_maid_app/core/theme/app_scroll_behavior.dart';

/// قائمة لا تملأ الشاشة لا تُنتج أي إشعار تمرير بالفيزياء الافتراضية، فيسقط
/// السحب للتحديث في صمت. سلوك التمرير العام هو ما يجعل السحب يصل إلى
/// RefreshIndicator أصلاً، بدل رقم مكرر في كل قائمة.
void main() {
  Widget shortList({required Future<void> Function() onRefresh}) => MaterialApp(
    scrollBehavior: const AppScrollBehavior(),
    home: Scaffold(
      body: RefreshIndicator(
        onRefresh: onRefresh,
        child: ListView(
          children: const [SizedBox(height: 40, child: Text('عنصر واحد'))],
        ),
      ),
    ),
  );

  testWidgets('قصر القائمة لا يمنع السحب للتحديث', (tester) async {
    var refreshed = 0;
    await tester.pumpWidget(shortList(onRefresh: () async => refreshed++));

    await tester.drag(find.byType(ListView), const Offset(0, 240));
    await tester.pumpAndSettle();

    expect(refreshed, 1);
  });

  testWidgets('سلوك التمرير يبقي فيزياء المنصة أباً', (tester) async {
    await tester.pumpWidget(shortList(onRefresh: () async {}));

    final context = tester.element(find.byType(ListView));
    final physics = ScrollConfiguration.of(context).getScrollPhysics(context);

    expect(physics, isA<AlwaysScrollableScrollPhysics>());
    expect(physics.parent, isNotNull);
  });
}
