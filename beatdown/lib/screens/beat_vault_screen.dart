import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/genre_data.dart';
import '../state/core_providers.dart';
import '../state/game_state.dart';
import '../widgets/arena_widgets.dart';
import '../widgets/genre_switcher.dart';
import '../widgets/genre_widgets.dart';
import 'battle_launcher.dart';

class BeatVaultScreen extends ConsumerStatefulWidget {
  const BeatVaultScreen({super.key});

  @override
  ConsumerState<BeatVaultScreen> createState() => _BeatVaultScreenState();
}

class _BeatVaultScreenState extends ConsumerState<BeatVaultScreen> {
  final _search = TextEditingController();
  String? _style;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.gt;
    final c = t.colors;
    final data = ref.watch(genreDataProvider);
    final plays = ref.watch(gameProvider.select((g) => g.trackPlays));
    final audio = ref.watch(audioProvider);
    // The chip filter resets itself when the genre (and its sub-genres) changes.
    final style = t.vocab.subGenres.contains(_style) ? _style : null;
    final q = _search.text.trim().toLowerCase();
    final tracks = data.tracks
        .where((tr) => style == null || tr.style == style)
        .where(
          (tr) =>
              q.isEmpty ||
              tr.title.toLowerCase().contains(q) ||
              tr.producer.toLowerCase().contains(q) ||
              tr.style.toLowerCase().contains(q),
        )
        .toList();
    final loaded = audio.trackId == null ? null : data.tracks.where((tr) => tr.id == audio.trackId).firstOrNull;

    return GenreScaffold(
      bottom: loaded == null ? null : _MiniPlayer(track: loaded, playing: audio.playing),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GenreTopBar(title: t.vocab('vault').toUpperCase()),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 4),
            child: TextField(
              controller: _search,
              onChanged: (_) => setState(() {}),
              style: t.body(16),
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Search ${t.vocab('tracks').toLowerCase()}, producers, styles',
                prefixIcon: Padding(
                  padding: const EdgeInsets.all(12),
                  child: BdIcon(BdIcons.search, color: c.textMuted, size: 20),
                ),
                suffixIcon: q.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Clear search',
                        onPressed: () => setState(_search.clear),
                        icon: BdIcon(BdIcons.close, color: c.textMuted, size: 18),
                      ),
              ),
            ),
          ),
          SizedBox(
            height: 52,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                GenreChip(label: 'All', selected: style == null, onTap: () => setState(() => _style = null)),
                for (final s in t.vocab.subGenres) ...[
                  const SizedBox(width: 8),
                  GenreChip(label: s, selected: style == s, onTap: () => setState(() => _style = s)),
                ],
              ],
            ),
          ),
          Expanded(
            child: tracks.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Nothing in the ${t.vocab('vault').toLowerCase()} matches that.',
                            textAlign: TextAlign.center,
                            style: t.body(16, color: c.textMuted),
                          ),
                          const SizedBox(height: 14),
                          GenreButton(
                            label: 'Clear filters',
                            kind: ButtonKind.secondary,
                            compact: true,
                            onPressed: () => setState(() {
                              _search.clear();
                              _style = null;
                            }),
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                    itemCount: tracks.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, i) {
                      final tr = tracks[i];
                      final playing = audio.isPlaying(tr.id);
                      return GenrePanel(
                        seed: i,
                        glass: false,
                        ornaments: false,
                        padding: const EdgeInsets.fromLTRB(10, 10, 14, 10),
                        semanticLabel: '${playing ? 'Pause' : 'Preview'} ${tr.title}',
                        onTap: () => ref.read(audioProvider.notifier).toggle(tr),
                        child: Row(
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              decoration: ShapeDecoration(shape: t.chipShape, color: playing ? c.accent : c.cardAlt),
                              child: Center(
                                child: BdIcon(
                                  playing ? BdIcons.pause : BdIcons.play,
                                  size: 20,
                                  color: playing ? c.onAccent : c.text,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(tr.title, style: t.label(16), maxLines: 1, overflow: TextOverflow.ellipsis),
                                  const SizedBox(height: 2),
                                  Text(
                                    'prod. ${tr.producer}  /  ${tr.style}',
                                    style: t.body(13, color: c.textMuted),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${tr.timesBattled + (plays[tr.id] ?? 0)} ${t.vocab('battles').toLowerCase()}',
                                    style: t.body(12, color: c.textMuted),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text('${tr.bpm}', style: t.number(20, color: c.accentText)),
                                Text('BPM  /  ${tr.musicalKey}', style: t.body(11, color: c.textMuted, bold: true)),
                              ],
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _MiniPlayer extends ConsumerWidget {
  const _MiniPlayer({required this.track, required this.playing});
  final Track track;
  final bool playing;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.gt;
    final c = t.colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      child: GenrePanel(
        kind: PanelKind.feature,
        seed: 2,
        ornaments: false,
        padding: const EdgeInsets.fromLTRB(8, 8, 10, 8),
        child: Row(
          children: [
            GenreIconButton(
              icon: playing ? BdIcons.pause : BdIcons.play,
              label: playing ? 'Pause' : 'Play',
              color: c.text,
              onPressed: () => ref.read(audioProvider.notifier).toggle(track),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    track.title,
                    style: t.label(14, color: c.onFeature),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Waveform(playing: playing, height: 16, color: c.onFeature, seed: 3, bpm: track.bpm),
                ],
              ),
            ),
            const SizedBox(width: 10),
            _MiniAction(
              label: t.vocab('battleOnIt'),
              onTap: () => quickBattle(context, ref, trackId: track.id),
            ),
          ],
        ),
      ),
    );
  }
}

/// Compact inverse button that stays legible on the feature surface.
class _MiniAction extends StatelessWidget {
  const _MiniAction({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.gt;
    final c = t.colors;
    return Semantics(
      container: true,
      button: true,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: c.onFeature,
        shape: t.chipShape,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            Fx.big(context);
            onTap();
          },
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Center(
                widthFactor: 1,
                child: Text(t.button.uppercase ? label.toUpperCase() : label, style: t.label(12, color: c.feature)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
