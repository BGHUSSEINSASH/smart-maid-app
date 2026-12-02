import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../theme/tokens.dart';

/// أي محور تشاركه الشاشتان في الحركة.
enum SharedAxisKind {
  /// محتوى متصل بمحتوى سابق في نفس التسلسل: قائمة ← تفصيل، خطوة ← خطوة تالية.
  horizontal,

  /// مستوى جديد فوق محتوى غير مرتبط به مكانيًا: الرئيسية ← المحفظة، الملف ← الإعدادات.
  vertical,

  /// تبديل بلا علاقة مكانية أو مع Hero يطير بين الشاشتين: تلاشٍ مع تكبير خفيف.
  depth,
}

/// حركة الصفحة المعتمدة في التطبيق كله (Material 3: shared axis / fade through).
///
/// الفرق عن الانزلاق الذي كان مستخدمًا هنا: كان يزيح الصفحة الجديدة بـ ٤٪
/// ويتلاشى، من غير أن يقرأ `secondaryAnimation` إطلاقًا — فالصفحة المغطّاة
/// كانت تبقى ثابتة تحت الجديدة كطبقة باهتة بدل أن تخرج من نفس المحور. هنا
/// الصفحتان تتحركان معًا: الداخلة من حافة المحور، والخارجة إلى الحافة المقابلة.
///
/// الاتجاه يقلب نفسه تلقائيًا مع `Directionality`: العربية RTL، فـ«الأمام»
/// يدخل من اليسار ويخرج القديم يمينًا — عكس اللاتينية، وهو المطلوب بصريًا.
class SharedAxisPage<T> extends CustomTransitionPage<T> {
  /// `context` مطلوب هنا لأن مدة الحركة تُحسم عند إنشاء الصفحة: مع
  /// reduce-motion يجب أن تصفّر المدة نفسها، لا الحركة فقط، وإلا بقي المستخدم
  /// ربع ثانية بلا استجابة على شاشة قديمة لا يتحرك فيها شيء.
  SharedAxisPage.of({
    required super.key,
    required super.child,
    required SharedAxisKind kind,
    required BuildContext context,
  }) : super(
         transitionDuration: MediaQuery.disableAnimationsOf(context)
             ? Duration.zero
             : AppMotion.slow,
         reverseTransitionDuration: MediaQuery.disableAnimationsOf(context)
             ? Duration.zero
             : AppMotion.base,
         transitionsBuilder:
             (context, animation, secondaryAnimation, pageChild) =>
                 _SharedAxisTransition(
                   kind: kind,
                   enter: animation,
                   covered: secondaryAnimation,
                   child: pageChild,
                 ),
       );
}

/// نفس الحركة لمسارات `Navigator` المباشرة — `AppNav.push` و`pushReplacement`
/// في الفاتورة وملف العاملة الشبيه — لأنها تأخذ حركتها من
/// `pageTransitionsTheme` لا من الراوتر. هناك لا تُعرف علاقة الشاشة بالسابقة،
/// لكن المسارين تابعٌ للشاشة الجارية، فالافتراضي أفقي.
class SharedAxisTransitions extends PageTransitionsBuilder {
  const SharedAxisTransitions();

  @override
  Widget buildTransitions<T>(
    PageRoute<T>? route,
    BuildContext? context,
    Animation<double> animation,
    Animation<double>? secondaryAnimation,
    Widget child,
  ) {
    if (context == null || MediaQuery.disableAnimationsOf(context)) {
      return child;
    }
    return _SharedAxisTransition(
      kind: SharedAxisKind.horizontal,
      enter: animation,
      covered: secondaryAnimation ?? const AlwaysStoppedAnimation(0),
      child: child,
    );
  }
}

class _SharedAxisTransition extends StatelessWidget {
  final SharedAxisKind kind;
  final Animation<double> enter;
  final Animation<double> covered;
  final Widget child;

  const _SharedAxisTransition({
    required this.kind,
    required this.enter,
    required this.covered,
    required this.child,
  });

  // السعة ربع الشاشة: هذا هو مقدار Material، لا إزاحة تجميلية — الأصغر منها
  // يقرأ كانزلاق عام لا كانتقال على محور مشترك.
  static const double _slide = 0.25;
  static const double _slideY = 0.20;
  static const double _depthScale = 0.96;

  /// موضع الصفحة الداخلة قبل أن تستقر: `t` من صفر (بعيدًا) إلى واحد (في مكانها).
  Offset _enterOffset(double t, double forwardX) => switch (kind) {
    SharedAxisKind.horizontal => Offset(forwardX * (1 - t), 0),
    SharedAxisKind.vertical => Offset(0, _slideY * (1 - t)),
    SharedAxisKind.depth => Offset.zero,
  };

  /// موضع الصفحة التي تُغطّى وهي تخرج من نفس المحور إلى الحافة المقابلة.
  Offset _coverOffset(double t, double forwardX) => switch (kind) {
    SharedAxisKind.horizontal => Offset(-forwardX * t, 0),
    SharedAxisKind.vertical => Offset(0, -_slideY * t),
    SharedAxisKind.depth => Offset.zero,
  };

  @override
  Widget build(BuildContext context) {
    // العربية RTL: «الأمام» على المحور الأفقي هو اليسار، فالاتجاه يقلب نفسه
    // بحسب اتجاه القراءة بدل أن يُفرض من فوق.
    final forwardX = Directionality.of(context) == TextDirection.rtl
        ? -_slide
        : _slide;

    // منحنيات مُعلّقة على البناء نفسه: القيمة تُقرأ داخل البنّاء، لأن قراءتها
    // هنا تحبس الصفحة على أول إطار ولا تحدّث الإزاحة مع بقية الحركة.
    final entering = CurvedAnimation(
      parent: enter,
      curve: AppMotion.standard,
      reverseCurve: AppMotion.accelerate,
    );
    final covering = CurvedAnimation(
      parent: covered,
      curve: AppMotion.standard,
      reverseCurve: AppMotion.accelerate,
    );

    return AnimatedBuilder(
      animation: Listenable.merge([entering, covering]),
      builder: (context, _) {
        final e = entering.value.clamp(0.0, 1.0);
        final c = covering.value.clamp(0.0, 1.0);

        var content = child;
        if (kind == SharedAxisKind.depth) {
          // fadeThrough: الجديدة تكبر من ٩٦٪ وهي تدخل، ولا إزاحة إطلاقًا —
          // حتى لا تنافس رحلة Hero على نفس البكسل.
          content = Transform.scale(
            scale: _depthScale + (1 - _depthScale) * e,
            child: content,
          );
        }
        return Opacity(
          opacity: 1 - c,
          child: FractionalTranslation(
            translation: _coverOffset(c, forwardX),
            child: Opacity(
              opacity: e,
              child: FractionalTranslation(
                translation: _enterOffset(e, forwardX),
                child: content,
              ),
            ),
          ),
        );
      },
    );
  }
}
