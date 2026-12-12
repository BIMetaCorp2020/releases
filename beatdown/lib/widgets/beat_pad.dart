import 'package:material_ui/material_ui.dart';

import '../state/battle_controller.dart';
import 'genre_widgets.dart';

/// Tap-on-the-beat pad shown while a person has the stage.
///
/// A ring closes in on the pad once per beat; tapping as it lands is a
/// perfect hit. The pad reports how far off the beat each tap was.
class BeatPad extends StatefulWidget {
  const BeatPad({
    super.key,
    required this.bpm,
    required this.combo,
    required this.grade,
    required this.gradeCount,
    required this.onTap,
    this.recording = false,
  });

  final int bpm;
  final int combo;
  final BeatGrade? grade;
  final int gradeCount;
  final bool recording;

  /// Called with the tap's distance from the nearest beat, 0..0.5 beats.
  final ValueChanged<double> onTap;

  @override
  State<BeatPad> createState() => _BeatPadState();
}

class _BeatPadState extends State<BeatPad> with SingleTickerProviderStateMixin {
  late final AnimationController _beat = AnimationController(vsync: this, duration: _period)..repeat();

  Duration get _period => Duration(microseconds: (60000000 / widget.bpm.clamp(40, 240)).round());

  @override
  void didUpdateWidget(BeatPad old) {
    super.didUpdateWidget(old);
    if (old.bpm != widget.bpm) {
      _beat
        ..duration = _period
        ..repeat();
    }
  }

  @override
  void dispose() {
    _beat.dispose();
    super.dispose();
  }

  void _hit() {
    final v = _beat.value;
    widget.onTap(v < 0.5 ? v : 1 - v);
    Fx.tap(context);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.gt;
    final c = t.colors;
    final label = switch (widget.grade) {
      BeatGrade.perfect => 'PERFECT',
      BeatGrade.good => 'GOOD',
      BeatGrade.miss => 'OFF BEAT',
      null => 'TAP ON THE BEAT',
    };
    final gradeColor = switch (widget.grade) {
      BeatGrade.perfect => c.highlight,
      BeatGrade.miss => c.danger,
      _ => c.onFeature,
    };
    return Semantics(
      container: true,
      button: true,
      label: 'Beat pad. Tap on the beat. Combo ${widget.combo}',
      onTap: _hit,
      excludeSemantics: true,
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (_) => _hit(),
        child: GenrePanel(
          kind: PanelKind.feature,
          seed: 5,
          ornaments: false,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: SizedBox(
            height: 76,
            child: Row(
              children: [
                SizedBox(
                  width: 76,
                  height: 76,
                  child: AnimatedBuilder(
                    animation: _beat,
                    builder: (context, _) => CustomPaint(painter: _TargetPainter(_beat.value, c.onFeature, gradeColor)),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Re-keyed per tap so the same grade twice still pops.
                      TweenAnimationBuilder<double>(
                        key: ValueKey(widget.gradeCount),
                        tween: Tween(begin: widget.gradeCount == 0 ? 1 : 1.35, end: 1),
                        duration: t.motion.fast,
                        curve: t.motion.emphasis,
                        builder: (context, s, child) =>
                            Transform.scale(scale: s, alignment: Alignment.centerLeft, child: child),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          // Always the panel's own text colour: grade colours are for the target.
                          child: Text(label, maxLines: 1, style: t.label(20, color: c.onFeature)),
                        ),
                      ),
                      const SizedBox(height: 2),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          widget.combo > 1 ? 'Combo x${widget.combo}' : 'Hit it as the ring lands',
                          maxLines: 1,
                          style: t.body(13, color: c.onFeature, medium: true),
                        ),
                      ),
                    ],
                  ),
                ),
                if (widget.recording) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: ShapeDecoration(shape: t.chipShape, color: c.danger),
                    child: Text('REC', style: t.label(11, color: const Color(0xFFFFFFFF))),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TargetPainter extends CustomPainter {
  _TargetPainter(this.v, this.color, this.hitColor);
  final double v;
  final Color color;
  final Color hitColor;

  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero);
    final r = size.shortestSide / 2 - 3;
    final core = r * 0.42;
    // Flash on the beat, fading through it.
    final flash = (1 - v * 4).clamp(0.0, 1.0);
    canvas.drawCircle(centre, core, Paint()..color = Color.lerp(color.withValues(alpha: 0.28), hitColor, flash)!);
    canvas.drawCircle(
      centre,
      core,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..color = color,
    );
    // Closing ring: full size just after a beat, on the core at the next.
    canvas.drawCircle(
      centre,
      core + (r - core) * (1 - v),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2 + 2 * v
        ..color = color.withValues(alpha: 0.35 + 0.65 * v),
    );
  }

  @override
  bool shouldRepaint(_TargetPainter old) => old.v != v || old.color != color || old.hitColor != hitColor;
}
