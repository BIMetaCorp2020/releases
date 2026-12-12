import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../audio/verse_recorder.dart';
import '../data/genre_data.dart';
import 'battle_engine.dart';
import 'core_providers.dart';
import 'extras.dart';
import 'game_state.dart';

enum BattlePhase { performing, voting, revealed }

/// How close a tap on the beat pad landed.
enum BeatGrade { perfect, good, miss }

/// Grades a tap from its distance to the nearest beat, as a fraction of a
/// beat (0 = dead on, 0.5 = exactly between beats).
BeatGrade gradeBeat(double offset) =>
    offset <= 0.12 ? BeatGrade.perfect : (offset <= 0.26 ? BeatGrade.good : BeatGrade.miss);

@immutable
class BattleState {
  const BattleState({
    required this.setup,
    this.round = 1,
    this.performer = 0,
    this.secondsLeft = turnSeconds,
    this.hype = 0.2,
    this.reactions = const [0, 0, 0],
    this.winsA = 0,
    this.winsB = 0,
    this.phase = BattlePhase.performing,
    this.score,
    this.userVote,
    this.summary,
    this.hypeSums = const [0, 0],
    this.hypeTicks = const [0, 0],
    this.combo = 0,
    this.bestCombo = const [0, 0],
    this.beatTaps = const [0, 0],
    this.beatPoints = const [0, 0],
    this.lastGrade,
    this.gradeCount = 0,
    this.takes = const [null, null],
    this.recording = false,
    this.dailyBonus = false,
  });

  final BattleSetup setup;
  final int round;

  /// 0 = A has the stage, 1 = B.
  final int performer;
  final int secondsLeft;

  /// Crowd hype right now, 0..1.
  final double hype;
  final List<int> reactions;
  final int winsA;
  final int winsB;
  final BattlePhase phase;

  /// Result of the round just performed (set once both have gone).
  final RoundScore? score;
  final int? userVote;

  /// Set when the match has been decided and recorded.
  final MatchSummary? summary;
  final List<double> hypeSums;
  final List<int> hypeTicks;

  /// Beat pad: current run of on-beat taps, and per-side totals this round.
  final int combo;
  final List<int> bestCombo;
  final List<int> beatTaps;

  /// 2 per perfect, 1 per good.
  final List<int> beatPoints;
  final BeatGrade? lastGrade;

  /// Bumped on every graded tap so the same grade twice still animates.
  final int gradeCount;

  /// Recorded verse file per side for this round, if any.
  final List<String?> takes;
  final bool recording;

  /// The match just won also cleared today's daily challenge.
  final bool dailyBonus;

  /// Timing accuracy 0..1 for [side] this round, or null if they never tapped.
  double? timing(int side) => beatTaps[side] == 0 ? null : beatPoints[side] / (beatTaps[side] * 2);

  bool get warning => secondsLeft <= warningSeconds;
  int get segmentsDone => ((turnSeconds - secondsLeft) * turnSegments / turnSeconds).floor().clamp(0, turnSegments);
  bool get matchOver => summary != null;
  bool get calledIt => phase == BattlePhase.revealed && userVote != null && userVote == score?.winner;

  BattleState copyWith({
    int? round,
    int? performer,
    int? secondsLeft,
    double? hype,
    List<int>? reactions,
    int? winsA,
    int? winsB,
    BattlePhase? phase,
    RoundScore? score,
    int? userVote,
    MatchSummary? summary,
    List<double>? hypeSums,
    List<int>? hypeTicks,
    int? combo,
    List<int>? bestCombo,
    List<int>? beatTaps,
    List<int>? beatPoints,
    BeatGrade? lastGrade,
    int? gradeCount,
    List<String?>? takes,
    bool? recording,
    bool? dailyBonus,
    bool clearRound = false,
  }) => BattleState(
    setup: setup,
    round: round ?? this.round,
    performer: performer ?? this.performer,
    secondsLeft: secondsLeft ?? this.secondsLeft,
    hype: hype ?? this.hype,
    reactions: reactions ?? this.reactions,
    winsA: winsA ?? this.winsA,
    winsB: winsB ?? this.winsB,
    phase: phase ?? this.phase,
    score: clearRound ? null : (score ?? this.score),
    userVote: clearRound ? null : (userVote ?? this.userVote),
    summary: summary ?? this.summary,
    hypeSums: hypeSums ?? this.hypeSums,
    hypeTicks: hypeTicks ?? this.hypeTicks,
    combo: combo ?? this.combo,
    bestCombo: bestCombo ?? this.bestCombo,
    beatTaps: beatTaps ?? this.beatTaps,
    beatPoints: beatPoints ?? this.beatPoints,
    lastGrade: clearRound ? null : (lastGrade ?? this.lastGrade),
    gradeCount: gradeCount ?? this.gradeCount,
    takes: takes ?? this.takes,
    recording: recording ?? this.recording,
    dailyBonus: dailyBonus ?? this.dailyBonus,
  );
}

/// Runs the live battle: the countdown, crowd, turn passing, round scoring
/// and handing the final result to [GameController].
class BattleController extends Notifier<BattleState?> {
  Timer? _timer;

  @override
  BattleState? build() {
    // A genre change ends any battle in progress.
    ref.watch(activeGenreProvider);
    ref.onDispose(() => _timer?.cancel());
    return null;
  }

  GenreData get _data => ref.read(genreDataProvider);

  /// True when the side on stage is a person holding this phone.
  bool isHuman(BattleSetup setup, int performer) =>
      setup.local || (performer == 0 ? setup.aId : setup.bId) == _data.user.id;

  void start(BattleSetup setup) {
    state = BattleState(setup: setup);
    ref.read(audioProvider.notifier).play(_data.track(setup.trackId));
    _startTimer();
    _turnStarted();
  }

  /// Starts a take when a person steps up and recording is switched on.
  Future<void> _turnStarted() async {
    final s = state;
    if (s == null || !ref.read(extrasProvider).recordVerses || !isHuman(s.setup, s.performer)) return;
    final ok = await ref.read(verseRecorderProvider).start('verse_r${s.round}_p${s.performer}');
    final now = state;
    if (ok && now != null && now.phase == BattlePhase.performing) state = now.copyWith(recording: true);
  }

  Future<void> _turnEnded(int round, int performer) async {
    final path = await ref.read(verseRecorderProvider).stop();
    final now = state;
    if (now == null) return;
    if (path == null) {
      if (now.recording) state = now.copyWith(recording: false);
      return;
    }
    final takes = [...now.takes];
    if (now.round == round) takes[performer] = path;
    state = now.copyWith(takes: takes, recording: false);
    // Recording switches the session to play-and-record; go back to playback.
    await ref.read(audioEngineProvider).restorePlaybackSession();
  }

  /// A tap on the beat pad, [offset] beats away from the nearest beat.
  void beatTap(double offset) {
    final s = state;
    if (s == null || s.phase != BattlePhase.performing || !isHuman(s.setup, s.performer)) return;
    final grade = gradeBeat(offset);
    final p = s.performer;
    final taps = [...s.beatTaps], points = [...s.beatPoints], best = [...s.bestCombo];
    taps[p] += 1;
    points[p] += grade == BeatGrade.perfect ? 2 : (grade == BeatGrade.good ? 1 : 0);
    final combo = grade == BeatGrade.miss ? 0 : s.combo + 1;
    if (combo > best[p]) best[p] = combo;
    // Staying on the beat is what moves the crowd; a long run moves it more.
    final lift = switch (grade) {
      BeatGrade.perfect => 0.035 + 0.004 * combo.clamp(0, 10),
      BeatGrade.good => 0.018,
      BeatGrade.miss => -0.03,
    };
    ref.read(sfxProvider)(switch (grade) {
      BeatGrade.perfect => Sfx.perfect,
      BeatGrade.good => Sfx.hit,
      BeatGrade.miss => Sfx.miss,
    });
    state = s.copyWith(
      beatTaps: taps,
      beatPoints: points,
      bestCombo: best,
      combo: combo,
      lastGrade: grade,
      gradeCount: s.gradeCount + 1,
      hype: (s.hype + lift).clamp(0.0, 1.0),
    );
  }

  /// Play back the take recorded for [side] this round.
  void playTake(int side) {
    final path = state?.takes[side];
    if (path != null) ref.read(audioEngineProvider).playFile(path);
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  void _tick() {
    final s = state;
    if (s == null || s.phase != BattlePhase.performing) return;
    final rng = ref.read(rngProvider);
    final skill = _data.competitor(s.performer == 0 ? s.setup.aId : s.setup.bId).skillAvg;
    if (s.secondsLeft - 1 <= warningSeconds && s.secondsLeft - 1 > 0) ref.read(sfxProvider)(Sfx.tick);
    // The crowd reacts on its own, more for stronger performers.
    final reactions = [...s.reactions];
    var crowd = 0;
    for (var i = 0; i < reactions.length; i++) {
      final n = rng.nextDouble() < skill / 110 ? rng.nextInt(4) : 0;
      reactions[i] += n;
      crowd += n;
    }
    // A person on stage has to earn the room on the beat pad; the crowd only
    // half-carries them.
    final human = isHuman(s.setup, s.performer);
    final hype = (s.hype * 0.94 + crowd * (human ? 0.006 : 0.012) + (human ? 0 : (skill - 60) / 2500)).clamp(0.0, 1.0);
    final sums = [...s.hypeSums], ticks = [...s.hypeTicks];
    sums[s.performer] += hype;
    ticks[s.performer] += 1;
    state = s.copyWith(
      secondsLeft: s.secondsLeft - 1,
      reactions: reactions,
      hype: hype,
      hypeSums: sums,
      hypeTicks: ticks,
    );
    if (s.secondsLeft - 1 <= 0) pass();
  }

  /// A crowd reaction from the user.
  void react(int index) {
    final s = state;
    if (s == null || s.phase != BattlePhase.performing) return;
    final reactions = [...s.reactions];
    reactions[index] += 1;
    ref.read(sfxProvider)(const [Sfx.horn, Sfx.crowd, Sfx.scratch][index % 3]);
    state = s.copyWith(reactions: reactions, hype: (s.hype + 0.07).clamp(0.0, 1.0));
  }

  /// Hands the stage over; after both have performed the round is scored.
  void pass() {
    final s = state;
    if (s == null || s.phase != BattlePhase.performing) return;
    _turnEnded(s.round, s.performer);
    if (s.performer == 0) {
      state = s.copyWith(performer: 1, secondsLeft: turnSeconds, hype: s.hype * 0.6, combo: 0);
      _turnStarted();
      return;
    }
    _timer?.cancel();
    double avg(int i) => s.hypeTicks[i] == 0 ? s.hype : s.hypeSums[i] / s.hypeTicks[i];
    final score = scoreRound(
      skillsA: _data.competitor(s.setup.aId).skills,
      skillsB: _data.competitor(s.setup.bId).skills,
      rng: ref.read(rngProvider),
      hypeA: avg(0),
      hypeB: avg(1),
    );
    ref.read(audioProvider.notifier).pause();
    state = s.copyWith(phase: BattlePhase.voting, score: score);
  }

  /// Casts the user's vote (or none) and reveals the round.
  void reveal({int? vote}) {
    final s = state;
    if (s == null || s.phase != BattlePhase.voting) return;
    final score = vote == null ? s.score! : applyUserVote(s.score!, vote);
    final winsA = s.winsA + (score.winner == 0 ? 1 : 0);
    final winsB = s.winsB + (score.winner == 1 ? 1 : 0);
    final game = ref.read(gameProvider.notifier);
    final setup = s.setup;
    // Pass-the-phone battles are for the room: nothing is ranked.
    if (!setup.local && vote != null && vote == score.winner) game.awardCallBonus();
    MatchSummary? summary;
    var daily = false;
    if (isMatchOver(winsA, winsB)) {
      final aWon = winsA > winsB;
      if (setup.local) {
        summary = MatchSummary(
          winnerId: aWon ? setup.aId : setup.bId,
          loserId: aWon ? setup.bId : setup.aId,
          gain: 0,
          loss: 0,
        );
      } else {
        summary = game.recordMatch(setup, winsA: winsA, winsB: winsB);
        final userId = _data.user.id;
        final extras = ref.read(extrasProvider);
        final today = dayNumber(ref.read(clockProvider)());
        final genre = ref.read(activeGenreProvider);
        final dailyTrack = _data.tracks[dailyTrackIndex(genre, today, _data.tracks.length)].id;
        if (summary.winnerId == userId && setup.trackId == dailyTrack && !extras.dailyDoneFor(genre, today)) {
          game.awardBonus(dailyBonusRp);
          ref.read(extrasProvider.notifier).markDailyDone(genre);
          daily = true;
        }
      }
      final userInIt = setup.local || setup.aId == _data.user.id || setup.bId == _data.user.id;
      final userLost = !setup.local && userInIt && summary.winnerId != _data.user.id;
      ref.read(sfxProvider)(userLost ? Sfx.lose : Sfx.win);
    } else {
      ref.read(sfxProvider)(Sfx.crowd);
    }
    state = s.copyWith(
      dailyBonus: daily,
      phase: BattlePhase.revealed,
      score: score,
      userVote: vote,
      winsA: winsA,
      winsB: winsB,
      summary: summary,
    );
  }

  /// Starts the next round (no-op once the match is over).
  void nextRound() {
    final s = state;
    if (s == null || s.phase != BattlePhase.revealed || s.matchOver) return;
    state = s.copyWith(
      round: s.round + 1,
      performer: 0,
      secondsLeft: turnSeconds,
      hype: 0.2,
      reactions: const [0, 0, 0],
      phase: BattlePhase.performing,
      hypeSums: const [0, 0],
      hypeTicks: const [0, 0],
      combo: 0,
      bestCombo: const [0, 0],
      beatTaps: const [0, 0],
      beatPoints: const [0, 0],
      takes: const [null, null],
      clearRound: true,
    );
    final audio = ref.read(audioProvider.notifier);
    audio.play(_data.track(s.setup.trackId));
    _startTimer();
    _turnStarted();
  }

  /// Leaves the arena and stops the music.
  void end() {
    _timer?.cancel();
    ref.read(verseRecorderProvider).stop();
    ref.read(audioProvider.notifier).stop();
    state = null;
  }
}

final battleProvider = NotifierProvider<BattleController, BattleState?>(BattleController.new);
