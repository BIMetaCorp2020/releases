import '../theme/genre.dart';

/// A fictional competitor. [skills] has four values (0-100) in the same order
/// as the genre's judging categories.
class Competitor {
  const Competitor({
    required this.id,
    required this.name,
    required this.tagline,
    required this.city,
    required this.skills,
    required this.wins,
    required this.losses,
    required this.streak,
    required this.rp,
    this.isUser = false,
  });

  final String id;
  final String name;
  final String tagline;
  final String city;
  final List<int> skills;

  /// Starting record; live numbers are kept in `Standing`.
  final int wins;
  final int losses;
  final int streak;
  final int rp;
  final bool isUser;

  double get skillAvg => skills.reduce((a, b) => a + b) / skills.length;

  String get initials {
    final parts = name.split(RegExp(r'\s+')).where((p) => p.isNotEmpty && p.toLowerCase() != 'the').toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first.substring(0, parts.first.length >= 2 ? 2 : 1).toUpperCase();
    return (parts.first[0] + parts.last[0]).toUpperCase();
  }

  String get handle => '@${name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_')}';
}

/// An instrumental. The audio is synthesized by tools/generate_loops.py.
class Track {
  const Track({
    required this.id,
    required this.title,
    required this.producer,
    required this.bpm,
    required this.musicalKey,
    required this.style,
    required this.timesBattled,
  });

  final String id;
  final String title;
  final String producer;
  final int bpm;
  final String musicalKey;

  /// Sub-genre; one of the genre's `subGenres`.
  final String style;
  final int timesBattled;

  String get asset => 'assets/audio/$id.wav';
}

enum TournamentFormat {
  singleElim('1v1 Single Elim'),
  doubleElim('1v1 Double Elim'),
  crew('2v2');

  const TournamentFormat(this.label);
  final String label;
}

class Tournament {
  const Tournament({
    required this.id,
    required this.name,
    required this.format,
    required this.size,
    required this.filled,
    required this.starts,
    required this.prize,
    this.featured = false,
    this.hosted = false,
  });

  final String id;
  final String name;
  final TournamentFormat format;
  final int size;

  /// Spots taken, not counting the user.
  final int filled;
  final String starts;
  final String prize;
  final bool featured;

  /// Created by the user through "Host Your Own".
  final bool hosted;

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'format': format.name,
    'size': size,
    'filled': filled,
    'starts': starts,
    'prize': prize,
    'hosted': hosted,
  };

  factory Tournament.fromJson(Map<String, dynamic> j) => Tournament(
    id: j['id'] as String,
    name: j['name'] as String,
    format: TournamentFormat.values.firstWhere((f) => f.name == j['format'], orElse: () => TournamentFormat.singleElim),
    size: j['size'] as int,
    filled: j['filled'] as int,
    starts: j['starts'] as String,
    prize: j['prize'] as String,
    hosted: j['hosted'] as bool? ?? true,
  );
}

/// A battle already in progress, shown in the lobby.
class LiveBattle {
  const LiveBattle({
    required this.aId,
    required this.bId,
    required this.trackId,
    required this.round,
    required this.viewers,
    required this.voteA,
  });

  final String aId;
  final String bId;
  final String trackId;
  final int round;
  final int viewers;

  /// Share of the crowd vote for A, 0..1.
  final double voteA;
}

/// Everything one genre needs.
class GenreData {
  GenreData({
    required this.genre,
    required this.competitors,
    required this.tracks,
    required this.tournaments,
    required this.liveBattles,
  }) : assert(competitors.where((c) => c.isUser).length == 1),
       _byId = {for (final c in competitors) c.id: c},
       _tracks = {for (final t in tracks) t.id: t};

  final Genre genre;
  final List<Competitor> competitors;
  final List<Track> tracks;
  final List<Tournament> tournaments;
  final List<LiveBattle> liveBattles;
  final Map<String, Competitor> _byId;
  final Map<String, Track> _tracks;

  Competitor get user => competitors.firstWhere((c) => c.isUser);
  List<Competitor> get rivals => competitors.where((c) => !c.isUser).toList();

  /// Id of the second player in a pass-the-phone battle.
  static const guestId = 'guest';

  /// The friend holding the other end of the phone. Matched to the user's
  /// skills so only the performance decides it.
  late final Competitor guest = Competitor(
    id: guestId,
    name: 'Player 2',
    tagline: 'same phone, no mercy',
    city: 'Right here',
    skills: user.skills,
    wins: 0,
    losses: 0,
    streak: 0,
    rp: user.rp,
  );

  Competitor competitor(String id) => id == guestId ? guest : (_byId[id] ?? user);
  Track track(String id) => _tracks[id] ?? tracks.first;
  Tournament get featuredTournament => tournaments.firstWhere((t) => t.featured, orElse: () => tournaments.first);
}
