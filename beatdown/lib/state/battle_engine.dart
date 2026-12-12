/// Pure battle scoring. Results are random but weighted by each competitor's
/// skill stats, so the stronger side usually (not always) wins.
library;

import 'dart:math' as math;

const roundsToWin = 2;
const maxRounds = 3;
const turnSeconds = 60;
const turnSegments = 16;
const warningSeconds = 10;

class RoundScore {
  const RoundScore({required this.judgesA, required this.judgesB, required this.votePctA, required this.tieBreakA});

  /// Four judge scores per side, 1.0-10.0, in judging-category order.
  final List<double> judgesA;
  final List<double> judgesB;

  /// Crowd vote for A in percent (B gets the rest).
  final int votePctA;

  /// Who takes it if the totals are dead level.
  final bool tieBreakA;

  int get votePctB => 100 - votePctA;
  double get judgeTotalA => _round1(judgesA.fold(0.0, (a, b) => a + b));
  double get judgeTotalB => _round1(judgesB.fold(0.0, (a, b) => a + b));

  /// Judges (max 40) plus crowd points (vote% / 10, max 10).
  double get totalA => _round1(judgeTotalA + votePctA / 10);
  double get totalB => _round1(judgeTotalB + votePctB / 10);

  /// 0 if A took the round, 1 if B did.
  int get winner {
    if (totalA != totalB) return totalA > totalB ? 0 : 1;
    if (votePctA != 50) return votePctA > 50 ? 0 : 1;
    return tieBreakA ? 0 : 1;
  }

  RoundScore withVotePct(int pctA) =>
      RoundScore(judgesA: judgesA, judgesB: judgesB, votePctA: pctA, tieBreakA: tieBreakA);
}

double _round1(double v) => (v * 10).round() / 10;

double _gaussian(math.Random rng) {
  // Box-Muller.
  final u1 = 1 - rng.nextDouble();
  final u2 = rng.nextDouble();
  return math.sqrt(-2 * math.log(u1)) * math.cos(2 * math.pi * u2);
}

/// Probability that A beats B given average skill (0-100).
double winChance(double skillA, double skillB) {
  final a = math.pow(math.max(skillA, 1), 6).toDouble();
  final b = math.pow(math.max(skillB, 1), 6).toDouble();
  return a / (a + b);
}

/// Scores one round.
///
/// [hypeA]/[hypeB] (0..1) are how hard the crowd reacted during each turn and
/// nudge both the judges and the vote.
RoundScore scoreRound({
  required List<int> skillsA,
  required List<int> skillsB,
  required math.Random rng,
  double hypeA = 0,
  double hypeB = 0,
}) {
  assert(skillsA.length == skillsB.length);
  double judge(int skill, double hype) =>
      _round1((4.6 + skill * 0.045 + hype * 0.6 + _gaussian(rng) * 0.9).clamp(1.0, 10.0));

  final ja = [for (final s in skillsA) judge(s, hypeA)];
  final jb = [for (final s in skillsB) judge(s, hypeB)];
  final avgA = skillsA.reduce((a, b) => a + b) / skillsA.length;
  final avgB = skillsB.reduce((a, b) => a + b) / skillsB.length;
  // The crowd is swayed by skill a little less than the judges are.
  final ca = math.pow(math.max(avgA, 1), 4), cb = math.pow(math.max(avgB, 1), 4);
  final vote = ca / (ca + cb) + (hypeA - hypeB) * 0.12 + _gaussian(rng) * 0.08;
  return RoundScore(judgesA: ja, judgesB: jb, votePctA: (vote * 100).round().clamp(5, 95), tieBreakA: rng.nextBool());
}

/// Applies one extra fan vote (the user's) to the crowd split.
RoundScore applyUserVote(RoundScore score, int side) =>
    score.withVotePct((score.votePctA + (side == 0 ? 2 : -2)).clamp(5, 95));

/// A best-of-three is over once someone has two rounds or all three are played.
bool isMatchOver(int winsA, int winsB) => winsA >= roundsToWin || winsB >= roundsToWin || winsA + winsB >= maxRounds;

/// Picks a winner for a simulated match, weighted by skill.
bool simulateAWins(double skillA, double skillB, math.Random rng) => rng.nextDouble() < winChance(skillA, skillB);
