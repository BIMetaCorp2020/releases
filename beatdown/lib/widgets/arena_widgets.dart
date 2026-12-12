import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'genre_widgets.dart';

/// Animated bar waveform. Moves while [playing], rests otherwise.
class Waveform extends StatefulWidget {
  const Waveform({super.key, required this.playing, this.height = 44, this.color, this.seed = 0, this.bpm = 100});
  final bool playing;
  final double height;
  final Color? color;
  final int seed;
  final int bpm;

  @override
  State<Waveform> createState() => _WaveformState();
}

class _WaveformState extends State<Waveform> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: _beat);

  // Two beats per cycle.
  Duration get _beat => Duration(milliseconds: (120000 / widget.bpm).round());

  @override
  void initState() {
    super.initState();
    if (widget.playing) _c.repeat();
  }

  @override
  void didUpdateWidget(Waveform old) {
    super.didUpdateWidget(old);
    _c.duration = _beat;
    if (widget.playing && !_c.isAnimating) {
      _c.repeat();
    } else if (!widget.playing && _c.isAnimating) {
      _c.stop();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.color ?? DefaultTextStyle.of(context).style.color ?? context.gt.colors.text;
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) => CustomPaint(
          size: Size(double.infinity, widget.height),
          painter: _WavePainter(color, _c.value, widget.seed, widget.playing, context.gt.radius >= 12),
        ),
      ),
    );
  }
}

class _WavePainter extends CustomPainter {
  _WavePainter(this.color, this.phase, this.seed, this.playing, this.rounded);
  final Color color;
  final double phase;
  final int seed;
  final bool playing;
  final bool rounded;

  @override
  void paint(Canvas canvas, Size size) {
    const gap = 3.0, barW = 4.0;
    final n = (size.width / (barW + gap)).floor();
    final r = math.Random(seed + 100);
    final p = Paint()..color = color;
    final a = phase * math.pi * 2;
    for (var i = 0; i < n; i++) {
      final base = 0.25 + r.nextDouble() * 0.6;
      final offset = r.nextDouble() * math.pi * 2;
      final live = playing ? 0.55 + 0.45 * math.sin(a * (1 + i % 3) + offset) : 0.55;
      final h = math.max(3.0, size.height * base * live);
      final rect = Rect.fromLTWH(i * (barW + gap), (size.height - h) / 2, barW, h);
      rounded ? canvas.drawRRect(RRect.fromRectAndRadius(rect, const Radius.circular(2)), p) : canvas.drawRect(rect, p);
    }
  }

  @override
  bool shouldRepaint(_WavePainter old) =>
      old.phase != phase || old.playing != playing || old.color != color || old.seed != seed;
}

/// Circular countdown. Animates smoothly between whole seconds and switches
/// to the warning colour and a pulse when [warning] is set.
class TimerRing extends StatelessWidget {
  const TimerRing({super.key, required this.secondsLeft, required this.total, required this.warning, this.size = 190});

  final int secondsLeft;
  final int total;
  final bool warning;
  final double size;

  @override
  Widget build(BuildContext context) {
    final t = context.gt;
    final c = t.colors;
    final color = warning ? c.danger : c.accent;
    final textColor = warning ? c.danger : c.text;
    return Semantics(
      label: '$secondsLeft seconds left',
      excludeSemantics: true,
      child: SizedBox(
        width: size,
        height: size,
        child: Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              left: -size * 0.3,
              right: -size * 0.3,
              top: -size * 0.3,
              bottom: -size * 0.3,
              child: IgnorePointer(
                child: BeatBuilder(
                  builder: (context, beat, _) => CustomPaint(painter: t.decor.timerGlow(c, beat, warning)),
                ),
              ),
            ),
            Positioned.fill(
              child: TweenAnimationBuilder<double>(
                tween: Tween(end: secondsLeft / total),
                duration: secondsLeft == total ? t.motion.medium : const Duration(seconds: 1),
                builder: (context, v, _) => CustomPaint(
                  painter: _RingPainter(
                    progress: v,
                    track: c.cardAlt,
                    color: color,
                    round: t.radius >= 12,
                    glow: t.button.glow,
                  ),
                ),
              ),
            ),
            AnimatedScale(
              scale: warning && secondsLeft.isOdd ? 1.12 : 1,
              duration: t.motion.medium,
              curve: t.motion.emphasis,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '$secondsLeft',
                    textScaler: TextScaler.noScaling,
                    style: t.number(size * 0.34, color: textColor),
                  ),
                  Text(
                    'SEC',
                    textScaler: TextScaler.noScaling,
                    style: t.label(size * 0.075, color: textColor),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({
    required this.progress,
    required this.track,
    required this.color,
    required this.round,
    required this.glow,
  });
  final double progress;
  final Color track;
  final Color color;
  final bool round;
  final double glow;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 12.0;
    final rect = (Offset.zero & size).deflate(stroke / 2);
    final base = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = track;
    canvas.drawArc(rect, 0, math.pi * 2, false, base);
    final sweep = math.pi * 2 * progress.clamp(0.0, 1.0);
    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = round ? StrokeCap.round : StrokeCap.butt
      ..color = color;
    if (glow > 0) {
      canvas.drawArc(
        rect,
        -math.pi / 2,
        sweep,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..color = color.withValues(alpha: 0.7)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, glow * 0.6),
      );
    }
    canvas.drawArc(rect, -math.pi / 2, sweep, false, arc);
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.progress != progress || old.color != color || old.track != track;
}

/// Sixteen-segment progress through a turn (bars / verses / riffs / drops).
class SegmentBar extends StatelessWidget {
  const SegmentBar({super.key, required this.done, required this.total, this.warning = false});
  final int done;
  final int total;
  final bool warning;

  @override
  Widget build(BuildContext context) {
    final t = context.gt;
    final c = t.colors;
    return Row(
      children: [
        for (var i = 0; i < total; i++)
          Expanded(
            child: AnimatedContainer(
              duration: t.motion.medium,
              curve: t.motion.curve,
              height: i < done ? 16 : 10,
              margin: const EdgeInsets.symmetric(horizontal: 1.5),
              decoration: ShapeDecoration(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(math.min(t.radius, 4))),
                color: i < done ? (warning ? c.danger : c.accent) : c.cardAlt,
                shadows: [
                  if (t.button.glow > 0 && i < done)
                    BoxShadow(color: (warning ? c.danger : c.accent).withValues(alpha: 0.6), blurRadius: 6),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// Plays the genre's champion celebration once over its parent.
class Celebration extends StatefulWidget {
  const Celebration({super.key, this.duration = const Duration(milliseconds: 2600)});
  final Duration duration;

  @override
  State<Celebration> createState() => _CelebrationState();
}

class _CelebrationState extends State<Celebration> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: widget.duration);

  @override
  void initState() {
    super.initState();
    _c.forward();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Fx.big(context);
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.gt;
    return IgnorePointer(
      child: Semantics(
        label: t.decor.celebrationName,
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) => _c.isCompleted
              ? const SizedBox.expand()
              : Opacity(
                  opacity: (1 - ((_c.value - 0.8) / 0.2)).clamp(0.0, 1.0),
                  child: CustomPaint(painter: t.decor.celebration(t.colors, _c.value), size: Size.infinite),
                ),
        ),
      ),
    );
  }
}
