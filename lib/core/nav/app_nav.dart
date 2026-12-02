import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class AppNav {
  AppNav._();

  /// فتح شاشة فوق الحالية من نفس الـNavigator حين لا يكون لها مسار في الراوتر.
  ///
  /// الحركة تأتي من `pageTransitionsTheme` في الثيم (محور مشترك أفقي)، وهي
  /// حركة الراوتر نفسها. كان المسار هنا `PageRouteBuilder`، وهذا النوع لا
  /// يحرّك الصفحة المغطّاة إطلاقًا: secondaryAnimation لا تُربط، فتبقى القديمة
  /// ثابتة تحت الجديدة ويقرأ الانتقال كانتهاء التطبيق لا كتقدّم داخله.
  static Future<T?> push<T>(BuildContext context, Widget page) => Navigator.of(
    context,
  ).push<T>(MaterialPageRoute<T>(builder: (context) => page));
}

class Haptics {
  Haptics._();

  static void light() => HapticFeedback.lightImpact();
  static void medium() => HapticFeedback.mediumImpact();
  static void success() => HapticFeedback.heavyImpact();
}
