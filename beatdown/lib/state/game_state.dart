import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/genre_data.dart';
import '../theme/genre.dart';
import 'battle_engine.dart';
import 'bracket.dart';
import 'core_providers.dart';
import 'leaderboard.dart';

/// One finished battle the user took part in.
class BattleRecord {
  const BattleRecord({
    required this.opponentId,
    required this.trackId,
    required this.won,
    required this.roundsFor,
    required this.roundsAgainst,
    required this.rpDelta,
    required this.at,
  });

  final String opponentId;
  final String trackId;
  final bool won;
  final int roundsFor;
  final int roundsAgainst;
  final int rpDelta;
  final int at;

  Map<String, dynamic> toJson() => {
    'o': opponentId,
    't': trackId,
    'won': won,
    'rf': roundsFor,
    'ra': roundsAgainst,
    'rp': rpDelta,
    'at': at,
  };

  factory BattleRecord.fromJson(Map<String, dynamic> j) => BattleRecord(
    opponentId: j['o'] as String,
    trackId: j['t'] as String,
    won: j['won'] as bool,
    roundsFor: j['rf'] as int,
    roundsAgainst: j['ra'] as int,
    rpDelta: j['rp'] as int,
    at: j['at'] as int,
  );
}

/// Who is battling whom, on what, and (optionally) for which bracket slot.
class BattleSetup {
  const BattleSetup({
    required this.aId,
    required this.bId,
    required this.trackId,
    this.tournamentId,
    this.bracketRound,
    this.bracketMatch,
    this.local = false,
    this.online = false,
  });

  final String aId;
  final String bId;
  final String trackId;
  final String? tournamentId;
  final int? bracketRound;
  final int? bracketMatch;

  /// Pass-the-phone: both sides are people in the room. Nothing is ranked.
  final bool local;

  /// Found through (sample) online matchmaking.
  final bool online;

  bool get isBracket => tournamentId != null;
}

/// What a finished match changed.
class MatchSummary {
  const MatchSummary({
    required this.winnerId,
    required this.loserId,
    required this.gain,
    required this.loss,
    this.championId,
  });

  final String winnerId;
  final String loserId;
  final int gain;
  final int loss;

  /// Set when this match decided a tournament.
  final String? championId;
}

/// Everything that is saved for one genre.
@immutable
class GameState {
  const GameState({
    required this.standings,
    this.history = const [],
    this.hosted = const [],
    this.joined = const {},
    this.brackets = const {},
    this.formatIndex = 0,
    this.trackPlays = const {},
  });

  final Map<String, Standing> standings;
  final List<BattleRecord> history;

  /// Tournaments the user created.
  final List<Tournament> hosted;

  /// Tournament ids the user has claimed a spot in.
  final Set<String> joined;
  final Map<String, Bracket> brackets;
  final int formatIndex;

  /// Extra "times battled" on top of each track's base count.
  final Map<String, int> trackPlays;

  factory GameState.initial(GenreData data) {
    final standings = <String, Standing>{};
    for (var i = 0; i < data.competitors.length; i++) {
      final c = data.competitors[i];
      standings[c.id] = Standing(
        wins: c.wins,
        losses: c.losses,
        streak: c.streak,
        rp: c.rp,
        // Deterministic spread so the three leaderboards rank differently.
        seasonRp: (c.rp * (0.34 + 0.025 * ((i * 7) % 9))).round(),
        weeklyRp: (c.rp * (0.04 + 0.012 * ((i * 5) % 7))).round(),
      );
    }
    return GameState(standings: standings);
  }

  GameState copyWith({
    Map<String, Standing>? standings,
    List<BattleRecord>? history,
    List<Tournament>? hosted,
    Set<String>? joined,
    Map<String, Bracket>? brackets,
    int? formatIndex,
    Map<String, int>? trackPlays,
  }) => GameState(
    standings: standings ?? this.standings,
    history: history ?? this.history,
    hosted: hosted ?? this.hosted,
    joined: joined ?? this.joined,
    brackets: brackets ?? this.brackets,
    formatIndex: formatIndex ?? this.formatIndex,
    trackPlays: trackPlays ?? this.trackPlays,
  );

  Map<String, dynamic> toJson() => {
    'v': 1,
    'standings': standings.map((k, v) => MapEntry(k, v.toJson())),
    'history': [for (final h in history) h.toJson()],
    'hosted': [for (final t in hosted) t.toJson()],
    'joined': joined.toList(),
    'brackets': brackets.map((k, v) => MapEntry(k, v.toJson())),
    'format': formatIndex,
    'plays': trackPlays,
  };

  /// Restores saved state on top of the genre's defaults (so competitors
  /// added in a later build still get a standing).
  factory GameState.fromJson(Map<String, dynamic> j, GenreData data) {
    final base = GameState.initial(data);
    Map<String, dynamic> map(Object? o) => Map<String, dynamic>.from(o as Map? ?? const {});
    final saved = map(j['standings']);
    return GameState(
      standings: {
        for (final e in base.standings.entries)
          e.key: saved[e.key] == null ? e.value : Standing.fromJson(map(saved[e.key])),
      },
      history: [for (final h in j['history'] as List? ?? const []) BattleRecord.fromJson(map(h))],
      hosted: [for (final t in j['hosted'] as List? ?? const []) Tournament.fromJson(map(t))],
      joined: {...(j['joined'] as List? ?? const []).cast<String>()},
      brackets: map(j['brackets']).map((k, v) => MapEntry(k, Bracket.fromJson(map(v)))),
      formatIndex: j['format'] as int? ?? 0,
      trackPlays: map(j['plays']).map((k, v) => MapEntry(k, v as int)),
    );
  }

  Standing standing(String id) =>
      standings[id] ?? const Standing(wins: 0, losses: 0, streak: 0, rp: 0, seasonRp: 0, weeklyRp: 0);
}

/// The bracket a tournament starts with: eight entrants at the quarter-final
/// stage, the first quarter already decided. If the user has claimed a spot
/// they take the top seed's place.
Bracket initialBracket(GenreData data, String tournamentId, {required bool joined}) {
  final all = [...data.tournaments.map((t) => t.id)];
  final found = all.indexOf(tournamentId);
  final int idx = found < 0 ? 0 : found;
  final rivals = data.rivals;
  final int start = rivals.length > 8 ? idx % (rivals.length - 7) : 0;
  final e = [for (var i = 0; i < 8; i++) rivals[(start + i) % rivals.length].id];
  if (joined) e[0] = data.user.id;
  final order = [e[3], e[4], e[1], e[6], e[2], e[5], e[0], e[7]];
  final pool = [for (var i = 0; i < 3; i++) data.tracks[(idx + i) % data.tracks.length].id];
  return Bracket.seeded(order, vetoPool: pool).advance(0, 0, e[3]);
}

String _stateKey(Genre g) => 'beatdown.game.${g.name}';

class GameController extends Notifier<GameState> {
  late GenreData _data;
  late Genre _genre;

  @override
  GameState build() {
    _genre = ref.watch(activeGenreProvider);
    _data = dataFor(_genre);
    final raw = ref.watch(sharedPreferencesProvider).getString(_stateKey(_genre));
    if (raw != null) {
      try {
        return GameState.fromJson(Map<String, dynamic>.from(jsonDecode(raw) as Map), _data);
      } catch (e) {
        debugPrint('Saved state for ${_genre.name} was unreadable, starting fresh: $e');
      }
    }
    return GameState.initial(_data);
  }

  math.Random get _rng => ref.read(rngProvider);

  void _commit(GameState next) {
    state = next;
    ref.read(sharedPreferencesProvider).setString(_stateKey(_genre), jsonEncode(next.toJson()));
  }

  /// All tournaments: built-in ones plus those the user hosted.
  List<Tournament> get tournaments => [..._data.tournaments, ...state.hosted];

  Tournament? tournament(String id) {
    for (final t in tournaments) {
      if (t.id == id) return t;
    }
    return null;
  }

  Bracket bracketFor(String tournamentId) =>
      state.brackets[tournamentId] ?? initialBracket(_data, tournamentId, joined: state.joined.contains(tournamentId));

  // ---- battles -----------------------------------------------------------

  Map<String, Standing> _applyResult(
    Map<String, Standing> standings,
    String winnerId,
    String loserId, {
    required void Function(RpChange) onChange,
  }) {
    final w = standings[winnerId]!, l = standings[loserId]!;
    final change = rpForMatch(winnerRp: w.rp, loserRp: l.rp);
    onChange(change);
    return {...standings, winnerId: w.won(change.winnerGain), loserId: l.lost(change.loserLoss)};
  }

  /// Records a finished best-of-three: updates both records, the user's
  /// history, the track's play count and (for bracket matches) the bracket.
  MatchSummary recordMatch(BattleSetup setup, {required int winsA, required int winsB}) {
    final aWon = winsA > winsB;
    final winnerId = aWon ? setup.aId : setup.bId;
    final loserId = aWon ? setup.bId : setup.aId;
    late RpChange change;
    var next = state.copyWith(
      standings: _applyResult(state.standings, winnerId, loserId, onChange: (c) => change = c),
      trackPlays: {...state.trackPlays, setup.trackId: (state.trackPlays[setup.trackId] ?? 0) + 1},
    );

    final userId = _data.user.id;
    if (setup.aId == userId || setup.bId == userId) {
      final userIsA = setup.aId == userId;
      final userWon = winnerId == userId;
      next = next.copyWith(
        history: [
          BattleRecord(
            opponentId: userIsA ? setup.bId : setup.aId,
            trackId: setup.trackId,
            won: userWon,
            roundsFor: userIsA ? winsA : winsB,
            roundsAgainst: userIsA ? winsB : winsA,
            rpDelta: userWon ? change.winnerGain : -change.loserLoss,
            at: DateTime.now().millisecondsSinceEpoch,
          ),
          ...next.history,
        ].take(30).toList(),
      );
    }

    String? champion;
    final tid = setup.tournamentId;
    if (tid != null) {
      final round = setup.bracketRound!, match = setup.bracketMatch!;
      var bracket = (next.brackets[tid] ?? initialBracket(_data, tid, joined: next.joined.contains(tid))).advance(
        round,
        match,
        winnerId,
      );
      if (winnerId == userId || loserId == userId) {
        // Fresh veto for the user's next match, and play out the rest of
        // this round so their next opponent is known.
        final pool = [...bracket.vetoPool];
        if (pool.isNotEmpty) pool.add(pool.removeAt(0));
        bracket = bracket.withVeto(pool: pool);
        final standings = Map<String, Standing>.of(next.standings);
        for (var m = 0; m < bracket.rounds[round].length; m++) {
          final bm = bracket.rounds[round][m];
          if (bm.ready && !bm.done) bracket = _simulate(bracket, round, m, standings);
        }
        next = next.copyWith(standings: standings);
      }
      champion = bracket.champion;
      next = next.copyWith(brackets: {...next.brackets, tid: bracket});
    }

    _commit(next);
    return MatchSummary(
      winnerId: winnerId,
      loserId: loserId,
      gain: change.winnerGain,
      loss: change.loserLoss,
      championId: champion,
    );
  }

  Bracket _simulate(Bracket bracket, int round, int match, Map<String, Standing> standings) {
    final m = bracket.rounds[round][match];
    final a = _data.competitor(m.a!), b = _data.competitor(m.b!);
    final aWins = simulateAWins(a.skillAvg, b.skillAvg, _rng);
    final w = aWins ? a.id : b.id, l = aWins ? b.id : a.id;
    standings.addAll(_applyResult(standings, w, l, onChange: (_) {}));
    return bracket.advance(round, match, w);
  }

  /// Plays out the next bracket match the user is not in. Returns the winner.
  String? simulateNext(String tournamentId) {
    final bracket = bracketFor(tournamentId);
    final slot = bracket.nextPlayable(except: _data.user.id);
    if (slot == null) return null;
    final standings = Map<String, Standing>.of(state.standings);
    final next = _simulate(bracket, slot.$1, slot.$2, standings);
    _commit(state.copyWith(standings: standings, brackets: {...state.brackets, tournamentId: next}));
    return next.rounds[slot.$1][slot.$2].winner;
  }

  void resetBracket(String tournamentId) {
    _commit(state.copyWith(brackets: {...state.brackets}..remove(tournamentId)));
  }

  /// The user strikes [trackId]; the rival then strikes one of the other two.
  void strikeTrack(String tournamentId, String trackId) {
    final bracket = bracketFor(tournamentId);
    if (bracket.userStrike != null || !bracket.vetoPool.contains(trackId)) return;
    final rest = bracket.vetoPool.where((t) => t != trackId).toList();
    final rival = rest[_rng.nextInt(rest.length)];
    _commit(
      state.copyWith(
        brackets: {
          ...state.brackets,
          tournamentId: bracket.withVeto(pool: bracket.vetoPool, user: trackId, rival: rival),
        },
      ),
    );
  }

  /// RP for voting for the side that took the round.
  void awardCallBonus() => awardBonus(callItBonus);

  /// Flat RP for the user (call bonus, daily challenge).
  void awardBonus(int rp) {
    final id = _data.user.id;
    _commit(state.copyWith(standings: {...state.standings, id: state.standing(id).bonus(rp)}));
  }

  // ---- tournaments -------------------------------------------------------

  /// Claims or gives up the user's spot. The bracket is redrawn either way.
  void toggleJoin(String tournamentId) {
    final joined = {...state.joined};
    if (!joined.remove(tournamentId)) joined.add(tournamentId);
    _commit(state.copyWith(joined: joined, brackets: {...state.brackets}..remove(tournamentId)));
  }

  void setFormat(int index) => _commit(state.copyWith(formatIndex: index));

  Tournament hostTournament({
    required String name,
    required TournamentFormat format,
    required int size,
    required String starts,
    required String prize,
  }) {
    final t = Tournament(
      id: '${_genre.name}_host_${DateTime.now().millisecondsSinceEpoch}',
      name: name,
      format: format,
      size: size,
      filled: math.min(size - 1, 7),
      starts: starts,
      prize: prize,
      hosted: true,
    );
    _commit(state.copyWith(hosted: [...state.hosted, t], joined: {...state.joined, t.id}));
    return t;
  }

  /// Wipes saved progress for every genre (the chosen genre is kept).
  void resetAll() {
    final prefs = ref.read(sharedPreferencesProvider);
    for (final g in Genre.values) {
      prefs.remove(_stateKey(g));
    }
    state = GameState.initial(_data);
  }
}

final gameProvider = NotifierProvider<GameController, GameState>(GameController.new);
