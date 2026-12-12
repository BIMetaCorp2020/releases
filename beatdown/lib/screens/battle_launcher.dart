import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../data/genre_data.dart';
import '../state/battle_controller.dart';
import '../state/core_providers.dart';
import '../state/game_state.dart';
import '../widgets/genre_widgets.dart';

/// Starts a battle and opens the arena.
void launchBattle(BuildContext context, WidgetRef ref, BattleSetup setup) {
  ref.read(battleProvider.notifier).start(setup);
  context.go('/arena');
}

/// The user against a rival near their own RP, on [trackId] or a random track.
void quickBattle(BuildContext context, WidgetRef ref, {String? trackId}) {
  final data = ref.read(genreDataProvider);
  final game = ref.read(gameProvider);
  final rng = ref.read(rngProvider);
  final myRp = game.standing(data.user.id).rp;
  final rivals = data.rivals
    ..sort((a, b) => (game.standing(a.id).rp - myRp).abs().compareTo((game.standing(b.id).rp - myRp).abs()));
  final rival = rivals[rng.nextInt(rivals.length.clamp(1, 4))];
  launchBattle(
    context,
    ref,
    BattleSetup(aId: data.user.id, bId: rival.id, trackId: trackId ?? data.tracks[rng.nextInt(data.tracks.length)].id),
  );
}

/// Watch two rivals go at it.
void spectate(BuildContext context, WidgetRef ref, LiveBattle live) {
  launchBattle(context, ref, BattleSetup(aId: live.aId, bId: live.bId, trackId: live.trackId));
}

/// "Call Someone Out": pick any rival to battle.
Future<void> showCallOutSheet(BuildContext context, WidgetRef ref, {String? trackId}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (sheetContext) => Consumer(
      builder: (sheetContext, sheetRef, _) {
        final t = sheetContext.gt;
        final data = sheetRef.watch(genreDataProvider);
        final game = sheetRef.watch(gameProvider);
        final rivals = data.rivals..sort((a, b) => game.standing(b.id).rp.compareTo(game.standing(a.id).rp));
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.78),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 18, 16, 4),
                  child: Text(t.vocab('callOut').toUpperCase(), style: t.headline(26)),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Text(
                    'Pick your ${t.vocab('competitor')}. Higher rank, bigger RP swing.',
                    style: t.body(14, color: t.colors.textMuted),
                  ),
                ),
                const SizedBox(height: 8),
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                    itemCount: rivals.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (_, i) {
                      final r = rivals[i];
                      final s = game.standing(r.id);
                      return GenrePanel(
                        seed: i,
                        glass: false,
                        ornaments: false,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        semanticLabel: 'Call out ${r.name}',
                        onTap: () {
                          Navigator.of(sheetContext).pop();
                          launchBattle(
                            context,
                            ref,
                            BattleSetup(
                              aId: data.user.id,
                              bId: r.id,
                              trackId: trackId ?? data.tracks[ref.read(rngProvider).nextInt(data.tracks.length)].id,
                            ),
                          );
                        },
                        child: Row(
                          children: [
                            GenreAvatar(initials: r.initials, seed: i),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(r.name, style: t.label(16), maxLines: 1, overflow: TextOverflow.ellipsis),
                                  Text(
                                    '${s.record}  /  ${r.city}',
                                    style: t.body(13, color: t.colors.textMuted),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                            Text('${s.rp} RP', style: t.number(15, color: t.colors.accentText)),
                            const SizedBox(width: 6),
                            BdIcon(BdIcons.chevron, size: 18, color: t.colors.textMuted),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}
