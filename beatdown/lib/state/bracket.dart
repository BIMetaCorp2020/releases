/// Pure single-elimination bracket logic (quarters > semis > final).
library;

class BracketMatch {
  const BracketMatch({this.a, this.b, this.winner});
  final String? a;
  final String? b;
  final String? winner;

  bool get ready => a != null && b != null;
  bool get done => winner != null;
  bool has(String id) => a == id || b == id;
  String? get loser => winner == null ? null : (winner == a ? b : a);

  Map<String, dynamic> toJson() => {'a': a, 'b': b, 'w': winner};
  factory BracketMatch.fromJson(Map<String, dynamic> j) =>
      BracketMatch(a: j['a'] as String?, b: j['b'] as String?, winner: j['w'] as String?);
}

class Bracket {
  const Bracket({required this.rounds, this.vetoPool = const [], this.userStrike, this.rivalStrike});

  /// `rounds[0]` = quarter-finals (4), `rounds[1]` = semis (2), `rounds[2]` = final (1).
  final List<List<BracketMatch>> rounds;

  /// Three tracks on the table for the user's next match, and who struck what.
  final List<String> vetoPool;
  final String? userStrike;
  final String? rivalStrike;

  static const roundNames = ['Quarter-Finals', 'Semi-Finals', 'Final'];

  /// Builds a bracket from entrants in match order: (0 v 1), (2 v 3), ...
  /// The entrant count must be a power of two (8 gives quarters > semis > final).
  factory Bracket.seeded(List<String> entrants, {List<String> vetoPool = const []}) {
    final n = entrants.length;
    if (n < 2 || (n & (n - 1)) != 0) {
      throw ArgumentError('Entrant count must be a power of two, got $n');
    }
    if (entrants.toSet().length != n) throw ArgumentError('Duplicate entrants');
    final rounds = <List<BracketMatch>>[
      [for (var i = 0; i < n; i += 2) BracketMatch(a: entrants[i], b: entrants[i + 1])],
    ];
    for (var size = n ~/ 4; size >= 1; size ~/= 2) {
      rounds.add(List.filled(size, const BracketMatch()));
    }
    return Bracket(rounds: rounds, vetoPool: vetoPool);
  }

  String? get champion => rounds.last.single.winner;
  bool get complete => champion != null;

  /// Records [winnerId] for a match and moves them into the next round.
  Bracket advance(int round, int match, String winnerId) {
    final m = rounds[round][match];
    if (!m.ready) throw StateError('Match $round/$match is not ready');
    if (m.done) throw StateError('Match $round/$match is already decided');
    if (!m.has(winnerId)) throw ArgumentError('$winnerId is not in match $round/$match');
    final next = [for (final r in rounds) List<BracketMatch>.of(r)];
    next[round][match] = BracketMatch(a: m.a, b: m.b, winner: winnerId);
    if (round + 1 < rounds.length) {
      final target = next[round + 1][match ~/ 2];
      next[round + 1][match ~/ 2] = match.isEven
          ? BracketMatch(a: winnerId, b: target.b)
          : BracketMatch(a: target.a, b: winnerId);
    }
    return Bracket(rounds: next, vetoPool: vetoPool, userStrike: userStrike, rivalStrike: rivalStrike);
  }

  /// The next undecided, ready match, optionally skipping any involving [except].
  (int, int)? nextPlayable({String? except}) {
    for (var r = 0; r < rounds.length; r++) {
      for (var m = 0; m < rounds[r].length; m++) {
        final match = rounds[r][m];
        if (match.ready && !match.done && (except == null || !match.has(except))) return (r, m);
      }
    }
    return null;
  }

  /// The undecided match [id] is in (ready or still waiting on an opponent).
  (int, int)? pendingMatchOf(String id) {
    for (var r = 0; r < rounds.length; r++) {
      for (var m = 0; m < rounds[r].length; m++) {
        final match = rounds[r][m];
        if (match.has(id) && !match.done) return (r, m);
      }
    }
    return null;
  }

  bool contains(String id) => rounds.first.any((m) => m.has(id));
  bool isEliminated(String id) => rounds.any((r) => r.any((m) => m.done && m.loser == id));

  // ---- track veto --------------------------------------------------------

  bool get vetoDone => userStrike != null && rivalStrike != null;

  /// The track left standing once both sides have struck one.
  String? get vetoWinner =>
      vetoDone ? vetoPool.firstWhere((t) => t != userStrike && t != rivalStrike, orElse: () => vetoPool.first) : null;

  Bracket withVeto({required List<String> pool, String? user, String? rival}) =>
      Bracket(rounds: rounds, vetoPool: pool, userStrike: user, rivalStrike: rival);

  Map<String, dynamic> toJson() => {
    'rounds': [
      for (final r in rounds) [for (final m in r) m.toJson()],
    ],
    'veto': vetoPool,
    'us': userStrike,
    'rs': rivalStrike,
  };

  factory Bracket.fromJson(Map<String, dynamic> j) => Bracket(
    rounds: [
      for (final r in j['rounds'] as List)
        [for (final m in r as List) BracketMatch.fromJson(Map<String, dynamic>.from(m as Map))],
    ],
    vetoPool: [...(j['veto'] as List? ?? const []).cast<String>()],
    userStrike: j['us'] as String?,
    rivalStrike: j['rs'] as String?,
  );
}
