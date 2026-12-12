import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/genre_data.dart';
import '../state/core_providers.dart';
import '../state/game_state.dart';
import '../state/leaderboard.dart';
import '../widgets/genre_switcher.dart';
import '../widgets/genre_widgets.dart';
import 'tab_shell.dart';

const _rowHeight = 72.0;
const _ranksTab = 2;

class LeaderboardScreen extends ConsumerStatefulWidget {
  const LeaderboardScreen({super.key});

  @override
  ConsumerState<LeaderboardScreen> createState() => _LeaderboardScreenState();
}

class _LeaderboardScreenState extends ConsumerState<LeaderboardScreen> {
  Period _period = Period.weekly;

  /// The standings currently drawn. It trails the real ones while this tab is
  /// hidden, so the re-sort animates when the user comes back to look.
  Map<String, Standing>? _shown;
  Timer? _catchUp;

  @override
  void dispose() {
    _catchUp?.cancel();
    super.dispose();
  }

  void _scheduleCatchUp(Map<String, Standing> latest) {
    _catchUp?.cancel();
    _catchUp = Timer(const Duration(milliseconds: 350), () {
      if (mounted) setState(() => _shown = latest);
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = context.gt;
    final c = t.colors;
    final data = ref.watch(genreDataProvider);
    final latest = ref.watch(gameProvider.select((g) => g.standings));
    final visible = ref.watch(tabIndexProvider) == _ranksTab;

    var shown = _shown;
    if (shown == null || !shown.keys.toSet().containsAll(latest.keys)) {
      shown = _shown = latest; // first build, or the genre changed
    } else if (!identical(shown, latest) && visible && !(_catchUp?.isActive ?? false)) {
      _scheduleCatchUp(latest);
    }

    final ranked = rankStandings(shown, _period);
    final podium = ranked.take(3).toList();
    final rest = ranked.skip(3).toList();
    final me = ranked.firstWhere((e) => e.id == data.user.id);

    return GenreScaffold(
      bottom: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
        child: GenrePanel(
          kind: PanelKind.feature,
          seed: 3,
          ornaments: false,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: _RankRow(entry: me, who: data.user, period: _period, onFeature: true, tag: 'YOU'),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const GenreTopBar(title: 'RANKS'),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                for (final p in Period.values) ...[
                  GenreChip(label: p.label, selected: p == _period, onTap: () => setState(() => _period = p)),
                  const SizedBox(width: 8),
                ],
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              children: [
                _Podium(entries: podium, data: data, period: _period),
                const SizedBox(height: 18),
                // Rows are absolutely positioned so a re-sort slides them.
                SizedBox(
                  height: rest.length * _rowHeight,
                  child: Stack(
                    children: [
                      for (var i = 0; i < rest.length; i++)
                        AnimatedPositioned(
                          key: ValueKey(rest[i].id),
                          duration: t.motion.slow * 1.6,
                          curve: t.motion.curve,
                          top: i * _rowHeight,
                          left: 0,
                          right: 0,
                          height: _rowHeight - 8,
                          child: GenrePanel(
                            seed: rest[i].id.hashCode % 7,
                            glass: false,
                            ornaments: false,
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            child: _RankRow(
                              entry: rest[i],
                              who: data.competitor(rest[i].id),
                              period: _period,
                              tag: rest[i].id == data.user.id ? 'YOU' : null,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '${t.vocab('competitors')} ranked by RP. Win ${t.vocab('battles').toLowerCase()} to climb.',
                  textAlign: TextAlign.center,
                  style: t.body(12, color: c.textMuted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RankRow extends StatelessWidget {
  const _RankRow({required this.entry, required this.who, required this.period, this.onFeature = false, this.tag});
  final RankedEntry entry;
  final Competitor who;
  final Period period;
  final bool onFeature;
  final String? tag;

  @override
  Widget build(BuildContext context) {
    final t = context.gt;
    final c = t.colors;
    final fg = onFeature ? c.onFeature : c.text;
    final sub = onFeature ? c.onFeature : c.textMuted;
    final s = entry.standing;
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.15,
      child: Row(
        children: [
          SizedBox(
            width: 30,
            child: Text('${entry.rank}', style: t.number(18, color: fg)),
          ),
          GenreAvatar(initials: who.initials, size: 40, seed: entry.rank),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tag == null ? who.name : '${who.name}  ($tag)',
                  style: t.label(15, color: fg),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text('${s.record}  /  ${s.streakLabel}', style: t.body(12, color: sub, medium: true)),
              ],
            ),
          ),
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text('${s.rpFor(period)}', style: t.number(17, color: onFeature ? fg : c.accentText)),
              Text('RP', style: t.body(11, color: sub, bold: true)),
            ],
          ),
        ],
      ),
    );
  }
}

class _Podium extends StatelessWidget {
  const _Podium({required this.entries, required this.data, required this.period});
  final List<RankedEntry> entries;
  final GenreData data;
  final Period period;

  @override
  Widget build(BuildContext context) {
    if (entries.length < 3) return const SizedBox.shrink();
    // Second, first, third: the classic podium order.
    const order = [1, 0, 2];
    const heights = [78.0, 108.0, 60.0];
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (var i = 0; i < 3; i++) ...[
          if (i > 0) const SizedBox(width: 10),
          Expanded(
            child: _PodiumSpot(
              key: ValueKey(entries[order[i]].id),
              entry: entries[order[i]],
              who: data.competitor(entries[order[i]].id),
              period: period,
              height: heights[i],
              first: order[i] == 0,
            ),
          ),
        ],
      ],
    );
  }
}

class _PodiumSpot extends StatelessWidget {
  const _PodiumSpot({
    super.key,
    required this.entry,
    required this.who,
    required this.period,
    required this.height,
    required this.first,
  });

  final RankedEntry entry;
  final Competitor who;
  final Period period;
  final double height;
  final bool first;

  @override
  Widget build(BuildContext context) {
    final t = context.gt;
    final c = t.colors;
    return Semantics(
      label: 'Rank ${entry.rank}: ${who.name}, ${entry.standing.rpFor(period)} RP',
      excludeSemantics: true,
      child: Column(
        children: [
          if (first) BdIcon(BdIcons.crown, size: 28, color: c.highlight),
          const SizedBox(height: 4),
          GenreAvatar(
            initials: who.initials,
            size: first ? 64 : 52,
            ring: first ? c.highlight : c.accent,
            seed: entry.rank,
          ),
          const SizedBox(height: 6),
          Text(who.name, style: t.label(13), maxLines: 1, overflow: TextOverflow.ellipsis),
          Text('${entry.standing.rpFor(period)} RP', style: t.body(12, color: c.accentText, bold: true)),
          const SizedBox(height: 6),
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: height),
            duration: t.motion.slow * 1.5,
            curve: t.motion.emphasis,
            builder: (context, h, child) => SizedBox(height: h.clamp(0.0, 200.0), child: child),
            child: GenrePanel(
              kind: first ? PanelKind.feature : PanelKind.card,
              seed: entry.rank,
              ornaments: false,
              glass: false,
              padding: EdgeInsets.zero,
              child: Center(
                child: Text(
                  '${entry.rank}',
                  textScaler: TextScaler.noScaling,
                  style: t.headline(first ? 40 : 30, color: first ? c.onFeature : c.text),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
