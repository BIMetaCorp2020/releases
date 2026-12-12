import 'dart:async';

import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../data/genre_data.dart';
import '../state/core_providers.dart';
import '../state/game_state.dart';
import '../widgets/arena_widgets.dart';
import '../widgets/genre_switcher.dart';
import '../widgets/genre_widgets.dart';
import 'battle_launcher.dart';
import 'lobby_extras.dart';

class LobbyScreen extends ConsumerWidget {
  const LobbyScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.gt;
    final data = ref.watch(genreDataProvider);
    final game = ref.watch(gameProvider);
    // The featured track changes daily and doubles as the daily challenge.
    final track = dailyTrack(ref);
    final cup = data.featuredTournament;
    final joined = game.joined.contains(cup.id);

    return GenreScaffold(
      child: Column(
        children: [
          const GenreTopBar(title: 'BEATDOWN', live: true, logo: true),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.only(bottom: 24),
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: 8),
                      Text(t.vocab('headline'), style: t.headline(40))
                          .animate(key: ValueKey('headline-${t.genre.name}'))
                          .fadeIn(duration: t.motion.slow, curve: t.motion.curve)
                          .slideY(begin: 0.12, end: 0, duration: t.motion.slow, curve: t.motion.emphasis),
                      const SizedBox(height: 8),
                      Tagline(t.vocab('tagline'), size: 17),
                      const SizedBox(height: 20),
                      _TrackOfTheNight(track: track),
                      const SizedBox(height: 30),
                      GenreButton(
                        label: t.vocab('quick'),
                        icon: BdIcons.bolt,
                        expand: true,
                        big: true,
                        onPressed: () => quickBattle(context, ref),
                      ),
                      const SizedBox(height: 12),
                      GenreButton(
                        label: t.vocab('callOut'),
                        icon: BdIcons.megaphone,
                        kind: ButtonKind.secondary,
                        expand: true,
                        onPressed: () => showCallOutSheet(context, ref),
                      ),
                      const LobbyExtras(),
                      SectionHeader('Featured cup'),
                      GenrePanel(
                        seed: 5,
                        semanticLabel: '${cup.name}. Open bracket',
                        onTap: () => context.go('/cups/bracket/${cup.id}'),
                        child: Row(
                          children: [
                            BdIcon(BdIcons.cup, size: 34, color: t.colors.accentText),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(cup.name, style: t.label(17)),
                                  const SizedBox(height: 4),
                                  Text('${cup.starts}  /  ${cup.prize}', style: t.body(13, color: t.colors.textMuted)),
                                  const SizedBox(height: 4),
                                  Text(
                                    joined ? 'You are in. Tap for the bracket.' : 'Tap for the bracket.',
                                    style: t.body(13, color: t.colors.accentText, bold: true),
                                  ),
                                ],
                              ),
                            ),
                            BdIcon(BdIcons.chevron, color: t.colors.textMuted),
                          ],
                        ),
                      ),
                      SectionHeader('Live ${t.vocab('battles')}', trailing: const LiveTag()),
                      _LiveBattles(key: ValueKey('live-${data.genre.name}'), data: data),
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

class _TrackOfTheNight extends ConsumerWidget {
  const _TrackOfTheNight({required this.track});
  final Track track;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.gt;
    final c = t.colors;
    final playing = ref.watch(audioProvider.select((a) => a.isPlaying(track.id)));
    return GenrePanel(
      kind: PanelKind.feature,
      seed: 1,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(t.vocab('trackOfNight').toUpperCase(), style: t.label(13, color: c.onFeature)),
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(track.title, style: t.headline(28, color: c.onFeature)),
                    const SizedBox(height: 4),
                    Text('prod. ${track.producer}', style: t.body(14, color: c.onFeature, medium: true)),
                    Text(
                      '${track.bpm} BPM  /  ${track.style}  /  ${track.musicalKey}',
                      style: t.body(14, color: c.onFeature, bold: true),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              GenreIconButton(
                icon: playing ? BdIcons.pause : BdIcons.play,
                label: playing ? 'Pause ${track.title}' : 'Play ${track.title}',
                size: 56,
                color: c.text,
                onPressed: () => ref.read(audioProvider.notifier).toggle(track),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Waveform(playing: playing, color: c.onFeature, seed: track.id.hashCode % 50, bpm: track.bpm),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: InkWell(
              onTap: () {
                Fx.big(context);
                quickBattle(context, ref, trackId: track.id);
              },
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 44),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    BdIcon(BdIcons.bolt, size: 18, color: c.onFeature),
                    const SizedBox(width: 6),
                    Text(
                      t.vocab('battleOnIt').toUpperCase(),
                      style: t
                          .label(14, color: c.onFeature)
                          .copyWith(decoration: TextDecoration.underline, decorationColor: c.onFeature),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Battles in progress; the crowd split drifts live.
class _LiveBattles extends ConsumerStatefulWidget {
  const _LiveBattles({super.key, required this.data});
  final GenreData data;

  @override
  ConsumerState<_LiveBattles> createState() => _LiveBattlesState();
}

class _LiveBattlesState extends ConsumerState<_LiveBattles> {
  late List<double> _votes = [for (final l in widget.data.liveBattles) l.voteA];
  late List<int> _viewers = [for (final l in widget.data.liveBattles) l.viewers];
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(milliseconds: 2200), (_) {
      final rng = ref.read(rngProvider);
      setState(() {
        _votes = [for (final v in _votes) (v + (rng.nextDouble() - 0.5) * 0.08).clamp(0.2, 0.8)];
        _viewers = [for (final v in _viewers) (v + rng.nextInt(31) - 12).clamp(50, 99999)];
      });
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.gt;
    final c = t.colors;
    final data = widget.data;
    return Column(
      children: [
        for (var i = 0; i < data.liveBattles.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Builder(
              builder: (context) {
                final live = data.liveBattles[i];
                final a = data.competitor(live.aId), b = data.competitor(live.bId);
                final pct = (_votes[i] * 100).round();
                return GenrePanel(
                  seed: i + 7,
                  glass: false,
                  ornaments: i == 0,
                  semanticLabel: 'Watch ${a.name} versus ${b.name}',
                  onTap: () => spectate(context, ref, live),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(a.name, style: t.label(15), maxLines: 1, overflow: TextOverflow.ellipsis),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            child: Text('VS', style: t.headline(16, color: c.accentText)),
                          ),
                          Expanded(
                            child: Text(
                              b.name,
                              style: t.label(15),
                              textAlign: TextAlign.end,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      VoteBar(shareA: _votes[i]),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Text('$pct%', style: t.number(14, color: c.accentText)),
                          Expanded(
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                BdIcon(BdIcons.eye, size: 14, color: c.textMuted),
                                const SizedBox(width: 4),
                                Flexible(
                                  child: Text(
                                    '${_viewers[i]}  /  Round ${live.round}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: t.body(12, color: c.textMuted),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Text('${100 - pct}%', style: t.number(14, color: c.text)),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
      ],
    );
  }
}
