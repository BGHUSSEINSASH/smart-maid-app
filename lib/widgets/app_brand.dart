import 'package:flutter/material.dart';
import '../core/theme/app_theme.dart';

/// علامة «Servi» مرسومة بالكود بالكامل (لا صورة نقطية ولا أصول مولّدة).
///
/// البلاطة بتدرّج الهوية، والداخل مِكنسة بخطوط سُمك ثابتة تبقى مقروءة
/// من 24px إلى 96px. [animate] يكشف الرسم بحركة قطرية واحدة عند الظهور.
class AppBrand extends StatelessWidget {
  final double size;
  final bool animate;

  /// بلاطة متدرجة؛ عند false تُرسم العلامة بلون [glyphColor] فقط.
  final bool tile;
  final Color glyphColor;

  const AppBrand({
    super.key,
    this.size = 76,
    this.animate = false,
    this.tile = true,
    this.glyphColor = Colors.white,
  });

  @override
  Widget build(BuildContext context) {
    final mark = CustomPaint(
      size: Size.square(size),
      painter: _BrandPainter(
        tile: tile,
        glyphColor: tile ? Colors.white : glyphColor,
      ),
    );
    if (!animate) return SizedBox(width: size, height: size, child: mark);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 620),
      curve: Curves.easeOutCubic,
      builder: (context, t, child) => Opacity(
        opacity: t.clamp(0.0, 1.0),
        child: Transform.scale(scale: 0.92 + 0.08 * t, child: child),
      ),
      child: SizedBox(width: size, height: size, child: mark),
    );
  }
}

class _BrandPainter extends CustomPainter {
  final bool tile;
  final Color glyphColor;

  const _BrandPainter({required this.tile, required this.glyphColor});

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    if (tile) {
      final rect = Rect.fromLTWH(0, 0, s, s);
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, Radius.circular(s * 0.29)),
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [AppColors.primary, AppColors.accent],
          ).createShader(rect),
      );
    }
    _drawBroom(canvas, s);
  }

  void _drawBroom(Canvas canvas, double s) {
    final stroke = Paint()
      ..color = glyphColor
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // المقبض: من الأعلى يميناً إلى رأس الفرشاة.
    stroke.strokeWidth = s * 0.075;
    canvas.drawLine(
      Offset(s * 0.70, s * 0.20),
      Offset(s * 0.46, s * 0.50),
      stroke,
    );

    // الطوق الذي يمسك الشعرات.
    stroke.strokeWidth = s * 0.085;
    canvas.drawLine(
      Offset(s * 0.36, s * 0.52),
      Offset(s * 0.54, s * 0.66),
      stroke,
    );

    // الشعرات: ثلاثة خطوط متوازية تنفتح نحو الأسفل يساراً.
    stroke.strokeWidth = s * 0.055;
    for (final t in const [0.0, 0.5, 1.0]) {
      final top = Offset.lerp(
        Offset(s * 0.38, s * 0.58),
        Offset(s * 0.52, s * 0.70),
        t,
      )!;
      final bottom = Offset.lerp(
        Offset(s * 0.26, s * 0.74),
        Offset(s * 0.40, s * 0.86),
        t,
      )!;
      canvas.drawLine(top, bottom, stroke);
    }

    // قاعدة الفرشاة: قوس مغلق يجمع الشعرات.
    stroke.strokeWidth = s * 0.06;
    final base = Path()
      ..moveTo(s * 0.24, s * 0.72)
      ..quadraticBezierTo(s * 0.30, s * 0.90, s * 0.46, s * 0.88);
    canvas.drawPath(base, stroke);
  }

  @override
  bool shouldRepaint(_BrandPainter old) =>
      old.tile != tile || old.glyphColor != glyphColor;
}
