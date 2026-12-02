import 'package:flutter/material.dart';

/// Spatial scale (4pt grid).
class AppSpace {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 24;
  static const double xxxl = 32;
  static const double huge = 40;

  /// Horizontal page gutter used by every screen.
  static const double gutter = 20;

  /// Smallest interactive target — dense icon controls must not go under it.
  static const double touch = 44;

  static const EdgeInsets page = EdgeInsets.symmetric(horizontal: gutter);
  static const EdgeInsets card = EdgeInsets.all(xl);
  static const EdgeInsets listBetween = EdgeInsets.only(bottom: md);
}

/// Corner radius scale.
class AppRadius {
  static const double xs = 8;
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 20;
  static const double xl = 24;
  static const double sheet = 28;
  static const double pill = 999;

  static BorderRadius get card => BorderRadius.circular(xl);
  static BorderRadius get tile => BorderRadius.circular(lg);
  static BorderRadius get control => BorderRadius.circular(md);
}

/// Semantic elevation. One resting recipe, one raised, one floating bar.
class AppElevation {
  static const List<BoxShadow> none = [];

  static const List<BoxShadow> resting = [
    BoxShadow(color: Color(0x0F0F172A), blurRadius: 18, offset: Offset(0, 6)),
  ];

  static const List<BoxShadow> raised = [
    BoxShadow(color: Color(0x140F172A), blurRadius: 32, offset: Offset(0, 12)),
  ];

  static const List<BoxShadow> floating = [
    BoxShadow(color: Color(0x1A0F172A), blurRadius: 24, offset: Offset(0, -4)),
  ];
}

/// قياسات شريط التنقل السفلي.
///
/// المحتوى يمتد خلف الشريط لأن `extendBody` مفعّل، فكل شاشة داخل الشريط
/// تحتاج فراغاً أسفل قائمتها يعادل ارتفاعه. الأرقام هنا مصدر واحد: رقم
/// مكتوب باليد في كل شاشة يتخلّف عند أول تعديل للشريط — وهذا بالضبط ما حصل
/// حين حُسبت الفجوة الوسطى القديمة على أربعة مواضع بينما التبويبات خمسة.
class AppTabMetrics {
  /// صفّ التبويبات: أيقونة واسمها.
  static const double row = 56;

  /// ارتفاع فعل «حجز جديد»: نص وأيقونة بلا حشو ولا حدود.
  static const double action = 44;
  static const double actionTop = 10;
  static const double actionBottom = 4;

  /// موضع الفعل فوق التبويبات.
  static const double actionSlot = actionTop + action + actionBottom;

  /// ارتفاع شريط العميل: التبويبات مع الزر الأساسي.
  static const double customerHeight = row + actionSlot;

  /// ارتفاع شريط العامل: التبويبات وحدها.
  static const double workerHeight = row;
}

/// Type scale.
///
/// Arabic script joins at the baseline, so tracking is left at 0 across the
/// scale — negative letterSpacing (the Latin display habit) breaks the
/// connection between glyphs and makes Cairo look broken. Hierarchy comes from
/// weight and size instead.
class AppType {
  static const TextStyle display = TextStyle(
    fontSize: 26,
    height: 1.25,
    fontWeight: FontWeight.w800,
  );

  static const TextStyle title = TextStyle(
    fontSize: 20,
    height: 1.3,
    fontWeight: FontWeight.w800,
  );

  static const TextStyle subtitle = TextStyle(
    fontSize: 16,
    height: 1.35,
    fontWeight: FontWeight.w700,
  );

  static const TextStyle body = TextStyle(
    fontSize: 14.5,
    height: 1.65,
    fontWeight: FontWeight.w500,
  );

  static const TextStyle label = TextStyle(
    fontSize: 13,
    height: 1.4,
    fontWeight: FontWeight.w700,
  );

  static const TextStyle caption = TextStyle(
    fontSize: 11.5,
    height: 1.4,
    fontWeight: FontWeight.w600,
  );

  static const TextStyle micro = TextStyle(
    fontSize: 10.5,
    height: 1.35,
    fontWeight: FontWeight.w700,
  );
}

/// Duration + curve tokens.
///
/// Curves are the Material 3 motion primitives: standard for in-place change,
/// decelerate for entry, accelerate for exit, spring for one-time emphasis.
class AppMotion {
  static const Duration instant = Duration(milliseconds: 120);
  static const Duration fast = Duration(milliseconds: 180);
  static const Duration base = Duration(milliseconds: 240);
  static const Duration slow = Duration(milliseconds: 320);
  static const Duration emphasis = Duration(milliseconds: 480);
  static const Duration sheet = Duration(milliseconds: 420);

  /// Per-item delay in a staggered entrance.
  static const Duration staggerStep = Duration(milliseconds: 45);
  static const int staggerMaxIndex = 6;

  static const Curve standard = Cubic(0.2, 0.0, 0.0, 1.0);
  static const Curve decelerate = Cubic(0.05, 0.7, 0.1, 1.0);
  static const Curve accelerate = Cubic(0.3, 0.0, 0.8, 0.15);
  static const Curve spring = Cubic(0.34, 1.56, 0.64, 1.0);

  /// Zeroed scale factor when the platform asks for reduced animations.
  static Duration scaled(BuildContext context, Duration duration) =>
      MediaQuery.disableAnimationsOf(context) ? Duration.zero : duration;

  static Duration staggerDelay(int index) =>
      staggerStep * (index < staggerMaxIndex ? index : staggerMaxIndex);
}

extension MotionTokens on BuildContext {
  bool get reduceMotion => MediaQuery.disableAnimationsOf(this);

  Duration dur(Duration d) => AppMotion.scaled(this, d);
}
