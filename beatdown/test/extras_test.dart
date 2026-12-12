import 'dart:math';

import 'package:beatdown/audio/audio_engine.dart';
import 'package:beatdown/audio/verse_recorder.dart';
import 'package:beatdown/data/extras_data.dart';
import 'package:beatdown/data/genre_data.dart';
import 'package:beatdown/state/battle_controller.dart';
import 'package:beatdown/state/core_providers.dart';
import 'package:beatdown/state/extras.dart';
import 'package:beatdown/state/game_state.dart';
import 'package:beatdown/state/leaderboard.dart';
import 'package:beatdown/theme/themes.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

DateTime _now = DateTime(2026, 3, 10, 12);
final _recorder = FakeVerseRecorder();

Future<ProviderContainer> container({
  Genre genre = Genre.rap,
  int seed = 1,
  Map<String, Object> saved = const {},
}) async {
  SharedPreferences.setMockInitialValues({'beatdown.genre': genre.name, ...saved});
  final prefs = await SharedPreferences.getInstance();
  final c = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      audioEngineProvider.overrideWithValue(SilentAudioEngine()),
      rngProvider.overrideWithValue(Random(seed)),
      clockProvider.overrideWithValue(() => _now),
      verseRecorderProvider.overrideWithValue(_recorder),
    ],
  );
  addTearDown(c.dispose);
  return c;
}

/// Plays a whole match, voting for side A every round.
void playOut(ProviderContainer c, {int tapsPerTurn = 0}) {
  final ctl = c.read(battleProvider.notifier);
  while (c.read(battleProvider)!.summary == null) {
    for (var i = 0; i < tapsPerTurn; i++) {
      ctl.beatTap(0.02);
    }
    ctl.pass();
    ctl.pass();
    ctl.reveal(vote: 0);
    if (c.read(battleProvider)!.summary == null) ctl.nextRound();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => _now = DateTime(2026, 3, 10, 12));

  test('beat taps are graded by how close they land', () {
    expect(gradeBeat(0), BeatGrade.perfect);
    expect(gradeBeat(0.12), BeatGrade.perfect);
    expect(gradeBeat(0.2), BeatGrade.good);
    expect(gradeBeat(0.3), BeatGrade.miss);
    expect(gradeBeat(0.5), BeatGrade.miss);
  });

  test('on-beat taps build a combo and lift the crowd; a miss breaks the run', () async {
    final c = await container();
    final data = c.read(genreDataProvider);
    final ctl = c.read(battleProvider.notifier);
    ctl.start(BattleSetup(aId: data.user.id, bId: data.rivals.first.id, trackId: data.tracks.first.id));
    final before = c.read(battleProvider)!.hype;
    ctl.beatTap(0.01);
    ctl.beatTap(0.05);
    ctl.beatTap(0.2);
    var s = c.read(battleProvider)!;
    expect(s.combo, 3);
    expect(s.hype, greaterThan(before));
    expect(s.timing(0), closeTo(5 / 6, 1e-9));
    final high = s.hype;
    ctl.beatTap(0.45);
    s = c.read(battleProvider)!;
    expect(s.combo, 0);
    expect(s.bestCombo[0], 3);
    expect(s.hype, lessThan(high));

    // The rival's turn is not the user's to tap.
    ctl.pass();
    ctl.beatTap(0);
    expect(c.read(battleProvider)!.beatTaps[1], 0);
    ctl.end();
  });

  test('pass-the-phone: both sides tap, and nothing is ranked', () async {
    final c = await container();
    final data = c.read(genreDataProvider);
    final before = c.read(gameProvider).standing(data.user.id);
    final ctl = c.read(battleProvider.notifier);
    ctl.start(BattleSetup(aId: data.user.id, bId: GenreData.guestId, trackId: data.tracks.first.id, local: true));
    ctl.pass();
    ctl.beatTap(0);
    expect(c.read(battleProvider)!.beatTaps[1], 1, reason: 'player 2 gets the pad too');
    playOut(c);
    final s = c.read(battleProvider)!;
    expect(s.summary!.gain, 0);
    expect(data.competitor(GenreData.guestId).name, 'Player 2');
    final after = c.read(gameProvider);
    expect(after.history, isEmpty);
    expect(after.standing(data.user.id).rp, before.rp);
    expect(after.standing(data.user.id).wins, before.wins);
    ctl.end();
  });

  test('winning on the daily track pays the bonus once a day', () async {
    var cleared = false;
    for (var seed = 1; seed <= 12 && !cleared; seed++) {
      final c = await container(seed: seed);
      final data = c.read(genreDataProvider);
      final track = data.tracks[dailyTrackIndex(Genre.rap, dayNumber(_now), data.tracks.length)];
      final weakest = data.rivals.reduce((a, b) => a.skillAvg <= b.skillAvg ? a : b);
      final ctl = c.read(battleProvider.notifier);
      final setup = BattleSetup(aId: data.user.id, bId: weakest.id, trackId: track.id);
      ctl.start(setup);
      playOut(c, tapsPerTurn: 30);
      final first = c.read(battleProvider)!;
      if (first.summary!.winnerId != data.user.id) {
        expect(first.dailyBonus, isFalse);
        ctl.end();
        continue;
      }
      cleared = true;
      expect(first.dailyBonus, isTrue);
      expect(c.read(extrasProvider).dailyDoneFor(Genre.rap, dayNumber(_now)), isTrue);

      // Same day, same track: no second bonus.
      ctl.start(setup);
      playOut(c, tapsPerTurn: 30);
      expect(c.read(battleProvider)!.dailyBonus, isFalse);

      // Tomorrow it is open again.
      _now = _now.add(const Duration(days: 1));
      expect(c.read(extrasProvider).dailyDoneFor(Genre.rap, dayNumber(_now)), isFalse);
      ctl.end();
    }
    expect(cleared, isTrue, reason: 'the user should beat the weakest rival within a dozen tries');
  });

  test('daily streak counts consecutive days and resets after a gap', () async {
    final c = await container();
    final ctl = c.read(extrasProvider.notifier);
    ctl.checkIn();
    ctl.checkIn();
    expect(c.read(extrasProvider).streak, 1);
    _now = _now.add(const Duration(days: 1));
    ctl.checkIn();
    expect(c.read(extrasProvider).streak, 2);
    _now = _now.add(const Duration(days: 3));
    ctl.checkIn();
    expect(c.read(extrasProvider).streak, 1);
    expect(c.read(extrasProvider).bestStreak, 2);
  });

  test('settings and blocks survive a restart', () async {
    final c1 = await container();
    final ctl = c1.read(extrasProvider.notifier);
    ctl.update((e) => e.copyWith(musicVolume: 0.4, haptics: false, recordVerses: true, title: 't_first'));
    ctl.block('rap_c03');
    ctl.report('rap_c03');
    final prefs = c1.read(sharedPreferencesProvider);
    final c2 = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        audioEngineProvider.overrideWithValue(SilentAudioEngine()),
      ],
    );
    addTearDown(c2.dispose);
    final e = c2.read(extrasProvider);
    expect(e.musicVolume, 0.4);
    expect(e.haptics, isFalse);
    expect(e.recordVerses, isTrue);
    expect(e.title, 't_first');
    expect(e.blocked, {'rap_c03'});
    expect(e.reported, {'rap_c03'});
    c2.read(extrasProvider.notifier).block('rap_c03');
    expect(c2.read(extrasProvider).blocked, isEmpty);
  });

  test('recording is off by default and captures the player turn when on', () async {
    final c = await container();
    final data = c.read(genreDataProvider);
    final ctl = c.read(battleProvider.notifier);
    final setup = BattleSetup(aId: data.user.id, bId: data.rivals.first.id, trackId: data.tracks.first.id);
    _recorder.log.clear();
    ctl.start(setup);
    await pumpEventQueue();
    expect(_recorder.log, isEmpty);
    ctl.end();

    c.read(extrasProvider.notifier).update((e) => e.copyWith(recordVerses: true));
    ctl.start(setup);
    await pumpEventQueue();
    expect(c.read(battleProvider)!.recording, isTrue);
    ctl.pass();
    await pumpEventQueue();
    final s = c.read(battleProvider)!;
    expect(s.takes[0], endsWith('verse_r1_p0.m4a'));
    expect(s.recording, isFalse, reason: 'the rival turn is not recorded');
    expect(_recorder.log, ['start verse_r1_p0', 'stop verse_r1_p0']);
    ctl.end();
  });

  test('unlocks open with wins, tier, cups and streaks', () {
    for (final g in Genre.values) {
      final home = themeFor(g).decor.tapStyle;
      final all = unlockablesFor(home);
      expect(all.map((u) => u.id).toSet(), hasLength(all.length), reason: 'ids are unique');
      const fresh = UnlockStats(wins: 0, battles: 0, tier: Tier.silver, cups: 0, dayStreak: 1);
      expect(all.where((u) => u.unlocked(fresh)).map((u) => u.id), ['t_new', home.name]);
      const veteran = UnlockStats(wins: 9, battles: 12, tier: Tier.gold, cups: 1, dayStreak: 7);
      expect(all.every((u) => u.unlocked(veteran)), isTrue);
      const mid = UnlockStats(wins: 5, battles: 8, tier: Tier.silver, cups: 0, dayStreak: 3);
      final open = all.where((u) => u.unlocked(mid)).map((u) => u.id).toSet();
      expect(open, containsAll(['t_first', 't_run', 't_regular']));
      expect(open, isNot(contains('t_gold')));
      expect(all.where((u) => u.kind == UnlockKind.tap && u.unlocked(mid)), hasLength(3));
    }
  });

  test('sample online data points at real competitors, tracks and cups', () {
    for (final g in Genre.values) {
      final data = dataFor(g);
      final ids = data.competitors.map((c) => c.id).toSet();
      final tracks = data.tracks.map((t) => t.id).toSet();
      final inbox = sampleInbox(data, themeFor(g).vocab);
      expect(inbox.map((i) => i.id).toSet(), hasLength(inbox.length));
      for (final i in inbox) {
        if (i.fromId != null) expect(ids, contains(i.fromId));
        if (i.trackId != null) expect(tracks, contains(i.trackId));
        if (i.kind == InboxKind.callOut) expect(i.fromId != null && i.trackId != null, isTrue);
        if (i.tournamentId != null) expect(data.tournaments.map((t) => t.id), contains(i.tournamentId));
      }
      for (final cup in sampleCommunityCups(data)) {
        expect(ids, contains(cup.hostId));
        expect(cup.filled, lessThan(cup.size));
      }
      final rival = rivalFor(data);
      expect(rival.isUser, isFalse);
      expect(rivalLines[g], isNotNull);
    }
  });
}
