import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

/// Decoration painters shared by the genre themes. They take colours as
/// arguments and know nothing about genres; each genre's `GenreDecor` picks
/// and combines them. No image assets are used anywhere.

/// Paints several painters in order.
class CompositePainter extends CustomPainter {
  CompositePainter(this.painters);
  final List<CustomPainter> painters;

  @override
  void paint(Canvas canvas, Size size) {
    for (final p in painters) {
      p.paint(canvas, size);
    }
  }

  @override
  bool shouldRepaint(CompositePainter old) {
    if (old.painters.length != painters.length) return true;
    for (var i = 0; i < painters.length; i++) {
      if (painters[i].runtimeType != old.painters[i].runtimeType || painters[i].shouldRepaint(old.painters[i])) {
        return true;
      }
    }
    return false;
  }
}

/// Flat colour fill (optionally with a line along the top edge).
class FillPainter extends CustomPainter {
  FillPainter(this.color, {this.topLine, this.topLineWidth = 1, this.topGlow = 0});
  final Color color;
  final Color? topLine;
  final double topLineWidth;
  final double topGlow;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = color);
    final line = topLine;
    if (line != null) {
      if (topGlow > 0) {
        canvas.drawLine(
          Offset.zero,
          Offset(size.width, 0),
          Paint()
            ..color = line
            ..strokeWidth = topLineWidth * 3
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, topGlow),
        );
      }
      canvas.drawLine(
        Offset(0, topLineWidth / 2),
        Offset(size.width, topLineWidth / 2),
        Paint()
          ..color = line
          ..strokeWidth = topLineWidth,
      );
    }
  }

  @override
  bool shouldRepaint(FillPainter old) => old.color != color || old.topLine != topLine || old.topGlow != topGlow;
}

// ---------------------------------------------------------------- RAP ----

/// Diagonal hazard-tape stripes.
class HazardTapePainter extends CustomPainter {
  HazardTapePainter(this.a, this.b, {this.stripe = 14});
  final Color a;
  final Color b;
  final double stripe;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, Paint()..color = a);
    final p = Paint()..color = b;
    final h = size.height;
    for (double x = -h; x < size.width + h; x += stripe * 2) {
      canvas.drawPath(
        Path()
          ..moveTo(x, h)
          ..lineTo(x + h, 0)
          ..lineTo(x + h + stripe, 0)
          ..lineTo(x + stripe, h)
          ..close(),
        p,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(HazardTapePainter old) => old.a != a || old.b != b;
}

/// Spray-can overspray: clusters of flat dots fading out from a centre.
class SprayDotsPainter extends CustomPainter {
  SprayDotsPainter(this.color, {this.seed = 1, this.clusters = 3, this.dots = 90, this.spread = 0.32});
  final Color color;
  final int seed;
  final int clusters;
  final int dots;

  /// Cluster radius as a fraction of the shortest side.
  final double spread;

  @override
  void paint(Canvas canvas, Size size) {
    final r = math.Random(seed);
    final p = Paint();
    final radius = size.shortestSide * spread;
    if (radius <= 0) return;
    for (var c = 0; c < clusters; c++) {
      final centre = Offset(r.nextDouble() * size.width, r.nextDouble() * size.height);
      for (var i = 0; i < dots; i++) {
        // Square the distance so dots thin out toward the edge.
        final d = math.pow(r.nextDouble(), 1.6) * radius;
        final a = r.nextDouble() * math.pi * 2;
        final pos = centre + Offset(math.cos(a) * d, math.sin(a) * d);
        final fade = 1 - d / radius;
        p.color = color.withValues(alpha: color.a * (0.15 + 0.6 * fade));
        canvas.drawCircle(pos, 0.6 + r.nextDouble() * 2.2 * fade, p);
      }
    }
  }

  @override
  bool shouldRepaint(SprayDotsPainter old) => old.color != color || old.seed != seed;
}

/// Paint drips hanging below the bottom edge of the painted box.
class DripPainter extends CustomPainter {
  DripPainter(this.color, {this.seed = 1});
  final Color color;
  final int seed;

  @override
  void paint(Canvas canvas, Size size) {
    final r = math.Random(seed);
    final p = Paint()..color = color;
    final count = (size.width / 70).clamp(2, 6).floor();
    for (var i = 0; i < count; i++) {
      final x = 14 + r.nextDouble() * (size.width - 28);
      final w = 4 + r.nextDouble() * 4;
      final len = 7 + r.nextDouble() * 18;
      final top = size.height - 1;
      canvas.drawRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTWH(x - w / 2, top, w, len),
          bottomLeft: Radius.circular(w / 2),
          bottomRight: Radius.circular(w / 2),
        ),
        p,
      );
      canvas.drawCircle(Offset(x, top + len), w * 0.62, p);
    }
  }

  @override
  bool shouldRepaint(DripPainter old) => old.color != color || old.seed != seed;
}

/// Solid background with a dashed line along the top edge.
class DashedTopPainter extends CustomPainter {
  DashedTopPainter(this.bg, this.dashColor, {this.dash = 12, this.gap = 7, this.stroke = 2.5});
  final Color bg;
  final Color dashColor;
  final double dash;
  final double gap;
  final double stroke;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = bg);
    final p = Paint()
      ..color = dashColor
      ..strokeWidth = stroke;
    for (double x = 0; x < size.width; x += dash + gap) {
      canvas.drawLine(Offset(x, stroke / 2), Offset(math.min(x + dash, size.width), stroke / 2), p);
    }
  }

  @override
  bool shouldRepaint(DashedTopPainter old) => old.bg != bg || old.dashColor != dashColor;
}

// ---------------------------------------------------------------- R&B ----

/// A soft diagonal satin sheen.
class SatinSheenPainter extends CustomPainter {
  SatinSheenPainter(this.color, {this.strength = 0.16});
  final Color color;
  final double strength;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            color.withValues(alpha: strength),
            color.withValues(alpha: 0),
            color.withValues(alpha: strength * 0.55),
            color.withValues(alpha: 0),
          ],
          stops: const [0, 0.38, 0.62, 1],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(SatinSheenPainter old) => old.color != color || old.strength != strength;
}

/// A soft radial glow (candlelight, neon bloom).
class RadialGlowPainter extends CustomPainter {
  RadialGlowPainter(this.color, {this.alignment = Alignment.center, this.radius = 0.7, this.intensity = 0.35});
  final Color color;
  final Alignment alignment;

  /// Radius as a fraction of the shortest side.
  final double radius;
  final double intensity;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final centre = alignment.alongSize(size);
    final r = size.shortestSide * radius;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = ui.Gradient.radial(
          centre,
          r,
          [color.withValues(alpha: intensity), color.withValues(alpha: intensity * 0.35), color.withValues(alpha: 0)],
          const [0, 0.45, 1],
        ),
    );
  }

  @override
  bool shouldRepaint(RadialGlowPainter old) =>
      old.color != color || old.intensity != intensity || old.alignment != alignment || old.radius != radius;
}

// --------------------------------------------------------------- ROCK ----

/// Photocopy grain: specks and a few toner streaks.
class GrainPainter extends CustomPainter {
  GrainPainter(this.color, {this.seed = 7, this.density = 0.0022});
  final Color color;
  final int seed;

  /// Specks per square logical pixel.
  final double density;

  @override
  void paint(Canvas canvas, Size size) {
    final r = math.Random(seed);
    final n = (size.width * size.height * density).clamp(20, 2600).toInt();
    final pts = List<Offset>.generate(n, (_) => Offset(r.nextDouble() * size.width, r.nextDouble() * size.height));
    canvas.drawPoints(
      ui.PointMode.points,
      pts,
      Paint()
        ..color = color
        ..strokeWidth = 1.2
        ..strokeCap = StrokeCap.round,
    );
    final streak = Paint()
      ..color = color.withValues(alpha: color.a * 0.5)
      ..strokeWidth = 1;
    for (var i = 0; i < 3; i++) {
      final y = r.nextDouble() * size.height;
      final x = r.nextDouble() * size.width * 0.6;
      canvas.drawLine(Offset(x, y), Offset(x + size.width * (0.15 + r.nextDouble() * 0.25), y + 0.6), streak);
    }
  }

  @override
  bool shouldRepaint(GrainPainter old) => old.color != color || old.seed != seed;
}

/// A rectangle with jagged, hand-torn top and bottom edges.
class TornBorder extends ShapeBorder {
  const TornBorder({this.seed = 0, this.depth = 4, this.step = 9});
  final int seed;
  final double depth;
  final double step;

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.zero;

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) => getOuterPath(rect);

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) {
    final r = math.Random(seed * 31 + 5);
    final path = Path()..moveTo(rect.left, rect.top + r.nextDouble() * depth);
    for (double x = rect.left + step; x < rect.right; x += step * (0.6 + r.nextDouble() * 0.8)) {
      path.lineTo(x, rect.top + r.nextDouble() * depth);
    }
    path.lineTo(rect.right - r.nextDouble() * 2, rect.top + r.nextDouble() * depth);
    path.lineTo(rect.right, rect.bottom - r.nextDouble() * depth);
    for (double x = rect.right - step; x > rect.left; x -= step * (0.6 + r.nextDouble() * 0.8)) {
      path.lineTo(x, rect.bottom - r.nextDouble() * depth);
    }
    path.lineTo(rect.left + r.nextDouble() * 2, rect.bottom - r.nextDouble() * depth);
    return path..close();
  }

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {}

  @override
  ShapeBorder scale(double t) => TornBorder(seed: seed, depth: depth * t, step: step);

  @override
  bool operator ==(Object other) =>
      other is TornBorder && other.seed == seed && other.depth == depth && other.step == step;

  @override
  int get hashCode => Object.hash(seed, depth, step);
}

/// Duct tape across a corner and (optionally) a safety pin.
class TapeAndPinPainter extends CustomPainter {
  TapeAndPinPainter({required this.tape, required this.pin, this.seed = 0, this.showPin = false});
  final Color tape;
  final Color pin;
  final int seed;
  final bool showPin;

  @override
  void paint(Canvas canvas, Size size) {
    final r = math.Random(seed + 11);
    final leftSide = seed.isEven;
    final tapeW = 54.0 + r.nextDouble() * 14;
    final cx = leftSide ? 26.0 : size.width - 26.0;
    canvas.save();
    canvas.translate(cx, 3);
    canvas.rotate((leftSide ? -1 : 1) * (0.5 + r.nextDouble() * 0.25));
    final rect = Rect.fromCenter(center: Offset.zero, width: tapeW, height: 17);
    // Tape body with ragged short ends.
    final body = Path()..moveTo(rect.left, rect.top);
    body.lineTo(rect.right, rect.top);
    for (var i = 1; i <= 4; i++) {
      body.lineTo(rect.right - (i.isOdd ? 3 : 0), rect.top + rect.height * i / 4);
    }
    body.lineTo(rect.left, rect.bottom);
    for (var i = 3; i >= 0; i--) {
      body.lineTo(rect.left + (i.isOdd ? 3 : 0), rect.top + rect.height * i / 4);
    }
    canvas.drawPath(body, Paint()..color = tape);
    final weave = Paint()
      ..color = const Color(0x33000000)
      ..strokeWidth = 0.7;
    for (double x = rect.left + 5; x < rect.right - 3; x += 5) {
      canvas.drawLine(Offset(x, rect.top + 1), Offset(x, rect.bottom - 1), weave);
    }
    canvas.restore();

    if (showPin) {
      final px = leftSide ? size.width - 40.0 : 40.0;
      canvas.save();
      canvas.translate(px, 4);
      canvas.rotate(-0.35);
      final p = Paint()
        ..color = pin
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..strokeCap = StrokeCap.round;
      // Pin: long bar, return bar, coil and clasp.
      canvas.drawLine(const Offset(-16, -3), const Offset(14, -3), p);
      canvas.drawLine(const Offset(-16, 4), const Offset(12, 4), p);
      canvas.drawArc(const Rect.fromLTWH(-21, -3, 8, 7), math.pi / 2, math.pi, false, p);
      canvas.drawRRect(
        RRect.fromRectAndRadius(const Rect.fromLTWH(11, -5.5, 9, 11), const Radius.circular(4)),
        Paint()..color = pin,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(TapeAndPinPainter old) =>
      old.tape != tape || old.pin != pin || old.seed != seed || old.showPin != showPin;
}

// ---------------------------------------------------------------- EDM ----

/// Perspective grid floor receding to a glowing horizon.
class GridFloorPainter extends CustomPainter {
  GridFloorPainter(this.line, this.horizon, {this.phase = 0, this.heightFactor = 0.42});
  final Color line;
  final Color horizon;

  /// 0..1, scrolls the horizontal lines toward the viewer.
  final double phase;
  final double heightFactor;

  @override
  void paint(Canvas canvas, Size size) {
    final top = size.height * (1 - heightFactor);
    final h = size.height - top;
    final cx = size.width / 2;
    final rect = Rect.fromLTWH(0, top, size.width, h);
    canvas.save();
    canvas.clipRect(rect);
    final p = Paint()..strokeWidth = 1;
    // Vertical lines fan out from the vanishing point.
    for (var i = -10; i <= 10; i++) {
      p.color = line.withValues(alpha: line.a * 0.55);
      canvas.drawLine(Offset(cx + i * 9.0, top), Offset(cx + i * size.width * 0.22, size.height), p);
    }
    // Horizontal lines bunch up near the horizon.
    const rows = 9;
    for (var i = 0; i < rows; i++) {
      final z = (i + phase) / rows;
      final y = top + h * z * z;
      p.color = line.withValues(alpha: line.a * (0.15 + 0.6 * z));
      canvas.drawLine(Offset(0, y), Offset(size.width, y), p);
    }
    canvas.restore();
    // Horizon bloom.
    canvas.drawRect(
      Rect.fromLTWH(0, top - 60, size.width, 120),
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(0, top - 60),
          Offset(0, top + 60),
          [horizon.withValues(alpha: 0), horizon.withValues(alpha: horizon.a * 0.3), horizon.withValues(alpha: 0)],
          const [0, 0.5, 1],
        ),
    );
  }

  @override
  bool shouldRepaint(GridFloorPainter old) => old.phase != phase || old.line != line || old.horizon != horizon;
}

/// CRT scanlines.
class ScanlinePainter extends CustomPainter {
  ScanlinePainter(this.color, {this.spacing = 4});
  final Color color;
  final double spacing;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = 1;
    for (double y = 0; y < size.height; y += spacing) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), p);
    }
  }

  @override
  bool shouldRepaint(ScanlinePainter old) => old.color != color || old.spacing != spacing;
}

// ------------------------------------------------------- CELEBRATIONS ----

/// Confetti burst that rains down. [t] runs 0..1.
class ConfettiPainter extends CustomPainter {
  ConfettiPainter(this.colors, this.t, {this.count = 140});
  final List<Color> colors;
  final double t;
  final int count;

  @override
  void paint(Canvas canvas, Size size) {
    final r = math.Random(42);
    final p = Paint();
    for (var i = 0; i < count; i++) {
      final x0 = r.nextDouble() * size.width;
      final speed = 0.6 + r.nextDouble() * 0.9;
      final drift = (r.nextDouble() - 0.5) * 120;
      final delay = r.nextDouble() * 0.35;
      final spin = r.nextDouble() * 12;
      final w = 5 + r.nextDouble() * 7;
      final local = ((t - delay) / (1 - delay)).clamp(0.0, 1.0);
      if (local <= 0) continue;
      final y = -20 + (size.height + 60) * local * speed;
      final x = x0 + drift * local + math.sin(local * 9 + i) * 10;
      p.color = colors[i % colors.length].withValues(alpha: (1 - local * 0.6).clamp(0.0, 1.0));
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(spin * local);
      canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: w, height: w * 0.45), p);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(ConfettiPainter old) => old.t != t;
}

/// Paint blobs slamming onto the screen with flying droplets and drips.
class SplatterPainter extends CustomPainter {
  SplatterPainter(this.color, this.t, {this.blobs = 7});
  final Color color;
  final double t;
  final int blobs;

  @override
  void paint(Canvas canvas, Size size) {
    final r = math.Random(9);
    final p = Paint()..color = color;
    for (var b = 0; b < blobs; b++) {
      final centre = Offset(size.width * (0.1 + r.nextDouble() * 0.8), size.height * (0.08 + r.nextDouble() * 0.7));
      final delay = b / blobs * 0.5;
      final local = ((t - delay) / 0.35).clamp(0.0, 1.0);
      final base = 26 + r.nextDouble() * 38;
      final droplets = 16 + r.nextInt(10);
      final specs = List.generate(
        droplets,
        (_) => (r.nextDouble() * math.pi * 2, 0.7 + r.nextDouble() * 1.9, 2 + r.nextDouble() * 7),
      );
      final dripLen = 30 + r.nextDouble() * 90;
      if (local <= 0) continue;
      final pop = Curves.easeOutBack.transform(local);
      canvas.drawCircle(centre, base * pop, p);
      for (final (angle, dist, rad) in specs) {
        canvas.drawCircle(centre + Offset(math.cos(angle), math.sin(angle)) * (base * dist * pop), rad * pop, p);
      }
      // A drip that keeps running after impact.
      final run = ((t - delay - 0.2) / 0.6).clamp(0.0, 1.0);
      if (run > 0) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(centre.dx - 4, centre.dy, 8, base * 0.8 + dripLen * run),
            const Radius.circular(4),
          ),
          p,
        );
      }
    }
  }

  @override
  bool shouldRepaint(SplatterPainter old) => old.t != t;
}

/// A band of light sweeping across with twinkling sparkles.
class ShimmerPainter extends CustomPainter {
  ShimmerPainter(this.color, this.t, {this.sparkles = 46});
  final Color color;
  final double t;
  final int sparkles;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final fade = math.sin(t * math.pi).clamp(0.0, 1.0);
    final sweep = -1.0 + 3.0 * t;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment(sweep - 0.7, -1),
          end: Alignment(sweep + 0.7, 1),
          colors: [
            color.withValues(alpha: 0),
            color.withValues(alpha: 0.38 * fade),
            color.withValues(alpha: 0),
          ],
        ).createShader(rect),
    );
    final r = math.Random(3);
    final p = Paint()
      ..color = color
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < sparkles; i++) {
      final pos = Offset(r.nextDouble() * size.width, r.nextDouble() * size.height);
      final phase = r.nextDouble();
      final tw = math.sin(((t * 3 + phase) % 1) * math.pi);
      final s = (2 + r.nextDouble() * 7) * tw * fade;
      if (s < 0.4) continue;
      p
        ..color = color.withValues(alpha: tw * fade)
        ..strokeWidth = 1.4;
      canvas.drawLine(pos - Offset(s, 0), pos + Offset(s, 0), p);
      canvas.drawLine(pos - Offset(0, s), pos + Offset(0, s), p);
    }
  }

  @override
  bool shouldRepaint(ShimmerPainter old) => old.t != t;
}

/// A guitar that snaps in two and throws splinters. [t] runs 0..1.
class GuitarSmashPainter extends CustomPainter {
  GuitarSmashPainter({required this.body, required this.neck, required this.spark, required this.t});
  final Color body;
  final Color neck;
  final Color spark;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final centre = Offset(size.width / 2, size.height * 0.42);
    // Phase 1 (0..0.25): guitar swings down. Phase 2: breaks apart.
    final swing = Curves.easeIn.transform((t / 0.25).clamp(0.0, 1.0));
    final brk = Curves.easeOutCubic.transform(((t - 0.25) / 0.75).clamp(0.0, 1.0));
    final fade = (1 - ((t - 0.7) / 0.3).clamp(0.0, 1.0));
    final bodyPaint = Paint()..color = body.withValues(alpha: fade);
    final neckPaint = Paint()..color = neck.withValues(alpha: fade);

    // Body half.
    canvas.save();
    canvas.translate(centre.dx - brk * 70, centre.dy + 60 + brk * 150);
    canvas.rotate(-1.1 + swing * 1.1 - brk * 1.6);
    final bodyPath = Path()
      ..moveTo(-34, -30)
      ..lineTo(-12, -44)
      ..lineTo(0, -22)
      ..lineTo(14, -46)
      ..lineTo(36, -26)
      ..lineTo(30, 30)
      ..lineTo(0, 44)
      ..lineTo(-32, 28)
      ..close();
    canvas.drawPath(bodyPath, bodyPaint);
    canvas.drawCircle(const Offset(0, 6), 9, Paint()..color = neck.withValues(alpha: fade * 0.6));
    canvas.restore();

    // Neck half.
    canvas.save();
    canvas.translate(centre.dx + brk * 90, centre.dy - 30 - brk * 110);
    canvas.rotate(-1.1 + swing * 1.1 + brk * 2.2);
    canvas.drawRect(const Rect.fromLTWH(-6, -110, 12, 100), neckPaint);
    canvas.drawRect(const Rect.fromLTWH(-12, -132, 24, 26), neckPaint);
    canvas.restore();

    if (t > 0.25) {
      final r = math.Random(5);
      final p = Paint()..strokeCap = StrokeCap.square;
      for (var i = 0; i < 34; i++) {
        final a = r.nextDouble() * math.pi * 2;
        final d = (40 + r.nextDouble() * size.width * 0.55) * brk;
        final len = 6 + r.nextDouble() * 16;
        final dir = Offset(math.cos(a), math.sin(a));
        final pos = centre + Offset(0, 40) + dir * d + Offset(0, brk * brk * 90);
        p
          ..color = (i.isEven ? spark : body).withValues(alpha: fade)
          ..strokeWidth = 2 + r.nextDouble() * 3;
        canvas.drawLine(pos, pos + dir * len, p);
      }
    }
  }

  @override
  bool shouldRepaint(GuitarSmashPainter old) => old.t != t;
}

/// Fills an arbitrary [ShapeBorder] (used for torn-paper bars).
class ShapeFillPainter extends CustomPainter {
  ShapeFillPainter(this.shape, this.color, {this.inset = EdgeInsets.zero});
  final ShapeBorder shape;
  final Color color;
  final EdgeInsets inset;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawPath(shape.getOuterPath(inset.deflateRect(Offset.zero & size)), Paint()..color = color);
  }

  @override
  bool shouldRepaint(ShapeFillPainter old) => old.color != color || old.shape != shape;
}
