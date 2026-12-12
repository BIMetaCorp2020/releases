import '../state/extras.dart';
import 'lobby_extras.dart';
import 'locker_screen.dart';
import 'settings_screen.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../state/core_providers.dart';
import '../state/game_state.dart';
import '../state/leaderboard.dart';
import '../theme/themes.dart';
import '../widgets/genre_switcher.dart';
import '../widgets/genre_widgets.dart';
import 'battle_launcher.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  Future<void> _reset(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Reset demo data?'),
        content: const Text('Records, RP, history and brackets go back to the start in every arena.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Reset')),
        ],
      ),
    );
    if (ok == true && context.mounted) {
      ref.read(gameProvider.notifier).resetAll();
      ref.read(extrasProvider.notifier).reset();
      showToast(context, 'Demo data reset.');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.gt;
    final c = t.colors;
    final data = ref.watch(genreDataProvider);
    final game = ref.watch(gameProvider);
    final genre = ref.watch(activeGenreProvider);
    final me = data.user;
    final s = game.standing(me.id);
    final tier = Tier.forRp(s.rp);
    final nextTier = tier == Tier.diamond ? null : Tier.values[tier.index + 1];
    final cats = t.vocab.judgeCategories;
    final title = equippedTitle(ref);

    return GenreScaffold(
      child: Column(
        children: [
          const GenreTopBar(title: 'ME'),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.only(bottom: 28),
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          GenreAvatar(initials: me.initials, size: 84, ring: c.accent),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(me.name, style: t.headline(28)),
                                if (title != null) Text(title.toUpperCase(), style: t.label(12, color: c.accentText)),
                                Text('${me.handle}  /  ${me.city}', style: t.body(13, color: c.textMuted)),
                                const SizedBox(height: 6),
                                Tagline(me.tagline, size: 15),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      GenrePanel(
                        kind: PanelKind.feature,
                        seed: 2,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                BdIcon(BdIcons.star, size: 20, color: c.onFeature),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    '${tier.label.toUpperCase()} TIER',
                                    style: t.label(16, color: c.onFeature),
                                  ),
                                ),
                                Text(
                                  nextTier == null ? 'Top tier' : '${nextTier.minRp - s.rp} RP to ${nextTier.label}',
                                  style: t.body(12, color: c.onFeature, bold: true),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            GenreMeter(value: Tier.progress(s.rp), color: c.onFeature),
                            const SizedBox(height: 14),
                            Row(
                              children: [
                                Expanded(
                                  child: StatTile(label: 'Record', value: s.record),
                                ),
                                Expanded(
                                  child: StatTile(label: 'Win rate', value: '${(s.winRate * 100).round()}%'),
                                ),
                                Expanded(
                                  child: StatTile(label: 'Streak', value: s.streakLabel),
                                ),
                                Expanded(
                                  child: StatTile(label: 'RP', value: '${s.rp}'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SectionHeader('Skills'),
                      GenrePanel(
                        seed: 4,
                        child: Column(
                          children: [
                            for (var i = 0; i < cats.length; i++)
                              Padding(
                                padding: EdgeInsets.only(bottom: i == cats.length - 1 ? 0 : 12),
                                child: Column(
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(child: Text(cats[i], style: t.body(14, medium: true))),
                                        Text('${me.skills[i]}', style: t.number(14, color: c.accentText)),
                                      ],
                                    ),
                                    const SizedBox(height: 5),
                                    GenreMeter(value: me.skills[i] / 100),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                      SectionHeader('Recent ${t.vocab('battles')}'),
                      if (game.history.isEmpty)
                        GenrePanel(
                          seed: 6,
                          ornaments: false,
                          child: Column(
                            children: [
                              Text(
                                'No ${t.vocab('battles').toLowerCase()} yet. Go ${t.vocab('verb')} something.',
                                textAlign: TextAlign.center,
                                style: t.body(15, color: c.textMuted),
                              ),
                              const SizedBox(height: 12),
                              GenreButton(
                                label: t.vocab('quick'),
                                icon: BdIcons.bolt,
                                compact: true,
                                big: true,
                                onPressed: () => quickBattle(context, ref),
                              ),
                            ],
                          ),
                        )
                      else
                        for (final (i, h) in game.history.take(6).indexed)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: GenrePanel(
                              seed: i,
                              glass: false,
                              ornaments: false,
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                              child: Row(
                                children: [
                                  Container(
                                    width: 34,
                                    height: 34,
                                    alignment: Alignment.center,
                                    decoration: ShapeDecoration(
                                      shape: t.chipShape,
                                      color: h.won ? c.accent : c.cardAlt,
                                    ),
                                    child: Text(
                                      h.won ? 'W' : 'L',
                                      textScaler: TextScaler.noScaling,
                                      style: t.label(15, color: h.won ? c.onAccent : c.text),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'vs ${data.competitor(h.opponentId).name}',
                                          style: t.label(15),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        Text(
                                          '${h.roundsFor}-${h.roundsAgainst}  /  ${data.track(h.trackId).title}',
                                          style: t.body(12, color: c.textMuted),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ],
                                    ),
                                  ),
                                  Text(
                                    '${h.rpDelta >= 0 ? '+' : ''}${h.rpDelta} RP',
                                    style: t.number(14, color: h.rpDelta >= 0 ? c.accentText : c.textMuted),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      const SectionHeader('Arena'),
                      Text(
                        'Switch genre any time. Each arena keeps its own progress.',
                        style: t.body(13, color: c.textMuted),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        children: [
                          for (final g in Genre.values)
                            GenreChip(
                              label: g.label,
                              selected: g == genre,
                              onTap: () => ref.read(genreProvider.notifier).select(g),
                            ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      Row(
                        children: [
                          Expanded(
                            child: GenreButton(
                              label: 'Locker',
                              icon: BdIcons.lock,
                              kind: ButtonKind.secondary,
                              expand: true,
                              onPressed: () => openPage(context, const LockerScreen()),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: GenreButton(
                              label: 'Settings',
                              icon: BdIcons.gear,
                              kind: ButtonKind.secondary,
                              expand: true,
                              onPressed: () => openPage(context, const SettingsScreen()),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      GenreButton(
                        label: 'Reset demo data',
                        icon: BdIcons.refresh,
                        kind: ButtonKind.danger,
                        expand: true,
                        onPressed: () => _reset(context, ref),
                      ),
                    ],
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
