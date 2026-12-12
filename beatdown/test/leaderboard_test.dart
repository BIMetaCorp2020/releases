import 'package:beatdown/state/leaderboard.dart';
import 'package:flutter_test/flutter_test.dart';

Standing s(int w, int l, int rp, {int streak = 0, int? season, int? weekly}) =>
    Standing(wins: w, losses: l, streak: streak, rp: rp, seasonRp: season ?? rp, weeklyRp: weekly ?? rp);

void main() {
  group('rankStandings', () {
    test('sorts by RP, highest first, with ranks from 1', () {
      final r = rankStandings({'a': s(1, 1, 900), 'b': s(1, 1, 1500), 'c': s(1, 1, 1200)}, Period.allTime);
      expect(r.map((e) => e.id), ['b', 'c', 'a']);
      expect(r.map((e) => e.rank), [1, 2, 3]);
    });

    test('ties break on win rate, then wins, then id', () {
      final r = rankStandings({
        'd': s(5, 5, 1000),
        'c': s(5, 5, 1000),
        'b': s(8, 2, 1000),
        'a': s(4, 1, 1000),
        'e': s(16, 4, 1000),
      }, Period.allTime);
      // 80% (16 wins), 80% (8 wins), 80% (4 wins), then 50% c before d.
      expect(r.map((e) => e.id), ['e', 'b', 'a', 'c', 'd']);
    });

    test('each period ranks on its own RP column', () {
      final table = {
        'a': s(1, 1, 3000, season: 100, weekly: 50),
        'b': s(1, 1, 2000, season: 900, weekly: 10),
        'c': s(1, 1, 1000, season: 500, weekly: 400),
      };
      expect(rankStandings(table, Period.allTime).first.id, 'a');
      expect(rankStandings(table, Period.season).first.id, 'b');
      expect(rankStandings(table, Period.weekly).first.id, 'c');
    });

    test('re-sorts after a result', () {
      var table = {'a': s(10, 2, 1500), 'b': s(9, 3, 1490)};
      expect(rankStandings(table, Period.allTime).first.id, 'a');
      final change = rpForMatch(winnerRp: 1490, loserRp: 1500);
      table = {'a': table['a']!.lost(change.loserLoss), 'b': table['b']!.won(change.winnerGain)};
      expect(rankStandings(table, Period.allTime).first.id, 'b');
    });
  });

  group('Standing', () {
    test('a win extends a win streak and resets a losing one', () {
      expect(s(3, 1, 1000, streak: 2).won(20).streak, 3);
      expect(s(3, 1, 1000, streak: -4).won(20).streak, 1);
      expect(s(3, 1, 1000, streak: 2).won(20).record, '4-1');
      expect(s(3, 1, 1000).won(20).rp, 1020);
    });

    test('a loss extends a losing streak, resets a win streak, and RP never goes negative', () {
      expect(s(3, 1, 1000, streak: 5).lost(10).streak, -1);
      expect(s(3, 1, 1000, streak: -1).lost(10).streak, -2);
      expect(s(3, 1, 5).lost(10).rp, 0);
      expect(s(3, 1, 1000).lost(10).record, '3-2');
    });

    test('bonus RP leaves the record alone', () {
      final b = s(3, 1, 1000, streak: 2).bonus(callItBonus);
      expect(b.rp, 1024);
      expect(b.record, '3-1');
      expect(b.streak, 2);
    });

    test('labels and JSON round trip', () {
      expect(s(0, 0, 0).winRate, 0);
      expect(s(3, 1, 0).winRate, 0.75);
      expect(s(1, 1, 0, streak: 3).streakLabel, 'W3');
      expect(s(1, 1, 0, streak: -2).streakLabel, 'L2');
      final back = Standing.fromJson(s(7, 4, 1234, streak: -2, season: 55, weekly: 6).toJson());
      expect([back.wins, back.losses, back.streak, back.rp, back.seasonRp, back.weeklyRp], [7, 4, -2, 1234, 55, 6]);
    });
  });

  test('upsets pay more RP than expected wins', () {
    final upset = rpForMatch(winnerRp: 1000, loserRp: 2000);
    final expected = rpForMatch(winnerRp: 2000, loserRp: 1000);
    final even = rpForMatch(winnerRp: 1500, loserRp: 1500);
    expect(upset.winnerGain, greaterThan(even.winnerGain));
    expect(even.winnerGain, greaterThan(expected.winnerGain));
    expect(even.winnerGain, 30);
    expect(even.loserLoss, 18);
    expect(expected.winnerGain, greaterThan(0));
  });

  test('tiers run Bronze to Diamond', () {
    expect(Tier.forRp(0), Tier.bronze);
    expect(Tier.forRp(1199), Tier.bronze);
    expect(Tier.forRp(1200), Tier.silver);
    expect(Tier.forRp(1600), Tier.gold);
    expect(Tier.forRp(2000), Tier.platinum);
    expect(Tier.forRp(2400), Tier.diamond);
    expect(Tier.progress(1400), closeTo(0.5, 1e-9));
    expect(Tier.progress(9999), 1);
  });
}
