import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../data/extras_data.dart';
import '../screens/battle_launcher.dart';
import '../state/core_providers.dart';
import '../state/extras.dart';
import '../state/game_state.dart';
import '../widgets/genre_switcher.dart';
import '../widgets/genre_widgets.dart';
import 'matchmaking.dart';

const _icons = {
  InboxKind.callOut: BdIcons.megaphone,
  InboxKind.cup: BdIcons.cup,
  InboxKind.crowd: BdIcons.hands,
  InboxKind.system: BdIcons.bell,
};

/// Call-outs and news. Filled with sample notifications for now.
class InboxScreen extends ConsumerWidget {
  const InboxScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.gt;
    final c = t.colors;
    final data = ref.watch(genreDataProvider);
    final extras = ref.watch(extrasProvider);
    final ctl = ref.read(extrasProvider.notifier);
    final items = sampleInbox(
      data,
      t.vocab,
    ).where((i) => !extras.inboxDone.contains(i.id) && !extras.blocked.contains(i.fromId)).toList();

    return GenreScaffold(
      child: Column(
        children: [
          GenreTopBar(title: 'INBOX', switcher: false, onBack: () => Navigator.of(context).pop()),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        extras.alerts ? 'Call-out alerts are on.' : 'Call-out alerts are off in Settings.',
                        style: t.body(13, color: c.textMuted),
                      ),
                    ),
                    const SampleTag(),
                  ],
                ),
                const SizedBox(height: 12),
                if (items.isEmpty)
                  GenrePanel(
                    child: Text(
                      'All caught up.',
                      textAlign: TextAlign.center,
                      style: t.body(15, color: c.textMuted),
                    ),
                  ),
                for (final (i, item) in items.indexed)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: GenrePanel(
                      seed: i,
                      glass: false,
                      ornaments: false,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              BdIcon(_icons[item.kind]!, size: 24, color: c.accentText),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(item.title, style: t.label(16)),
                                    const SizedBox(height: 3),
                                    Text(item.body, style: t.body(14, color: c.textMuted)),
                                    const SizedBox(height: 3),
                                    Text(item.when, style: t.body(12, color: c.textMuted)),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              if (item.kind == InboxKind.callOut) ...[
                                Expanded(
                                  child: GenreButton(
                                    label: 'Accept',
                                    icon: BdIcons.bolt,
                                    compact: true,
                                    expand: true,
                                    onPressed: () {
                                      ctl.inboxDone(item.id);
                                      Navigator.of(context).pop();
                                      launchBattle(
                                        context,
                                        ref,
                                        BattleSetup(
                                          aId: data.user.id,
                                          bId: item.fromId!,
                                          trackId: item.trackId!,
                                          online: true,
                                        ),
                                      );
                                    },
                                  ),
                                ),
                                const SizedBox(width: 8),
                              ],
                              if (item.kind == InboxKind.cup) ...[
                                Expanded(
                                  child: GenreButton(
                                    label: 'Open bracket',
                                    icon: BdIcons.chevron,
                                    compact: true,
                                    expand: true,
                                    onPressed: () {
                                      Navigator.of(context).pop();
                                      context.go('/cups/bracket/${item.tournamentId}');
                                    },
                                  ),
                                ),
                                const SizedBox(width: 8),
                              ],
                              Expanded(
                                child: GenreButton(
                                  label: item.kind == InboxKind.callOut ? 'Decline' : 'Dismiss',
                                  kind: ButtonKind.secondary,
                                  compact: true,
                                  expand: true,
                                  onPressed: () => ctl.inboxDone(item.id),
                                ),
                              ),
                            ],
                          ),
                          if (item.fromId != null)
                            PlayerSafetyRow(playerId: item.fromId!, playerName: data.competitor(item.fromId!).name),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
