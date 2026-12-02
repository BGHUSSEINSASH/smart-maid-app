// يشتقّ طبقات أيقونة المنصّة من الشعار المتجهي الأصلي، بلا أي صورة مولّدة.
//
// المصدر assets/icon/icon.png هو الشعار الكامل (خلفية متدرّجة + علامة بيضاء).
// الأيقونة المتكيّفة في أندرويد تحتاج طبقة أمامية شفافة ضمن حزام الأمان
// (66% من اللوحة)، وطبقة أحادية للسمات، وإلا ظهرت الحواف مقطوعة أو تكرّر
// الشعار داخل دائرة النظام.
//
// التشغيل: dart run tool/gen_brand_assets.dart
import 'dart:io';
import 'package:image/image.dart' as img;

const _canvas = 1024;

// حزام أمان الأيقونة المتكيّفة: 66% من اللوحة، مع هامش إضافي بسيط.
const _safeRatio = 0.60;

// خلفية الشعار متدرّجة نحويليّة؛ أدنى قناة فيها حول 70، والعلامة بيضاء
// نقية (255). الفرق بينهما يعطي ألفا ناعماً يحافظ على حواف العلامة المموّهة.
const _bgFloor = 70;

void main() {
  final master = File('assets/icon/icon.png');
  if (!master.existsSync()) {
    stderr.writeln('missing ${master.path}');
    exit(1);
  }
  final src = img.decodePng(master.readAsBytesSync());
  if (src == null) {
    stderr.writeln('cannot decode ${master.path}');
    exit(1);
  }

  final glyph = _extractGlyph(src);
  final box = _bounds(glyph);
  if (box == null) {
    stderr.writeln('no glyph pixels found — check the master icon');
    exit(1);
  }

  final cropped = img.copyCrop(
    glyph,
    x: box.x1,
    y: box.y1,
    width: box.x2 - box.x1 + 1,
    height: box.y2 - box.y1 + 1,
  );
  final safe = (_canvas * _safeRatio).round();
  final scale = safe / (cropped.width > cropped.height ? cropped.width : cropped.height);
  final w = (cropped.width * scale).round();
  final h = (cropped.height * scale).round();
  final fitted = img.copyResize(
    cropped,
    width: w,
    height: h,
    interpolation: img.Interpolation.cubic,
  );

  final foreground = _center(fitted, img.Image(width: _canvas, height: _canvas, numChannels: 4));
  final monoSource = _recolored(fitted, 0, 0, 0);
  final monochrome = _center(monoSource, img.Image(width: _canvas, height: _canvas, numChannels: 4));

  File('assets/icon/icon_foreground.png')
      .writeAsBytesSync(img.encodePng(foreground));
  File('assets/icon/icon_monochrome.png')
      .writeAsBytesSync(img.encodePng(monochrome));

  final coverage = _alphaPixels(glyph) / (src.width * src.height);
  stdout.writeln(
    'glyph bbox ${box.width}x${box.height} -> ${w}x$h inside ${safe}px safe zone '
    '(coverage ${(coverage * 100).toStringAsFixed(1)}%)',
  );
  stdout.writeln('wrote assets/icon/icon_foreground.png + icon_monochrome.png');
}

/// العلامة فقط: أبيض نقي بألفا مشتقّ من بياض البكسل في المصدر.
img.Image _extractGlyph(img.Image src) {
  final out = img.Image(width: src.width, height: src.height, numChannels: 4);
  for (var y = 0; y < src.height; y++) {
    for (var x = 0; x < src.width; x++) {
      final p = src.getPixel(x, y);
      final whiteness = [p.r, p.g, p.b].reduce((a, b) => a < b ? a : b);
      final alpha = (((whiteness - _bgFloor) * 255) / (255 - _bgFloor)).clamp(0, 255);
      out.setPixelRgba(x, y, 255, 255, 255, alpha.round());
    }
  }
  return out;
}

img.Image _recolored(img.Image src, int r, int g, int b) {
  final out = img.Image(width: src.width, height: src.height, numChannels: 4);
  for (var y = 0; y < src.height; y++) {
    for (var x = 0; x < src.width; x++) {
      final p = src.getPixel(x, y);
      out.setPixelRgba(x, y, r, g, b, p.a.toInt());
    }
  }
  return out;
}

img.Image _center(img.Image sprite, img.Image canvas) {
  final x = ((canvas.width - sprite.width) / 2).round();
  final y = ((canvas.height - sprite.height) / 2).round();
  return img.compositeImage(canvas, sprite, dstX: x, dstY: y);
}

class _Box {
  final int x1, y1, x2, y2;
  const _Box(this.x1, this.y1, this.x2, this.y2);
  int get width => x2 - x1 + 1;
  int get height => y2 - y1 + 1;
}

_Box? _bounds(img.Image image) {
  int? x1, y1, x2, y2;
  for (var y = 0; y < image.height; y++) {
    for (var x = 0; x < image.width; x++) {
      if (image.getPixel(x, y).a > 8) {
        x1 = (x1 == null || x < x1) ? x : x1;
        x2 = (x2 == null || x > x2) ? x : x2;
        y1 = (y1 == null || y < y1) ? y : y1;
        y2 = (y2 == null || y > y2) ? y : y2;
      }
    }
  }
  if (x1 == null) return null;
  return _Box(x1, y1!, x2!, y2!);
}

double _alphaPixels(img.Image image) {
  var n = 0.0;
  for (var y = 0; y < image.height; y++) {
    for (var x = 0; x < image.width; x++) {
      if (image.getPixel(x, y).a > 8) n++;
    }
  }
  return n;
}
