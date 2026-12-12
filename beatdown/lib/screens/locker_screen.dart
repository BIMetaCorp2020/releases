import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/extras_data.dart';
import '../state/core_providers.dart';
import '../state/extras.dart';
import '../state/game_state.dart';
import '../theme/themes.dart';
import '../widgets/genre_switcher.dart';
import '../widgets/genre_widgets.dart';

/// Title the player has equipped, if it is still unlocked.
String? equippedTitle(WidgetRef ref) {
  final id = ref.watch(extrasProvider.select((e) => e.title));
  if (id == null) return null;
  final t = themeFor(ref.watch(activeGenreProvider));
  for (final u in unlockablesFor(t.decor.tapStyle)) {
    if (u.id == id && u.kind == UnlockKind.title) return u.name;
  }
  return null;
}

/// Earned titles and tap effects; tap one to equip it.
class LockerScreen extends ConsumerWidget {
  const LockerScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.gt;
    final c = t.colors;
    final data = ref.watch(genreDataProvider);
    final game = ref.watch(gameProvider);
    final e = ref.watch(extrasProvider);
    final ctl = ref.read(extrasProvider.notifier);
    final stats = UnlockStats.from(game, data, e.bestStreak);
    final home = t.decor.tapStyle;
    final all = unlockablesFor(home);
    final open = all.where((u) => u.unlocked(stats)).length;

    Widget section(String title, UnlockKind kind) {
      final items = all.where((u) => u.kind == kind).toList();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(title),
          for (final (i, u) in items.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Builder(
                builder: (context) {
                  final unlocked = u.unlocked(stats);
                  final equipped = kind == UnlockKind.title ? e.title == u.id : (e.tapStyle ?? home.name) == u.id;
                  return GenrePanel(
                    kind: equipped ? PanelKind.feature : PanelKind.card,
                    seed: i,
                    glass: false,
                    ornaments: false,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    semanticLabel: '${u.name}. ${equipped ? 'Equipped' : (unlocked ? 'Unlocked' : 'Locked. ${u.how}')}',
                    onTap: !unlocked
                        ? () => showToast(context, 'Locked: ${u.how.toLowerCase()}.')
                        : () {
                            if (kind == UnlockKind.title) {
                              ctl.update((x) => equipped ? x.copyWith(clearTitle: true) : x.copyWith(title: u.id));
                            } else {
                              ctl.update(
                                (x) => u.id == home.name ? x.copyWith(clearTapStyle: true) : x.copyWith(tapStyle: u.id),
                              );
                            }
                          },
                    child: Row(
                      children: [
                        BdIcon(
                          unlocked ? (kind == UnlockKind.title ? BdIcons.flag : BdIcons.target) : BdIcons.lock,
                          size: 22,
                          color: equipped ? c.onFeature : (unlocked ? c.accentText : c.textMuted),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                u.name,
                                style: t.label(16, color: equipped ? c.onFeature : (unlocked ? c.text : c.textMuted)),
                              ),
                              Text(u.how, style: t.body(12, color: equipped ? c.onFeature : c.textMuted)),
                            ],
                          ),
                        ),
                        if (equipped) Text('EQUIPPED', style: t.label(11, color: c.onFeature)),
                      ],
                    ),
                  );
                },
              ),
            ),
        ],
      );
    }

    return GenreScaffold(
      child: Column(
        children: [
          GenreTopBar(title: 'LOCKER', switcher: false, onBack: () => Navigator.of(context).pop()),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
              children: [
                Text('$open of ${all.length} unlocked in this arena.', style: t.body(14, color: c.textMuted)),
                section('Titles', UnlockKind.title),
                section('Tap effects', UnlockKind.tap),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
