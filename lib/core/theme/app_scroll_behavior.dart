import 'package:flutter/material.dart';

/// سلوك التمرير المعتمد في التطبيق كله: كل قائمة قابلة للسحب ولو قصُرت عن
/// الشاشة، لأن السحب للتحديث يفشل بصمت عندئذٍ — المستخدم يسحب ولا يحدث شيء.
/// فيزياء المنصة الأصلية تبقى أباً، فلا يتغيّر إحساس السحب ولا النطّقة.
class AppScrollBehavior extends MaterialScrollBehavior {
  const AppScrollBehavior();

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) =>
      AlwaysScrollableScrollPhysics(parent: super.getScrollPhysics(context));
}
