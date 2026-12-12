import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../theme/genre_theme.dart';

/// Bumped whenever a "big moment" should shake the screen.
final ValueNotifier<int> shakeSignal = ValueNotifier<int>(0);

/// Genre-flavoured haptics and impact effects.
abstract final class Fx {
  /// The player's haptics setting.
  static bool enabled = true;

  /// Feedback for an ordinary tap.
  static void tap(BuildContext context) {
    if (!enabled) return;
    switch (GenreTheme.of(context).haptics) {
      case HapticStyle.heavy:
      case HapticStyle.heavyShake:
        HapticFeedback.mediumImpact();
      case HapticStyle.light:
        HapticFeedback.selectionClick();
      case HapticStyle.rhythmic:
        HapticFeedback.lightImpact();
    }
  }

  /// Feedback for a big moment: a reaction, a round win, a champion.
  static void big(BuildContext context) {
    final theme = GenreTheme.of(context);
    if (theme.motion.shake > 0) shakeSignal.value++;
    if (!enabled) return;
    switch (theme.haptics) {
      case HapticStyle.heavy:
        HapticFeedback.heavyImpact();
      case HapticStyle.light:
        HapticFeedback.lightImpact();
      case HapticStyle.heavyShake:
        HapticFeedback.heavyImpact();
      case HapticStyle.rhythmic:
        // Three pulses on eighth notes of the genre tempo.
        final gap = Duration(milliseconds: (30000 / theme.pulseBpm).round());
        HapticFeedback.mediumImpact();
        Timer(gap, HapticFeedback.lightImpact);
        Timer(gap * 2, HapticFeedback.mediumImpact);
    }
  }
}

/// Shakes its child when [shakeSignal] fires, by the genre's shake amplitude.
class ImpactShake extends StatefulWidget {
  const ImpactShake({super.key, required this.child});
  final Widget child;

  @override
  State<ImpactShake> createState() => _ImpactShakeState();
}

class _ImpactShakeState extends State<ImpactShake> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 380));

  void _go() {
    if (mounted) _c.forward(from: 0);
  }

  @override
  void initState() {
    super.initState();
    shakeSignal.addListener(_go);
  }

  @override
  void dispose() {
    shakeSignal.removeListener(_go);
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final amp = GenreTheme.of(context).motion.shake;
    return AnimatedBuilder(
      animation: _c,
      child: widget.child,
      builder: (context, child) {
        if (!_c.isAnimating || amp == 0) return child!;
        final t = _c.value;
        final decay = (1 - t) * (1 - t);
        return Transform.translate(
          offset: Offset(math.sin(t * math.pi * 9) * amp * decay, math.cos(t * math.pi * 7) * amp * 0.5 * decay),
          child: child,
        );
      },
    );
  }
}
