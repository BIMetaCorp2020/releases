import 'dart:math';

import 'package:beatdown/state/battle_engine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('scoreRound', () {
    test('totals are judges plus crowd points, and votes sum to 100', () {
      final rng = Random(1);
      for (var i = 0; i < 200; i++) {
        final s = scoreRound(skillsA: [80, 70, 75, 85], skillsB: [72, 78, 74, 70], rng: rng);
        expect(s.judgesA, hasLength(4));
        expect(s.judgesB, hasLength(4));
        for (final j in [...s.judgesA, ...s.judgesB]) {
          expect(j, inInclusiveRange(1.0, 10.0));
        }
        expect(s.votePctA + s.votePctB, 100);
        expect(s.votePctA, inInclusiveRange(5, 95));
        expect(s.totalA, closeTo(s.judgesA.reduce((a, b) => a + b) + s.votePctA / 10, 0.11));
        expect(s.totalB, closeTo(s.judgesB.reduce((a, b) => a + b) + s.votePctB / 10, 0.11));
      }
    });

    test('winner is the side with the higher total', () {
      const a = RoundScore(judgesA: [9, 9, 9, 9], judgesB: [6, 6, 6, 6], votePctA: 60, tieBreakA: false);
      expect(a.winner, 0);
      const b = RoundScore(judgesA: [6, 6, 6, 6], judgesB: [9, 9, 9, 9], votePctA: 60, tieBreakA: true);
      expect(b.winner, 1);
    });

    test('dead-level totals fall back to the crowd, then the tie-break', () {
      // Judges 30.0 v 32.0, crowd 60/40 -> 36.0 v 36.0.
      const crowd = RoundScore(judgesA: [7.5, 7.5, 7.5, 7.5], judgesB: [8, 8, 8, 8], votePctA: 60, tieBreakA: false);
      expect(crowd.totalA, crowd.totalB);
      expect(crowd.winner, 0);
      const coinA = RoundScore(judgesA: [8, 8, 8, 8], judgesB: [8, 8, 8, 8], votePctA: 50, tieBreakA: true);
      const coinB = RoundScore(judgesA: [8, 8, 8, 8], judgesB: [8, 8, 8, 8], votePctA: 50, tieBreakA: false);
      expect(coinA.winner, 0);
      expect(coinB.winner, 1);
    });

    test('results are weighted by skill: the stronger side wins most rounds, not all', () {
      final rng = Random(7);
      var strongWins = 0;
      const n = 2000;
      for (var i = 0; i < n; i++) {
        final s = scoreRound(skillsA: [88, 88, 88, 88], skillsB: [72, 72, 72, 72], rng: rng);
        if (s.winner == 0) strongWins++;
      }
      expect(strongWins / n, greaterThan(0.8));
      expect(strongWins, lessThan(n), reason: 'upsets must be possible');
    });

    test('evenly matched sides split rounds roughly evenly', () {
      final rng = Random(11);
      var aWins = 0;
      const n = 2000;
      for (var i = 0; i < n; i++) {
        if (scoreRound(skillsA: [80, 80, 80, 80], skillsB: [80, 80, 80, 80], rng: rng).winner == 0) aWins++;
      }
      expect(aWins / n, inInclusiveRange(0.44, 0.56));
    });

    test('crowd hype helps the side that got it', () {
      double avgTotalA(double hype) {
        final rng = Random(3);
        var sum = 0.0;
        for (var i = 0; i < 500; i++) {
          sum += scoreRound(skillsA: [75, 75, 75, 75], skillsB: [75, 75, 75, 75], rng: rng, hypeA: hype).totalA;
        }
        return sum / 500;
      }

      expect(avgTotalA(1), greaterThan(avgTotalA(0) + 1));
    });

    test('same seed gives the same result', () {
      RoundScore run() => scoreRound(skillsA: [80, 70, 60, 90], skillsB: [70, 80, 90, 60], rng: Random(99));
      expect(run().judgesA, run().judgesA);
      expect(run().votePctA, run().votePctA);
    });
  });

  test('applyUserVote nudges the split toward the voted side, within bounds', () {
    const s = RoundScore(judgesA: [7, 7, 7, 7], judgesB: [7, 7, 7, 7], votePctA: 50, tieBreakA: true);
    expect(applyUserVote(s, 0).votePctA, 52);
    expect(applyUserVote(s, 1).votePctA, 48);
    expect(applyUserVote(s.withVotePct(95), 0).votePctA, 95);
    expect(applyUserVote(s.withVotePct(5), 1).votePctA, 5);
  });

  test('best of three ends at two wins or after three rounds', () {
    expect(isMatchOver(0, 0), isFalse);
    expect(isMatchOver(1, 0), isFalse);
    expect(isMatchOver(1, 1), isFalse);
    expect(isMatchOver(2, 0), isTrue);
    expect(isMatchOver(0, 2), isTrue);
    expect(isMatchOver(2, 1), isTrue);
    expect(isMatchOver(1, 2), isTrue);
  });

  test('winChance is symmetric and favours the higher skill', () {
    expect(winChance(80, 80), closeTo(0.5, 1e-9));
    expect(winChance(90, 70), greaterThan(0.75));
    expect(winChance(90, 70) + winChance(70, 90), closeTo(1, 1e-9));
  });
}
