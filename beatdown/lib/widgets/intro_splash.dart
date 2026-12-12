import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/themes.dart';
import 'bd_icons.dart';

/// Three-second branded intro shown over the app on cold start.
///
/// It is styled by the active [GenreTheme], so returning players land in
/// their own arena's colours and type. The app underneath is already built,
/// so the intro simply lifts away when it finishes.
class IntroSplash extends StatefulWidget {
  const IntroSplash({super.key, required this.child, this.enabled = true});
  final Widget child;
  final bool enabled;

  static const duration = Duration(milliseconds: 3000);

  @override
  State<IntroSplash> createState() => _IntroSplashState();
}

class _IntroSplashState extends State<IntroSplash> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: IntroSplash.duration);
  late bool _done = !widget.enabled;
  bool _started = false;
  bool _hit = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_done || _started) return;
    _started = true;
    // Respect Reduce Motion: keep the brand moment, drop the wait.
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _c.duration = const Duration(milliseconds: 700);
    }
    _c.addListener(_onTick);
    _c.forward().whenComplete(() {
      if (mounted) setState(() => _done = true);
    });
  }

  void _onTick() {
    // One thump as the wordmark lands.
    if (!_hit && _c.value >= 0.30) {
      _hit = true;
      HapticFeedback.mediumImpact();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  static double _seg(double v, double a, double b, [Curve curve = Curves.linear]) =>
      curve.transform(((v - a) / (b - a)).clamp(0.0, 1.0));

  @override
  Widget build(BuildContext context) {
    if (_done) return widget.child;
    final t = GenreTheme.of(context);
    final c = t.colors;
    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        AbsorbPointer(
          child: AnimatedBuilder(
            animation: _c,
            builder: (context, _) {
              final v = _c.value;
              final mic = _seg(v, 0.02, 0.24, Curves.easeOutBack);
              final word = _seg(v, 0.20, 0.36, Curves.easeOutCubic);
              final line = _seg(v, 0.34, 0.50, Curves.easeOut);
              final load = _seg(v, 0.38, 0.86, Curves.easeInOut);
              final exit = _seg(v, 0.88, 1.0, Curves.easeIn);
              final pulse = 0.5 + 0.5 * _seg(v, 0.0, 0.5, Curves.easeOut);
              return Opacity(
                opacity: 1 - exit,
                child: Transform.scale(
                  scale: 1 + exit * 0.18,
                  child: Material(
                    color: c.bg,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: RadialGradient(
                          center: const Alignment(0, -0.25),
                          radius: 0.9,
                          colors: [
                            c.accent.withValues(alpha: 0.16 * pulse),
                            c.accent.withValues(alpha: 0),
                          ],
                        ),
                      ),
                      child: SafeArea(
                        child: Semantics(
                          label: 'Beatdown is loading',
                          child: ExcludeSemantics(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Opacity(
                                  opacity: mic.clamp(0.0, 1.0),
                                  child: Transform.scale(
                                    scale: 0.4 + 0.6 * mic,
                                    child: BdIcon(BdIcons.mic, size: 112, color: c.accent),
                                  ),
                                ),
                                const SizedBox(height: 20),
                                Opacity(
                                  opacity: word,
                                  child: Transform.scale(
                                    scale: 2.2 - 1.2 * word,
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(horizontal: 24),
                                        child: Text('BEATDOWN', maxLines: 1, style: t.headline(52, color: c.text)),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Opacity(
                                  opacity: line,
                                  child: Transform.translate(
                                    offset: Offset(0, 10 * (1 - line)),
                                    child: Text(t.vocab('tagline'), style: t.tagline(18)),
                                  ),
                                ),
                                const SizedBox(height: 36),
                                _ArenaLoader(progress: load, radius: t.radius, track: c.border),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

/// Four-part loading bar: one segment per arena, filled in order.
class _ArenaLoader extends StatelessWidget {
  const _ArenaLoader({required this.progress, required this.radius, required this.track});
  final double progress;
  final double radius;
  final Color track;

  @override
  Widget build(BuildContext context) {
    final n = Genre.values.length;
    return SizedBox(
      width: 220,
      height: 6,
      child: Row(
        children: [
          for (var i = 0; i < n; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(radius.clamp(0, 3)),
                child: ColoredBox(
                  color: track.withValues(alpha: 0.35),
                  child: FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: (progress * n - i).clamp(0.0, 1.0),
                    child: ColoredBox(color: themeFor(Genre.values[i]).colors.accent, child: const SizedBox.expand()),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
