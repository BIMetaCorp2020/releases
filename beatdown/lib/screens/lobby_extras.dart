import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/extras_data.dart';
import '../data/genre_data.dart';
import '../online/inbox_screen.dart';
import '../online/matchmaking.dart';
import '../state/core_providers.dart';
import '../state/extras.dart';
import '../state/game_state.dart';
import '../widgets/genre_widgets.dart';
import '../widgets/tutorial.dart';
import 'battle_launcher.dart';

/// Opens [page] above the tab bar.
Future<T?> openPage<T>(BuildContext context, Widget page) =>
    Navigator.of(context, rootNavigator: true).push<T>(MaterialPageRoute(builder: (_) => page));

/// Two people, one phone: the user against whoever is next to them.
void passThePhone(BuildContext context, WidgetRef ref, {String? trackId}) {
  final data = ref.read(genreDataProvider);
  final rng = ref.read(rngProvider);
  launchBattle(
    context,
    ref,
    BattleSetup(
      aId: data.user.id,
      bId: GenreData.guestId,
      trackId: trackId ?? data.tracks[rng.nextInt(data.tracks.length)].id,
      local: true,
    ),
  );
}

/// Today's featured track for the daily challenge.
Track dailyTrack(WidgetRef ref) {
  final data = ref.watch(genreDataProvider);
  final day = dayNumber(ref.watch(clockProvider)());
  return data.tracks[dailyTrackIndex(data.genre, day, data.tracks.length)];
}

/// Lobby additions: daily challenge and streak, ways to play, and the rival.
class LobbyExtras extends ConsumerStatefulWidget {
  const LobbyExtras({super.key});

  @override
  ConsumerState<LobbyExtras> createState() => _LobbyExtrasState();
}

class _LobbyExtrasState extends ConsumerState<LobbyExtras> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(extrasProvider.notifier).checkIn();
      if (!ref.read(extrasProvider).tutorialSeen) showTutorial(context, ref);
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = context.gt;
    final c = t.colors;
    final data = ref.watch(genreDataProvider);
    final game = ref.watch(gameProvider);
    final extras = ref.watch(extrasProvider);
    final today = dayNumber(ref.watch(clockProvider)());
    final track = dailyTrack(ref);
    final done = extras.dailyDoneFor(data.genre, today);
    final unread = sampleInbox(
      data,
      t.vocab,
    ).where((i) => !extras.inboxDone.contains(i.id) && !extras.blocked.contains(i.fromId)).length;

    final rival = rivalFor(data);
    final h2h = game.history.where((h) => h.opponentId == rival.id);
    final mine = h2h.where((h) => h.won).length, theirs = h2h.length - mine;
    final lines = rivalLines[data.genre]!;
    final line = mine == theirs ? lines.$1 : (theirs > mine ? lines.$2 : lines.$3);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _ModeTile(icon: BdIcons.phone, label: 'Pass the Phone', onTap: () => passThePhone(context, ref)),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _ModeTile(icon: BdIcons.globe, label: 'Find Online', onTap: () => showMatchmaking(context, ref)),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _ModeTile(
                icon: BdIcons.bell,
                label: unread > 0 ? 'Inbox ($unread)' : 'Inbox',
                highlight: unread > 0,
                onTap: () => openPage(context, const InboxScreen()),
              ),
            ),
          ],
        ),
        const SectionHeader('Daily challenge'),
        GenrePanel(
          seed: 7,
          semanticLabel: 'Daily challenge. Win on ${track.title}',
          onTap: done ? null : () => quickBattle(context, ref, trackId: track.id),
          child: Row(
            children: [
              BdIcon(done ? BdIcons.check : BdIcons.calendar, size: 30, color: c.accentText),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(done ? 'Cleared for today' : 'Win on ${track.title}', style: t.label(16)),
                    const SizedBox(height: 4),
                    Text(
                      done
                          ? 'New ${t.vocab('trackOfNight').toLowerCase()} tomorrow.'
                          : '+$dailyBonusRp RP bonus. Tap to play it.',
                      style: t.body(13, color: c.textMuted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                children: [
                  BdIcon(BdIcons.flame, size: 20, color: c.accentText),
                  Text('${extras.streak}', style: t.number(18, color: c.accentText)),
                  Text('DAY${extras.streak == 1 ? '' : 'S'}', style: t.label(10, color: c.textMuted)),
                ],
              ),
            ],
          ),
        ),
        const SectionHeader('Your rival'),
        GenrePanel(
          seed: 8,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  GenreAvatar(initials: rival.initials, size: 48, seed: 3),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(rival.name, style: t.label(17), maxLines: 1, overflow: TextOverflow.ellipsis),
                        Text(
                          h2h.isEmpty ? 'No history yet' : 'You $mine  /  $theirs ${rival.name.split(' ').first}',
                          style: t.body(13, color: c.textMuted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Tagline('"$line"', size: 15),
              const SizedBox(height: 12),
              GenreButton(
                label: h2h.isEmpty ? 'Settle it' : 'Run it back',
                icon: BdIcons.bolt,
                kind: ButtonKind.secondary,
                expand: true,
                compact: true,
                onPressed: () => launchBattle(
                  context,
                  ref,
                  BattleSetup(
                    aId: data.user.id,
                    bId: rival.id,
                    trackId: data.tracks[ref.read(rngProvider).nextInt(data.tracks.length)].id,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ModeTile extends StatelessWidget {
  const _ModeTile({required this.icon, required this.label, required this.onTap, this.highlight = false});
  final BdIcons icon;
  final String label;
  final VoidCallback onTap;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final t = context.gt;
    final c = t.colors;
    return GenrePanel(
      glass: false,
      ornaments: false,
      seed: label.length,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
      semanticLabel: label,
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        // The panel already carries the label.
        child: ExcludeSemantics(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              BdIcon(icon, size: 24, color: highlight ? c.highlight : c.accentText),
              const SizedBox(height: 6),
              Text(label, textAlign: TextAlign.center, style: t.label(12), maxLines: 2),
            ],
          ),
        ),
      ),
    );
  }
}
