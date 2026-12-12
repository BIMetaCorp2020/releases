import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../theme/genre.dart';
import '../widgets/fx.dart';
import 'core_providers.dart';

/// "Now", swappable in tests.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// Days since the epoch in local time; one number per calendar day.
int dayNumber(DateTime d) => DateTime.utc(d.year, d.month, d.day).millisecondsSinceEpoch ~/ 86400000;

/// RP for winning on the day's featured track.
const dailyBonusRp = 50;

/// Player preferences plus everything saved outside a single genre's
/// records: streaks, unlock choices, the sample inbox, blocks and reports.
@immutable
class Extras {
  const Extras({
    this.musicVolume = 1,
    this.sfxVolume = 0.8,
    this.haptics = true,
    this.reduceMotion = false,
    this.recordVerses = false,
    this.alerts = true,
    this.tutorialSeen = false,
    this.signedIn = false,
    this.streak = 0,
    this.bestStreak = 0,
    this.lastDay = 0,
    this.dailyDone = const {},
    this.title,
    this.tapStyle,
    this.blocked = const {},
    this.reported = const {},
    this.inboxDone = const {},
    this.communityJoined = const {},
  });

  final double musicVolume;
  final double sfxVolume;
  final bool haptics;
  final bool reduceMotion;

  /// Record the player's verses with the microphone (off until asked for).
  final bool recordVerses;
  final bool alerts;
  final bool tutorialSeen;
  final bool signedIn;

  /// Consecutive days the app was opened.
  final int streak;
  final int bestStreak;
  final int lastDay;

  /// Genre name -> day number the daily challenge was last won.
  final Map<String, int> dailyDone;

  /// Equipped unlockables (ids), null = default.
  final String? title;
  final String? tapStyle;
  final Set<String> blocked;
  final Set<String> reported;

  /// Inbox items already answered or dismissed.
  final Set<String> inboxDone;
  final Set<String> communityJoined;

  bool dailyDoneFor(Genre g, int day) => dailyDone[g.name] == day;

  Extras copyWith({
    double? musicVolume,
    double? sfxVolume,
    bool? haptics,
    bool? reduceMotion,
    bool? recordVerses,
    bool? alerts,
    bool? tutorialSeen,
    bool? signedIn,
    int? streak,
    int? bestStreak,
    int? lastDay,
    Map<String, int>? dailyDone,
    String? title,
    String? tapStyle,
    bool clearTitle = false,
    bool clearTapStyle = false,
    Set<String>? blocked,
    Set<String>? reported,
    Set<String>? inboxDone,
    Set<String>? communityJoined,
  }) => Extras(
    musicVolume: musicVolume ?? this.musicVolume,
    sfxVolume: sfxVolume ?? this.sfxVolume,
    haptics: haptics ?? this.haptics,
    reduceMotion: reduceMotion ?? this.reduceMotion,
    recordVerses: recordVerses ?? this.recordVerses,
    alerts: alerts ?? this.alerts,
    tutorialSeen: tutorialSeen ?? this.tutorialSeen,
    signedIn: signedIn ?? this.signedIn,
    streak: streak ?? this.streak,
    bestStreak: bestStreak ?? this.bestStreak,
    lastDay: lastDay ?? this.lastDay,
    dailyDone: dailyDone ?? this.dailyDone,
    title: clearTitle ? null : (title ?? this.title),
    tapStyle: clearTapStyle ? null : (tapStyle ?? this.tapStyle),
    blocked: blocked ?? this.blocked,
    reported: reported ?? this.reported,
    inboxDone: inboxDone ?? this.inboxDone,
    communityJoined: communityJoined ?? this.communityJoined,
  );

  Map<String, dynamic> toJson() => {
    'mv': musicVolume,
    'sv': sfxVolume,
    'hap': haptics,
    'rm': reduceMotion,
    'rec': recordVerses,
    'al': alerts,
    'tut': tutorialSeen,
    'in': signedIn,
    'st': streak,
    'bst': bestStreak,
    'ld': lastDay,
    'dd': dailyDone,
    'ti': title,
    'tap': tapStyle,
    'bl': blocked.toList(),
    'rep': reported.toList(),
    'ibx': inboxDone.toList(),
    'cj': communityJoined.toList(),
  };

  factory Extras.fromJson(Map<String, dynamic> j) {
    Set<String> set(String k) => {...(j[k] as List? ?? const []).cast<String>()};
    return Extras(
      musicVolume: (j['mv'] as num?)?.toDouble() ?? 1,
      sfxVolume: (j['sv'] as num?)?.toDouble() ?? 0.8,
      haptics: j['hap'] as bool? ?? true,
      reduceMotion: j['rm'] as bool? ?? false,
      recordVerses: j['rec'] as bool? ?? false,
      alerts: j['al'] as bool? ?? true,
      tutorialSeen: j['tut'] as bool? ?? false,
      signedIn: j['in'] as bool? ?? false,
      streak: j['st'] as int? ?? 0,
      bestStreak: j['bst'] as int? ?? 0,
      lastDay: j['ld'] as int? ?? 0,
      dailyDone: {...(j['dd'] as Map? ?? const {}).cast<String, int>()},
      title: j['ti'] as String?,
      tapStyle: j['tap'] as String?,
      blocked: set('bl'),
      reported: set('rep'),
      inboxDone: set('ibx'),
      communityJoined: set('cj'),
    );
  }
}

const _extrasKey = 'beatdown.extras';

class ExtrasController extends Notifier<Extras> {
  @override
  Extras build() {
    final raw = ref.watch(sharedPreferencesProvider).getString(_extrasKey);
    var e = const Extras();
    if (raw != null) {
      try {
        e = Extras.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      } catch (_) {
        // Unreadable save: start clean rather than crash.
      }
    }
    _apply(e);
    return e;
  }

  void _apply(Extras e) {
    Fx.enabled = e.haptics;
    ref.read(audioEngineProvider).setMusicVolume(e.musicVolume);
  }

  void update(Extras Function(Extras) change) {
    final next = change(state);
    state = next;
    _apply(next);
    ref.read(sharedPreferencesProvider).setString(_extrasKey, jsonEncode(next.toJson()));
  }

  /// Counts today toward the daily streak. Safe to call on every launch.
  void checkIn() {
    final today = dayNumber(ref.read(clockProvider)());
    if (state.lastDay == today) return;
    final streak = state.lastDay == today - 1 ? state.streak + 1 : 1;
    update(
      (e) => e.copyWith(lastDay: today, streak: streak, bestStreak: streak > e.bestStreak ? streak : e.bestStreak),
    );
  }

  void markDailyDone(Genre g) {
    final today = dayNumber(ref.read(clockProvider)());
    update((e) => e.copyWith(dailyDone: {...e.dailyDone, g.name: today}));
  }

  void toggleIn(Set<String> Function(Extras) pick, Extras Function(Extras, Set<String>) put, String id) {
    final s = {...pick(state)};
    if (!s.remove(id)) s.add(id);
    update((e) => put(e, s));
  }

  void block(String id) => toggleIn((e) => e.blocked, (e, s) => e.copyWith(blocked: s), id);
  void report(String id) => update((e) => e.copyWith(reported: {...e.reported, id}));
  void inboxDone(String id) => update((e) => e.copyWith(inboxDone: {...e.inboxDone, id}));
  void joinCommunity(String id) => toggleIn((e) => e.communityJoined, (e, s) => e.copyWith(communityJoined: s), id);

  /// Back to factory settings (used by "Reset demo data").
  void reset() {
    ref.read(sharedPreferencesProvider).remove(_extrasKey);
    state = const Extras();
    _apply(state);
    checkIn();
  }
}

final extrasProvider = NotifierProvider<ExtrasController, Extras>(ExtrasController.new);

// ------------------------------------------------------------- sfx ----

enum Sfx {
  tick,
  hit,
  perfect,
  miss,
  horn,
  scratch,
  crowd,
  win,
  lose;

  String get asset => 'assets/audio/sfx/$name.wav';
}

/// Plays a one-shot effect at the player's effects volume.
final sfxProvider = Provider<void Function(Sfx)>((ref) {
  return (Sfx s) {
    final v = ref.read(extrasProvider).sfxVolume;
    if (v <= 0) return;
    ref.read(audioEngineProvider).playSfx(s.asset, v);
  };
});

/// Index of today's featured track for the daily challenge.
int dailyTrackIndex(Genre g, int day, int trackCount) => (day + g.index * 2) % trackCount;
