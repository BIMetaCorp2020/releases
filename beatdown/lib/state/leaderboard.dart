/// Pure leaderboard logic: standings, RP maths, sorting and tiers.
library;

import 'dart:math' as math;

enum Period {
  weekly('Weekly'),
  season('Season'),
  allTime('All-Time');

  const Period(this.label);
  final String label;
}

/// A competitor's live record. [streak] is signed: +3 = three wins in a row,
/// -2 = two losses in a row.
class Standing {
  const Standing({
    required this.wins,
    required this.losses,
    required this.streak,
    required this.rp,
    required this.seasonRp,
    required this.weeklyRp,
  });

  final int wins;
  final int losses;
  final int streak;
  final int rp;
  final int seasonRp;
  final int weeklyRp;

  int get played => wins + losses;
  double get winRate => played == 0 ? 0 : wins / played;
  String get record => '$wins-$losses';
  String get streakLabel => streak == 0 ? '-' : (streak > 0 ? 'W$streak' : 'L${-streak}');

  int rpFor(Period p) => switch (p) {
    Period.weekly => weeklyRp,
    Period.season => seasonRp,
    Period.allTime => rp,
  };

  Standing won(int gain) => Standing(
    wins: wins + 1,
    losses: losses,
    streak: streak > 0 ? streak + 1 : 1,
    rp: rp + gain,
    seasonRp: seasonRp + gain,
    weeklyRp: weeklyRp + gain,
  );

  Standing lost(int loss) => Standing(
    wins: wins,
    losses: losses + 1,
    streak: streak < 0 ? streak - 1 : -1,
    rp: math.max(0, rp - loss),
    seasonRp: math.max(0, seasonRp - loss),
    weeklyRp: math.max(0, weeklyRp - loss),
  );

  /// RP that does not come from a battle (e.g. calling a round correctly).
  Standing bonus(int amount) => Standing(
    wins: wins,
    losses: losses,
    streak: streak,
    rp: rp + amount,
    seasonRp: seasonRp + amount,
    weeklyRp: weeklyRp + amount,
  );

  Map<String, dynamic> toJson() => {'w': wins, 'l': losses, 's': streak, 'rp': rp, 'srp': seasonRp, 'wrp': weeklyRp};

  factory Standing.fromJson(Map<String, dynamic> j) => Standing(
    wins: j['w'] as int,
    losses: j['l'] as int,
    streak: j['s'] as int,
    rp: j['rp'] as int,
    seasonRp: j['srp'] as int,
    weeklyRp: j['wrp'] as int,
  );
}

class RankedEntry {
  const RankedEntry({required this.rank, required this.id, required this.standing});
  final int rank;
  final String id;
  final Standing standing;
}

/// Sorts standings for [period]: RP first, then win rate, then wins, then id
/// so the order is always deterministic.
List<RankedEntry> rankStandings(Map<String, Standing> standings, Period period) {
  final ids = standings.keys.toList()
    ..sort((a, b) {
      final sa = standings[a]!, sb = standings[b]!;
      var c = sb.rpFor(period).compareTo(sa.rpFor(period));
      if (c != 0) return c;
      c = sb.winRate.compareTo(sa.winRate);
      if (c != 0) return c;
      c = sb.wins.compareTo(sa.wins);
      if (c != 0) return c;
      return a.compareTo(b);
    });
  return [for (var i = 0; i < ids.length; i++) RankedEntry(rank: i + 1, id: ids[i], standing: standings[ids[i]]!)];
}

class RpChange {
  const RpChange(this.winnerGain, this.loserLoss);
  final int winnerGain;
  final int loserLoss;
}

/// Elo-flavoured RP swing: beating a higher-ranked opponent pays more.
RpChange rpForMatch({required int winnerRp, required int loserRp}) {
  final expected = 1 / (1 + math.pow(10, (loserRp - winnerRp) / 400));
  final gain = (12 + 36 * (1 - expected)).round();
  return RpChange(gain, (gain * 0.6).round());
}

/// RP awarded for voting for the side that wins a round.
const callItBonus = 24;

enum Tier {
  bronze('Bronze', 0),
  silver('Silver', 1200),
  gold('Gold', 1600),
  platinum('Platinum', 2000),
  diamond('Diamond', 2400);

  const Tier(this.label, this.minRp);
  final String label;
  final int minRp;

  static Tier forRp(int rp) => values.lastWhere((t) => rp >= t.minRp);

  /// Progress 0..1 toward the next tier (1 at Diamond).
  static double progress(int rp) {
    final t = forRp(rp);
    if (t == diamond) return 1;
    final next = values[t.index + 1];
    return ((rp - t.minRp) / (next.minRp - t.minRp)).clamp(0.0, 1.0);
  }
}
