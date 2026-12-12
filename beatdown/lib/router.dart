import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'screens/battle_arena_screen.dart';
import 'screens/beat_vault_screen.dart';
import 'screens/bracket_screen.dart';
import 'screens/genre_select_screen.dart';
import 'screens/leaderboard_screen.dart';
import 'screens/lobby_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/round_results_screen.dart';
import 'screens/tab_shell.dart';
import 'screens/tournament_hq_screen.dart';
import 'state/core_providers.dart';

final _rootKey = GlobalKey<NavigatorState>(debugLabel: 'root');

CustomTransitionPage<void> _fade(GoRouterState state, Widget child) => CustomTransitionPage<void>(
  key: state.pageKey,
  child: child,
  transitionDuration: const Duration(milliseconds: 280),
  transitionsBuilder: (context, animation, _, child) => FadeTransition(
    opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
    child: ScaleTransition(
      scale: Tween(begin: 1.04, end: 1.0).animate(CurvedAnimation(parent: animation, curve: Curves.easeOutCubic)),
      child: child,
    ),
  ),
);

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier<int>(0);
  ref.listen(genreProvider.select((g) => g == null), (_, _) => refresh.value++);
  ref.onDispose(refresh.dispose);

  return GoRouter(
    navigatorKey: _rootKey,
    initialLocation: '/lobby',
    refreshListenable: refresh,
    redirect: (context, state) {
      final picked = ref.read(genreProvider) != null;
      final atPicker = state.matchedLocation == '/pick';
      if (!picked) return atPicker ? null : '/pick';
      if (atPicker) return '/lobby';
      return null;
    },
    routes: [
      GoRoute(path: '/pick', pageBuilder: (c, s) => _fade(s, const GenreSelectScreen())),
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => TabShell(shell: shell),
        branches: [
          StatefulShellBranch(
            routes: [GoRoute(path: '/lobby', builder: (c, s) => const LobbyScreen())],
          ),
          StatefulShellBranch(
            routes: [GoRoute(path: '/beats', builder: (c, s) => const BeatVaultScreen())],
          ),
          StatefulShellBranch(
            routes: [GoRoute(path: '/ranks', builder: (c, s) => const LeaderboardScreen())],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/cups',
                builder: (c, s) => const TournamentHqScreen(),
                routes: [
                  GoRoute(
                    path: 'bracket/:id',
                    parentNavigatorKey: _rootKey,
                    builder: (c, s) => BracketScreen(tournamentId: s.pathParameters['id']!),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [GoRoute(path: '/me', builder: (c, s) => const ProfileScreen())],
          ),
        ],
      ),
      GoRoute(path: '/arena', pageBuilder: (c, s) => _fade(s, const BattleArenaScreen())),
      GoRoute(path: '/results', pageBuilder: (c, s) => _fade(s, const RoundResultsScreen())),
    ],
  );
});
