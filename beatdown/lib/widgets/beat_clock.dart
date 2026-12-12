import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../state/core_providers.dart';
import '../theme/genre_theme.dart';

/// Provides a 0..1 animation that restarts on every beat, so decorations can
/// pulse in time with the music. It follows the playing track's BPM and falls
/// back to the genre's own tempo. It only runs for genres whose motion
/// `pulses`; otherwise it rests at 0.
class BeatClock extends ConsumerStatefulWidget {
  const BeatClock({super.key, required this.child});
  final Widget child;

  static Animation<double> of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_BeatScope>()?.beat ?? kAlwaysDismissedAnimation;

  @override
  ConsumerState<BeatClock> createState() => _BeatClockState();
}

class _BeatClockState extends ConsumerState<BeatClock> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this);
  double? _bpm;

  void _sync(bool pulses, double bpm) {
    if (!pulses) {
      if (_controller.isAnimating || _controller.value != 0) {
        _controller
          ..stop()
          ..value = 0;
      }
      _bpm = null;
      return;
    }
    if (_bpm == bpm && _controller.isAnimating) return;
    _bpm = bpm;
    _controller
      ..duration = Duration(microseconds: (60e6 / bpm).round())
      ..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = GenreTheme.of(context);
    final audio = ref.watch(audioProvider);
    final bpm = audio.playing && audio.bpm != null ? audio.bpm!.toDouble() : theme.pulseBpm;
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    _sync(theme.motion.pulses && !reduce, bpm);
    return _BeatScope(beat: _controller, child: widget.child);
  }
}

class _BeatScope extends InheritedWidget {
  const _BeatScope({required this.beat, required super.child});
  final Animation<double> beat;

  @override
  bool updateShouldNotify(_BeatScope old) => old.beat != beat;
}
