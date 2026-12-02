import 'dart:math' as math;

import 'package:flutter/material.dart';

enum ArtKind { noReviews, emptySearch, offline }

/// Vector illustrations drawn with [CustomPainter] — no raster assets, no
/// generated artwork. Each one is built on a 120×96 unit box with a single
/// stroke weight so they read as one family next to the UI.
class LineArt extends StatelessWidget {
  final ArtKind kind;
  final double width;
  final Color? strokeColor;
  final Color? accentColor;

  const LineArt({
    super.key,
    required this.kind,
    this.width = 132,
    this.strokeColor,
    this.accentColor,
  });

  static const double _baseWidth = 120;
  static const double _baseHeight = 96;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ink =
        strokeColor ??
        theme.hintColor.withValues(
          alpha: theme.brightness == Brightness.dark ? 0.55 : 0.42,
        );
    final accent = accentColor ?? theme.colorScheme.primary;

    return SizedBox(
      width: width,
      height: width * (_baseHeight / _baseWidth),
      child: CustomPaint(
        painter: _ArtPainter(
          kind: kind,
          ink: ink,
          accent: accent,
          surface: theme.colorScheme.surface,
        ),
      ),
    );
  }
}

class _ArtPainter extends CustomPainter {
  final ArtKind kind;
  final Color ink;
  final Color accent;
  final Color surface;

  const _ArtPainter({
    required this.kind,
    required this.ink,
    required this.accent,
    required this.surface,
  });

  static const double _w = 120;
  static const double _stroke = 2.4;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / _w;
    canvas.scale(s);

    final line = Paint()
      ..color = ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = _stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final soft = Paint()
      ..color = accent.withValues(alpha: 0.10)
      ..style = PaintingStyle.fill;

    final accentLine = Paint()
      ..color = accent
      ..style = PaintingStyle.stroke
      ..strokeWidth = _stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    switch (kind) {
      case ArtKind.noReviews:
        _paintNoReviews(canvas, line, soft, accentLine);
      case ArtKind.emptySearch:
        _paintEmptySearch(canvas, line, soft, accentLine);
      case ArtKind.offline:
        _paintOffline(canvas, line, soft, accentLine);
    }
  }

  /// A review card, three text lines, and an unfilled star waiting to be given.
  void _paintNoReviews(Canvas c, Paint line, Paint soft, Paint accentLine) {
    final card = RRect.fromRectAndRadius(
      const Rect.fromLTWH(18, 14, 84, 60),
      const Radius.circular(10),
    );
    c.drawRRect(card, soft);
    c.drawRRect(card, line);

    for (var i = 0; i < 3; i++) {
      final y = 32.0 + i * 13;
      final x2 = i == 2 ? 74.0 : 88.0;
      c.drawLine(Offset(32, y), Offset(x2, y), line);
    }

    _star(c, const Offset(86, 66), 15, accentLine);
  }

  /// A document grid with a magnifier over it — "nothing matched your search".
  void _paintEmptySearch(Canvas c, Paint line, Paint soft, Paint accentLine) {
    final sheet = RRect.fromRectAndRadius(
      const Rect.fromLTWH(20, 12, 62, 74),
      const Radius.circular(10),
    );
    c.drawRRect(sheet, soft);
    c.drawRRect(sheet, line);

    for (var i = 0; i < 4; i++) {
      final y = 30.0 + i * 12;
      c.drawLine(Offset(32, y), Offset(i.isEven ? 70 : 56, y), line);
    }

    const center = Offset(80, 60);
    c.drawCircle(center, 17, Paint()..color = surface);
    c.drawCircle(center, 17, accentLine);
    c.drawLine(
      center + Offset(12.5, 12.5),
      center + Offset(24, 24),
      accentLine,
    );
  }

  /// Two cable ends that stopped meeting — the offline / failed-load state.
  void _paintOffline(Canvas c, Paint line, Paint soft, Paint accentLine) {
    c.drawLine(const Offset(14, 52), const Offset(46, 52), line);
    c.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(46, 42, 14, 20),
        const Radius.circular(4),
      ),
      line,
    );

    c.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(66, 42, 14, 20),
        const Radius.circular(4),
      ),
      line,
    );
    c.drawLine(const Offset(80, 52), const Offset(112, 52), line);

    // The gap is marked with a spark, not a red X — a dropped connection is a
    // transient state, not an accusation.
    c.drawLine(const Offset(60, 24), const Offset(60, 34), accentLine);
    c.drawLine(const Offset(53, 29), const Offset(67, 29), accentLine);
  }

  void _star(Canvas c, Offset center, double r, Paint paint) {
    final path = Path();
    for (var i = 0; i < 10; i++) {
      final angle = -1.5708 + i * 0.6283;
      final radius = i.isEven ? r : r * 0.45;
      final p =
          center + Offset(math.cos(angle) * radius, math.sin(angle) * radius);
      if (i == 0) {
        path.moveTo(p.dx, p.dy);
      } else {
        path.lineTo(p.dx, p.dy);
      }
    }
    path.close();
    c.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_ArtPainter old) =>
      old.kind != kind ||
      old.ink != ink ||
      old.accent != accent ||
      old.surface != surface;
}
