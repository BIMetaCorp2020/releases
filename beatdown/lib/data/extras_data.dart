import '../state/game_state.dart';
import '../state/leaderboard.dart';
import '../theme/genre.dart';
import '../theme/genre_theme.dart';
import 'genre_data.dart';

// ------------------------------------------------------------ unlocks ----

/// What the locker checks unlock rules against.
class UnlockStats {
  const UnlockStats({
    required this.wins,
    required this.battles,
    required this.tier,
    required this.cups,
    required this.dayStreak,
  });
  final int wins;
  final int battles;
  final Tier tier;
  final int cups;
  final int dayStreak;

  factory UnlockStats.from(GameState game, GenreData data, int bestDayStreak) => UnlockStats(
    wins: game.history.where((h) => h.won).length,
    battles: game.history.length,
    tier: Tier.forRp(game.standing(data.user.id).rp),
    cups: game.brackets.values.where((b) => b.champion == data.user.id).length,
    dayStreak: bestDayStreak,
  );
}

enum UnlockKind { title, tap }

class Unlockable {
  const Unlockable(this.id, this.kind, this.name, this.how, this.unlocked);
  final String id;
  final UnlockKind kind;
  final String name;

  /// How to earn it, shown while locked.
  final String how;
  final bool Function(UnlockStats) unlocked;
}

const _tapNames = {
  TapStyle.spray: 'Spray Can',
  TapStyle.ripple: 'Velvet Ripple',
  TapStyle.crack: 'Stage Crack',
  TapStyle.neon: 'Neon Ping',
};

/// Titles and tap effects for [home], the arena's own tap style.
List<Unlockable> unlockablesFor(TapStyle home) {
  final others = TapStyle.values.where((s) => s != home).toList();
  const need = [2, 5, 9];
  return [
    Unlockable('t_new', UnlockKind.title, 'New Blood', 'Yours from the start', (_) => true),
    Unlockable('t_first', UnlockKind.title, 'First Blood', 'Win 1 battle', (s) => s.wins >= 1),
    Unlockable('t_run', UnlockKind.title, 'On a Run', 'Win 3 battles', (s) => s.wins >= 3),
    Unlockable('t_crowd', UnlockKind.title, 'Crowd Favourite', 'Win 6 battles', (s) => s.wins >= 6),
    Unlockable('t_regular', UnlockKind.title, 'The Regular', 'Open the app 3 days running', (s) => s.dayStreak >= 3),
    Unlockable('t_resident', UnlockKind.title, 'Resident', 'Open the app 7 days running', (s) => s.dayStreak >= 7),
    Unlockable('t_gold', UnlockKind.title, 'Gold Standard', 'Reach Gold tier', (s) => s.tier.index >= Tier.gold.index),
    Unlockable('t_cup', UnlockKind.title, 'Cup Holder', 'Win a cup', (s) => s.cups >= 1),
    Unlockable(home.name, UnlockKind.tap, _tapNames[home]!, 'This arena\'s own', (_) => true),
    for (var i = 0; i < others.length; i++)
      Unlockable(
        others[i].name,
        UnlockKind.tap,
        _tapNames[others[i]]!,
        'Win ${need[i]} battles',
        (s) => s.wins >= need[i],
      ),
  ];
}

// -------------------------------------------------------------- rival ----

/// The competitor closest to the user's starting RP: the natural rival.
Competitor rivalFor(GenreData data) {
  final rivals = data.rivals
    ..sort((a, b) {
      final c = (a.rp - data.user.rp).abs().compareTo((b.rp - data.user.rp).abs());
      return c != 0 ? c : a.id.compareTo(b.id);
    });
  return rivals.first;
}

/// Trash talk when the series is level, when the rival leads, when they trail.
const rivalLines = {
  Genre.rap: (
    'Heard you been practising. Cute.',
    'Scoreboard does my talking. Read it.',
    'Enjoy it. I write better angry.',
  ),
  Genre.rnb: (
    'I hope you warmed up, sweetheart.',
    'Some of us were simply born with it.',
    'Mm. You caught me on an off night.',
  ),
  Genre.rock: (
    'Tune up. You are going to need it.',
    'We are louder. We are better. Next.',
    'Lucky night. Amps go to eleven next time.',
  ),
  Genre.edm: (
    'Your drops are on a delay. Sync up.',
    'I own this grid. You are just visiting.',
    'Glitch in the system. It gets patched.',
  ),
};

// -------------------------------------------------------------- inbox ----

enum InboxKind { callOut, cup, crowd, system }

class InboxItem {
  const InboxItem({
    required this.id,
    required this.kind,
    required this.title,
    required this.body,
    required this.when,
    this.fromId,
    this.trackId,
    this.tournamentId,
  });
  final String id;
  final InboxKind kind;
  final String title;
  final String body;
  final String when;
  final String? fromId;
  final String? trackId;
  final String? tournamentId;
}

/// Sample notifications. In a live build these arrive from the server.
List<InboxItem> sampleInbox(GenreData data, Vocab vocab) {
  final g = data.genre.name;
  final r = data.rivals;
  final cup = data.featuredTournament;
  return [
    InboxItem(
      id: '${g}_ib1',
      kind: InboxKind.callOut,
      title: '${r[2].name} called you out',
      body: 'On ${data.tracks[1].title}. Best of three.',
      when: '4 min ago',
      fromId: r[2].id,
      trackId: data.tracks[1].id,
    ),
    InboxItem(
      id: '${g}_ib2',
      kind: InboxKind.cup,
      title: '${cup.name} is filling up',
      body: '${cup.starts}. ${cup.prize}.',
      when: '1 hr ago',
      tournamentId: cup.id,
    ),
    InboxItem(
      id: '${g}_ib3',
      kind: InboxKind.callOut,
      title: '${r[6].name} wants a ${vocab('rematch').toLowerCase()}',
      body: 'On ${data.tracks[4].title}. They are still sore about last time.',
      when: '3 hr ago',
      fromId: r[6].id,
      trackId: data.tracks[4].id,
    ),
    InboxItem(
      id: '${g}_ib4',
      kind: InboxKind.crowd,
      title: 'The votes are in',
      body: '61% of the ${vocab('venue').toLowerCase()} went your way last night.',
      when: 'Yesterday',
    ),
    InboxItem(
      id: '${g}_ib5',
      kind: InboxKind.system,
      title: 'Welcome to Beatdown',
      body: 'Win battles, climb the ranks, take a cup. Settings live under Me.',
      when: '2 days ago',
    ),
  ];
}

// ----------------------------------------------------- community cups ----

class CommunityCup {
  const CommunityCup({
    required this.id,
    required this.name,
    required this.hostId,
    required this.size,
    required this.filled,
    required this.starts,
  });
  final String id;
  final String name;
  final String hostId;
  final int size;
  final int filled;
  final String starts;
}

/// Sample cups hosted by other players.
List<CommunityCup> sampleCommunityCups(GenreData data) {
  final g = data.genre.name;
  final r = data.rivals;
  String first(Competitor c) => c.name.split(' ').last;
  return [
    CommunityCup(
      id: '${g}_cc1',
      name: '${first(r[1])} Open',
      hostId: r[1].id,
      size: 8,
      filled: 5,
      starts: 'Tonight 8:30 PM',
    ),
    CommunityCup(
      id: '${g}_cc2',
      name: '${first(r[4])} Invitational',
      hostId: r[4].id,
      size: 16,
      filled: 11,
      starts: 'Fri 9:00 PM',
    ),
    CommunityCup(
      id: '${g}_cc3',
      name: 'Late Night with ${first(r[8])}',
      hostId: r[8].id,
      size: 8,
      filled: 7,
      starts: 'Sat 11:30 PM',
    ),
  ];
}

/// Sample matchmaking regions cycled while searching.
const sampleRegions = ['US West', 'US East', 'London', 'Lagos', 'Tokyo', 'Sao Paulo'];
