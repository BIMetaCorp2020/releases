import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/genre_theme.dart';

/// Paints one tap burst at [at]; [t] runs 0..1 over the burst's life.
///
/// Each genre answers a touch in its own material: sprayed paint, a soft
/// ripple, a cracked impact, or a neon ping.
void paintTapBurst(Canvas canvas, Offset at, double t, TapStyle style, GenreColors c, int seed) {
  final r = math.Random(seed);
  final out = Curves.easeOutCubic.transform(t);
  // Hold full strength early, then drop away.
  final fade = (1 - t * t).clamp(0.0, 1.0);
  switch (style) {
    case TapStyle.spray:
      final p = Paint();
      for (var i = 0; i < 34; i++) {
        final a = r.nextDouble() * math.pi * 2;
        final d = (6 + math.pow(r.nextDouble(), 1.5) * 46) * out;
        final size = 0.8 + r.nextDouble() * 2.6;
        p.color = c.accent.withValues(alpha: fade * (0.35 + 0.65 * r.nextDouble()));
        canvas.drawCircle(at + Offset(math.cos(a), math.sin(a)) * d, size * (1 - t * 0.4), p);
      }
      p.color = c.accent.withValues(alpha: fade * 0.5);
      canvas.drawCircle(at, 7 * (1 - out) + 2, p);
    case TapStyle.ripple:
      final p = Paint()..style = PaintingStyle.stroke;
      for (var i = 0; i < 2; i++) {
        final lt = ((t - i * 0.18) / (1 - i * 0.18)).clamp(0.0, 1.0);
        if (lt <= 0) continue;
        p
          ..strokeWidth = 1.4 - 0.6 * lt
          ..color = c.accent.withValues(alpha: (1 - lt) * 0.8);
        canvas.drawCircle(at, 8 + 40 * Curves.easeOut.transform(lt), p);
      }
      final s = Paint()..color = c.text.withValues(alpha: fade * 0.9);
      for (var i = 0; i < 6; i++) {
        final a = r.nextDouble() * math.pi * 2;
        final pos = at + Offset(math.cos(a), math.sin(a) - 0.4 * t) * (14 + r.nextDouble() * 30) * out;
        final k = (1.5 + r.nextDouble() * 3) * math.sin(math.pi * t);
        // Four-point sparkle.
        canvas.drawPath(
          Path()
            ..moveTo(pos.dx, pos.dy - k * 2)
            ..quadraticBezierTo(pos.dx, pos.dy, pos.dx + k * 2, pos.dy)
            ..quadraticBezierTo(pos.dx, pos.dy, pos.dx, pos.dy + k * 2)
            ..quadraticBezierTo(pos.dx, pos.dy, pos.dx - k * 2, pos.dy)
            ..quadraticBezierTo(pos.dx, pos.dy, pos.dx, pos.dy - k * 2),
          s,
        );
      }
    case TapStyle.crack:
      final p = Paint()
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.miter
        ..strokeWidth = 2.6 * fade + 0.6
        ..color = c.text.withValues(alpha: fade);
      final grow = Curves.easeOutExpo.transform(t);
      const rays = 7;
      for (var i = 0; i < rays; i++) {
        final a = i / rays * math.pi * 2 + r.nextDouble() * 0.6;
        final len = (22 + r.nextDouble() * 26) * grow;
        final path = Path()..moveTo(at.dx + math.cos(a) * 5, at.dy + math.sin(a) * 5);
        for (var s = 1; s <= 3; s++) {
          final j = a + (r.nextDouble() - 0.5) * 0.7;
          path.lineTo(at.dx + math.cos(j) * (5 + len * s / 3), at.dy + math.sin(j) * (5 + len * s / 3));
        }
        canvas.drawPath(path, p);
      }
      final d = Paint()..color = c.accent.withValues(alpha: fade);
      for (var i = 0; i < 8; i++) {
        final a = r.nextDouble() * math.pi * 2;
        final dist = (16 + r.nextDouble() * 40) * out;
        final pos = at + Offset(math.cos(a) * dist, math.sin(a) * dist + 26 * t * t);
        canvas.save();
        canvas.translate(pos.dx, pos.dy);
        canvas.rotate(a + t * 5);
        canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: 5, height: 3), d);
        canvas.restore();
      }
    case TapStyle.neon:
      for (var i = 0; i < 2; i++) {
        final lt = ((t - i * 0.2) / (1 - i * 0.2)).clamp(0.0, 1.0);
        if (lt <= 0) continue;
        final col = (i == 0 ? c.accent : c.secondary).withValues(alpha: 1 - lt);
        final half = 6 + 36 * Curves.easeOutCubic.transform(lt);
        canvas.save();
        canvas.translate(at.dx, at.dy);
        canvas.rotate(math.pi / 4 + lt * 0.5 * (i == 0 ? 1 : -1));
        final rect = RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset.zero, width: half * 2, height: half * 2),
          const Radius.circular(4),
        );
        canvas.drawRRect(
          rect,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 5
            ..color = col.withValues(alpha: (1 - lt) * 0.45)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
        );
        canvas.drawRRect(
          rect,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.6
            ..color = col,
        );
        canvas.restore();
      }
      final p = Paint()
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round
        ..color = c.highlight.withValues(alpha: fade);
      for (var i = 0; i < 8; i++) {
        final a = i / 8 * math.pi * 2;
        final dir = Offset(math.cos(a), math.sin(a));
        canvas.drawLine(at + dir * (20 + 36 * out), at + dir * (20 + 36 * out + 7 * fade), p);
      }
  }
}

class _Burst {
  _Burst(this.at, this.start, this.seed);
  final Offset at;
  final Duration start;
  final int seed;
}

/// Draws a genre-styled burst wherever the screen is touched.
///
/// Sits above the whole app and never takes part in hit testing.
class TapBurstLayer extends StatefulWidget {
  const TapBurstLayer({super.key, required this.child, this.style});
  final Widget child;

  /// Equipped tap effect; the arena's own when null.
  final TapStyle? style;

  static const life = Duration(milliseconds: 620);

  @override
  State<TapBurstLayer> createState() => _TapBurstLayerState();
}

class _TapBurstLayerState extends State<TapBurstLayer> with SingleTickerProviderStateMixin {
  // Runs only while a burst is alive.
  late final AnimationController _clock = AnimationController(vsync: this, duration: const Duration(days: 1));
  final List<_Burst> _bursts = [];
  int _seed = 0;

  Duration get _now => _clock.lastElapsedDuration ?? Duration.zero;

  void _down(PointerDownEvent e) {
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) return;
    if (!_clock.isAnimating) {
      _clock.forward(from: 0);
      _bursts.clear();
    }
    if (_bursts.length >= 6) _bursts.removeAt(0);
    _bursts.add(_Burst(e.localPosition, _now, _seed++));
  }

  void _prune() {
    final now = _now;
    _bursts.removeWhere((b) => now - b.start >= TapBurstLayer.life);
    if (_bursts.isEmpty && _clock.isAnimating) _clock.stop();
  }

  @override
  void initState() {
    super.initState();
    _clock.addListener(_prune);
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = GenreTheme.of(context);
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: _down,
      child: CustomPaint(
        foregroundPainter: _BurstPainter(_clock, _bursts, () => _now, widget.style ?? t.decor.tapStyle, t.colors),
        child: widget.child,
      ),
    );
  }
}

class _BurstPainter extends CustomPainter {
  _BurstPainter(Listenable clock, this.bursts, this.now, this.style, this.colors) : super(repaint: clock);
  final List<_Burst> bursts;
  final Duration Function() now;
  final TapStyle style;
  final GenreColors colors;

  @override
  void paint(Canvas canvas, Size size) {
    final n = now();
    for (final b in bursts) {
      final t = (n - b.start).inMicroseconds / TapBurstLayer.life.inMicroseconds;
      if (t < 0 || t >= 1) continue;
      paintTapBurst(canvas, b.at, t, style, colors, b.seed);
    }
  }

  @override
  bool shouldRepaint(_BurstPainter old) => old.style != style || old.colors != colors;
}

/// Squashes its child a little while a finger is down on it.
class PressSquash extends StatefulWidget {
  const PressSquash({super.key, required this.child, this.scale = 0.97});
  final Widget child;
  final double scale;

  @override
  State<PressSquash> createState() => _PressSquashState();
}

class _PressSquashState extends State<PressSquash> {
  bool _down = false;

  void _set(bool v) {
    if (_down != v && mounted) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    final m = GenreTheme.of(context).motion;
    return Listener(
      onPointerDown: (_) => _set(true),
      onPointerUp: (_) => _set(false),
      onPointerCancel: (_) => _set(false),
      child: AnimatedScale(
        scale: _down ? widget.scale : 1,
        duration: _down ? const Duration(milliseconds: 70) : m.fast,
        curve: _down ? Curves.easeOut : m.emphasis,
        child: widget.child,
      ),
    );
  }
}

/// Brings its child in once, when it is first built.
///
/// Children lower on the screen start a touch later, so a screen cascades in
/// from the top without any index bookkeeping in the screens themselves.
class Entrance extends StatefulWidget {
  const Entrance({super.key, required this.child});
  final Widget child;

  @override
  State<Entrance> createState() => _EntranceState();
}

class _EntranceState extends State<Entrance> with SingleTickerProviderStateMixin {
  static const _maxDelayMs = 260;
  late final AnimationController _c = AnimationController(vsync: this);
  double _delay = 0;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _c.value = 1;
      return;
    }
    final base = GenreTheme.of(context).motion.medium.inMilliseconds;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final box = context.findRenderObject();
      final h = MediaQuery.maybeSizeOf(context)?.height ?? 800;
      var frac = 0.0;
      if (box is RenderBox && box.hasSize && box.attached) {
        frac = (box.localToGlobal(Offset.zero).dy / h).clamp(0.0, 1.0);
      }
      final delayMs = (frac * _maxDelayMs).round();
      _delay = delayMs / (delayMs + base);
      _c
        ..duration = Duration(milliseconds: delayMs + base)
        ..forward();
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final m = GenreTheme.of(context).motion;
    return AnimatedBuilder(
      animation: _c,
      child: widget.child,
      builder: (context, child) {
        final raw = _c.value <= _delay ? 0.0 : (_c.value - _delay) / (1 - _delay);
        final v = m.curve.transform(raw.clamp(0.0, 1.0));
        if (v >= 1) return child!;
        return Opacity(
          opacity: raw.clamp(0.0, 1.0),
          alwaysIncludeSemantics: true,
          child: Transform.translate(
            offset: Offset(0, 18 * (1 - v)),
            child: Transform.scale(scale: 0.965 + 0.035 * v, child: child),
          ),
        );
      },
    );
  }
}
