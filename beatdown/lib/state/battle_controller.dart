import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/genre_data.dart';
import 'battle_engine.dart';
import 'core_providers.dart';
import 'game_state.dart';

enum BattlePhase { performing, voting, revealed }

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

  void start(BattleSetup setup) {
    state = BattleState(setup: setup);
    ref.read(audioProvider.notifier).play(_data.track(setup.trackId));
    _startTimer();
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
    // The crowd reacts on its own, more for stronger performers.
    final reactions = [...s.reactions];
    var crowd = 0;
    for (var i = 0; i < reactions.length; i++) {
      final n = rng.nextDouble() < skill / 110 ? rng.nextInt(4) : 0;
      reactions[i] += n;
      crowd += n;
    }
    final hype = (s.hype * 0.94 + crowd * 0.012 + (skill - 60) / 2500).clamp(0.0, 1.0);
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
    state = s.copyWith(reactions: reactions, hype: (s.hype + 0.07).clamp(0.0, 1.0));
  }

  /// Hands the stage over; after both have performed the round is scored.
  void pass() {
    final s = state;
    if (s == null || s.phase != BattlePhase.performing) return;
    if (s.performer == 0) {
      state = s.copyWith(performer: 1, secondsLeft: turnSeconds, hype: s.hype * 0.6);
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
    if (vote != null && vote == score.winner) game.awardCallBonus();
    MatchSummary? summary;
    if (isMatchOver(winsA, winsB)) summary = game.recordMatch(s.setup, winsA: winsA, winsB: winsB);
    state = s.copyWith(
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
      clearRound: true,
    );
    final audio = ref.read(audioProvider.notifier);
    audio.play(_data.track(s.setup.trackId));
    _startTimer();
  }

  /// Leaves the arena and stops the music.
  void end() {
    _timer?.cancel();
    ref.read(audioProvider.notifier).stop();
    state = null;
  }
}

final battleProvider = NotifierProvider<BattleController, BattleState?>(BattleController.new);
