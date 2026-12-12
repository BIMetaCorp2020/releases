import 'dart:io';
import 'dart:math';

import 'package:beatdown/audio/audio_engine.dart';
import 'package:beatdown/data/genre_data.dart';
import 'package:beatdown/state/battle_controller.dart';
import 'package:beatdown/state/core_providers.dart';
import 'package:beatdown/state/game_state.dart';
import 'package:beatdown/state/leaderboard.dart';
import 'package:beatdown/theme/genre.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<ProviderContainer> container({Map<String, Object> saved = const {}, int seed = 1}) async {
  SharedPreferences.setMockInitialValues(saved);
  final prefs = await SharedPreferences.getInstance();
  final c = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      audioEngineProvider.overrideWithValue(SilentAudioEngine()),
      rngProvider.overrideWithValue(Random(seed)),
    ],
  );
  addTearDown(c.dispose);
  return c;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a finished battle updates both records, RP, history and the leaderboard order', () async {
    final c = await container(saved: {'beatdown.genre': 'rap'});
    final data = c.read(genreDataProvider);
    final game = c.read(gameProvider.notifier);
    final me = data.user.id;
    // Hex Mason starts just below the user on the all-time board.
    const rival = 'rap_c08';
    final before = c.read(gameProvider);
    int rankOf(String id) =>
        rankStandings(c.read(gameProvider).standings, Period.allTime).firstWhere((e) => e.id == id).rank;
    expect(rankOf(me), lessThan(rankOf(rival)));

    final sum = game.recordMatch(BattleSetup(aId: me, bId: rival, trackId: 'rap_01'), winsA: 1, winsB: 2);
    final after = c.read(gameProvider);
    expect(sum.winnerId, rival);
    expect(after.standing(rival).wins, before.standing(rival).wins + 1);
    expect(after.standing(rival).rp, before.standing(rival).rp + sum.gain);
    expect(after.standing(rival).streak, 1);
    expect(after.standing(me).losses, before.standing(me).losses + 1);
    expect(after.standing(me).rp, before.standing(me).rp - sum.loss);
    expect(after.standing(me).streak, -1);
    expect(after.history.single.won, isFalse);
    expect(after.history.single.roundsFor, 1);
    expect(after.history.single.rpDelta, -sum.loss);
    expect(after.trackPlays['rap_01'], 1);

    // Keep losing until the rival overtakes: the board must re-sort.
    for (var i = 0; i < 6; i++) {
      game.recordMatch(BattleSetup(aId: me, bId: rival, trackId: 'rap_01'), winsA: 0, winsB: 2);
    }
    expect(rankOf(rival), lessThan(rankOf(me)));
  });

  test('genre, stats, history and tournament progress survive a restart', () async {
    final c1 = await container();
    c1.read(genreProvider.notifier).select(Genre.rock);
    final game = c1.read(gameProvider.notifier);
    final data = c1.read(genreDataProvider);
    game.recordMatch(BattleSetup(aId: data.user.id, bId: 'rock_c05', trackId: 'rock_02'), winsA: 2, winsB: 0);
    game.awardCallBonus();
    game.toggleJoin('rock_t1');
    game.strikeTrack('rock_t1', c1.read(gameProvider.notifier).bracketFor('rock_t1').vetoPool.first);
    game.hostTournament(
      name: 'Garage Night',
      format: TournamentFormat.crew,
      size: 8,
      starts: 'Tonight',
      prize: '1000 RP',
    );
    game.setFormat(2);
    final saved = c1.read(gameProvider);
    final prefs = c1.read(sharedPreferencesProvider);

    // "Restart": a fresh container over the same stored values.
    final c2 = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        audioEngineProvider.overrideWithValue(SilentAudioEngine()),
      ],
    );
    addTearDown(c2.dispose);
    expect(c2.read(genreProvider), Genre.rock);
    final loaded = c2.read(gameProvider);
    final me = data.user.id;
    expect(loaded.standing(me).wins, saved.standing(me).wins);
    expect(loaded.standing(me).rp, saved.standing(me).rp);
    expect(loaded.standing(me).rp, greaterThan(1480 + callItBonus));
    expect(loaded.history, hasLength(1));
    expect(loaded.history.single.opponentId, 'rock_c05');
    expect(loaded.joined, contains('rock_t1'));
    expect(loaded.brackets['rock_t1']!.userStrike, isNotNull);
    expect(loaded.brackets['rock_t1']!.vetoDone, isTrue);
    expect(loaded.hosted.single.name, 'Garage Night');
    expect(loaded.joined, contains(loaded.hosted.single.id));
    expect(loaded.formatIndex, 2);
  });

  test('each genre keeps its own progress, and reset clears them all', () async {
    final c = await container(saved: {'beatdown.genre': 'rap'});
    c.read(gameProvider.notifier).awardCallBonus();
    expect(c.read(gameProvider).standing('rap_user').rp, 1480 + callItBonus);
    c.read(genreProvider.notifier).select(Genre.edm);
    expect(c.read(gameProvider).standing('edm_user').rp, 1480);
    c.read(genreProvider.notifier).select(Genre.rap);
    expect(c.read(gameProvider).standing('rap_user').rp, 1480 + callItBonus);
    c.read(gameProvider.notifier).resetAll();
    expect(c.read(gameProvider).standing('rap_user').rp, 1480);
    expect(c.read(genreProvider), Genre.rap);
  });

  test('winning bracket matches advances the user to the title', () async {
    final c = await container(saved: {'beatdown.genre': 'edm'});
    final game = c.read(gameProvider.notifier);
    final me = c.read(genreDataProvider).user.id;
    const tid = 'edm_t1';
    game.toggleJoin(tid);
    expect(game.bracketFor(tid).rounds[0][0].done, isTrue, reason: 'first quarter is already decided');

    String? champion;
    for (var round = 0; round < 3; round++) {
      final b = game.bracketFor(tid);
      final slot = b.pendingMatchOf(me)!;
      expect(slot.$1, round);
      final m = b.rounds[slot.$1][slot.$2];
      expect(m.ready, isTrue, reason: 'the rest of the previous round is played out');
      final sum = game.recordMatch(
        BattleSetup(
          aId: m.a!,
          bId: m.b!,
          trackId: 'edm_01',
          tournamentId: tid,
          bracketRound: slot.$1,
          bracketMatch: slot.$2,
        ),
        winsA: m.a == me ? 2 : 0,
        winsB: m.a == me ? 0 : 2,
      );
      expect(sum.winnerId, me);
      champion = sum.championId;
    }
    expect(champion, me);
    expect(game.bracketFor(tid).champion, me);
    expect(c.read(gameProvider).history, hasLength(3));
  });

  test('simulated matches are weighted by skill and can finish a bracket', () async {
    final c = await container(saved: {'beatdown.genre': 'rnb'});
    final game = c.read(gameProvider.notifier);
    while (game.simulateNext('rnb_t2') != null) {}
    final b = game.bracketFor('rnb_t2');
    expect(b.complete, isTrue);
    expect(c.read(genreDataProvider).rivals.map((r) => r.id), contains(b.champion));
    game.resetBracket('rnb_t2');
    expect(game.bracketFor('rnb_t2').complete, isFalse);
  });

  test('battle flow: two turns, vote, best of three, result recorded once', () async {
    final c = await container(saved: {'beatdown.genre': 'rap'}, seed: 5);
    final audio = c.read(audioEngineProvider) as SilentAudioEngine;
    final battle = c.read(battleProvider.notifier);
    battle.start(const BattleSetup(aId: 'rap_user', bId: 'rap_c11', trackId: 'rap_03'));
    expect(audio.log.last, 'play assets/audio/rap_03.wav');
    expect(c.read(battleProvider)!.secondsLeft, 60);

    var guard = 0;
    while (!c.read(battleProvider)!.matchOver) {
      expect(++guard, lessThan(4));
      battle.react(0);
      battle.pass();
      expect(c.read(battleProvider)!.performer, 1);
      expect(c.read(battleProvider)!.secondsLeft, 60, reason: 'timer resets on the hand-over');
      battle.pass();
      expect(c.read(battleProvider)!.phase, BattlePhase.voting);
      battle.reveal(vote: 0);
      expect(c.read(battleProvider)!.phase, BattlePhase.revealed);
      if (!c.read(battleProvider)!.matchOver) battle.nextRound();
    }
    final s = c.read(battleProvider)!;
    expect(s.winsA + s.winsB, inInclusiveRange(2, 3));
    expect(c.read(gameProvider).history, hasLength(1));
    battle.end();
    expect(c.read(battleProvider), isNull);
    expect(audio.log.last, 'stop');
  });

  test('every track has a generated loop on disk', () {
    for (final g in Genre.values) {
      for (final t in dataFor(g).tracks) {
        expect(File(t.asset).existsSync(), isTrue, reason: t.asset);
      }
    }
  });
}
