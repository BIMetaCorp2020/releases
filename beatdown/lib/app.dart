import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'router.dart';
import 'state/battle_controller.dart';
import 'state/core_providers.dart';
import 'state/extras.dart';
import 'state/game_state.dart';
import 'state/leaderboard.dart';
import 'state/widget_bridge.dart';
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
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _pushWidget(ref.read(gameProvider));
    });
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

  void _pushWidget(GameState game) {
    final data = ref.read(genreDataProvider);
    final me = game.standing(data.user.id);
    final rank = rankStandings(game.standings, Period.allTime).firstWhere((r) => r.id == data.user.id).rank;
    pushWidgetData(
      genre: data.genre.label,
      rank: rank,
      rp: me.rp,
      tier: Tier.forRp(me.rp).label,
      streak: ref.read(extrasProvider).streak,
      record: me.record,
    );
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
    final reduceMotion = ref.watch(extrasProvider.select((e) => e.reduceMotion));
    final tapName = ref.watch(extrasProvider.select((e) => e.tapStyle));
    final tapStyle = TapStyle.values.where((s) => s.name == tapName).firstOrNull;
    // Keep the home screen widget's numbers current.
    ref.listen(gameProvider, (_, game) => _pushWidget(game));
    ref.listen(extrasProvider.select((e) => e.streak), (_, _) => _pushWidget(ref.read(gameProvider)));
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
        child: MediaQuery(
          // The in-app Reduce motion switch behaves like the system one.
          data: MediaQuery.of(context).copyWith(
            disableAnimations: reduceMotion || MediaQuery.of(context).disableAnimations,
            // Dynamic Type is honoured up to the "large" accessibility range.
            textScaler: MediaQuery.of(context).textScaler.clamp(maxScaleFactor: 1.35),
          ),
          child: IntroSplash(
            enabled: ref.read(introEnabledProvider),
            child: BeatClock(
              child: TapBurstLayer(
                style: tapStyle,
                child: GenreSwapFlash(child: ImpactShake(child: child!)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
