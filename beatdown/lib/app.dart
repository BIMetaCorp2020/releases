import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'router.dart';
import 'state/battle_controller.dart';
import 'state/core_providers.dart';
import 'theme/themes.dart';
import 'widgets/beat_clock.dart';
import 'widgets/fx.dart';
import 'widgets/genre_switcher.dart';
import 'widgets/intro_splash.dart';
import 'widgets/tap_fx.dart';

class BeatdownApp extends ConsumerStatefulWidget {
  const BeatdownApp({super.key});

  @override
  ConsumerState<BeatdownApp> createState() => _BeatdownAppState();
}

class _BeatdownAppState extends ConsumerState<BeatdownApp> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onStateChange: _onLifecycle);
  }

  void _onLifecycle(AppLifecycleState s) {
    final audio = ref.read(audioProvider.notifier);
    if (s == AppLifecycleState.paused || s == AppLifecycleState.hidden) {
      // Never keep playing in the background.
      audio.stop();
    } else if (s == AppLifecycleState.resumed) {
      // Coming back mid-turn: bring the loop back.
      final battle = ref.read(battleProvider);
      if (battle != null && battle.phase == BattlePhase.performing && !ref.read(audioProvider).playing) {
        audio.play(ref.read(genreDataProvider).track(battle.setup.trackId));
      }
    }
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final genre = ref.watch(activeGenreProvider);
    final theme = themeFor(genre);
    return MaterialApp.router(
      title: 'Beatdown',
      debugShowCheckedModeBanner: false,
      routerConfig: ref.watch(routerProvider),
      theme: themeDataFor(genre),
      // The whole app cross-fades between genres.
      themeAnimationDuration: const Duration(milliseconds: 520),
      themeAnimationCurve: theme.motion.curve,
      builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: MediaQuery.withClampedTextScaling(
          // Dynamic Type is honoured up to the "large" accessibility range.
          maxScaleFactor: 1.35,
          child: IntroSplash(
            enabled: ref.read(introEnabledProvider),
            child: BeatClock(
              child: TapBurstLayer(
                child: GenreSwapFlash(child: ImpactShake(child: child!)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
