import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/extras_data.dart';
import '../data/genre_data.dart';
import '../screens/battle_launcher.dart';
import '../state/core_providers.dart';
import '../state/extras.dart';
import '../state/game_state.dart';
import '../widgets/genre_widgets.dart';

/// Small "this is sample data" marker for the online features.
class SampleTag extends StatelessWidget {
  const SampleTag({super.key});

  @override
  Widget build(BuildContext context) {
    final t = context.gt;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: ShapeDecoration(shape: t.chipShape, color: t.colors.cardAlt),
      child: Text('SAMPLE DATA', style: t.label(10, color: t.colors.textMuted)),
    );
  }
}

/// "Find Online": searches, then offers an opponent. Opponents are sample
/// players until there is a server behind this.
Future<void> showMatchmaking(BuildContext context, WidgetRef ref) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (sheetContext) => _MatchmakingSheet(
      onBattle: (rival, trackId) {
        Navigator.of(sheetContext).pop();
        launchBattle(
          context,
          ref,
          BattleSetup(aId: ref.read(genreDataProvider).user.id, bId: rival.id, trackId: trackId, online: true),
        );
      },
    ),
  );
}

class _MatchmakingSheet extends ConsumerStatefulWidget {
  const _MatchmakingSheet({required this.onBattle});
  final void Function(Competitor rival, String trackId) onBattle;

  @override
  ConsumerState<_MatchmakingSheet> createState() => _MatchmakingSheetState();
}

class _MatchmakingSheetState extends ConsumerState<_MatchmakingSheet> with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));
  Timer? _timer;
  Competitor? _found;
  int _ping = 0;
  int _region = 0;
  String? _trackId;

  @override
  void initState() {
    super.initState();
    _search();
  }

  void _search() {
    final rng = ref.read(rngProvider);
    setState(() {
      _found = null;
      _region = rng.nextInt(sampleRegions.length);
    });
    _pulse.repeat();
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 1800), () {
      if (!mounted) return;
      final data = ref.read(genreDataProvider);
      final blocked = ref.read(extrasProvider).blocked;
      final pool = data.rivals.where((r) => !blocked.contains(r.id)).toList();
      _pulse.stop();
      setState(() {
        _found = pool.isEmpty ? null : pool[rng.nextInt(pool.length)];
        _ping = 18 + rng.nextInt(70);
        _trackId = data.tracks[rng.nextInt(data.tracks.length)].id;
      });
      if (pool.isEmpty) showToast(context, 'Nobody to match with. Unblock someone in Settings.');
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.gt;
    final c = t.colors;
    final data = ref.watch(genreDataProvider);
    final game = ref.watch(gameProvider);
    final found = _found;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: Text('FIND ONLINE', style: t.headline(26))),
                const SampleTag(),
              ],
            ),
            const SizedBox(height: 14),
            if (found == null) ...[
              Center(
                child: SizedBox(
                  width: 96,
                  height: 96,
                  child: AnimatedBuilder(
                    animation: _pulse,
                    builder: (context, _) => CustomPaint(painter: _RadarPainter(_pulse.value, c.accent)),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Searching ${sampleRegions[_region]}...',
                textAlign: TextAlign.center,
                style: t.label(16, color: c.accentText),
              ),
              const SizedBox(height: 4),
              Text(
                'Looking for a ${t.vocab('competitor').toLowerCase()} near your RP.',
                textAlign: TextAlign.center,
                style: t.body(13, color: c.textMuted),
              ),
              const SizedBox(height: 16),
              GenreButton(
                label: 'Cancel',
                kind: ButtonKind.secondary,
                expand: true,
                onPressed: () => Navigator.of(context).pop(),
              ),
            ] else ...[
              GenrePanel(
                kind: PanelKind.feature,
                glass: false,
                seed: 2,
                child: Row(
                  children: [
                    GenreAvatar(initials: found.initials, size: 56, seed: 2),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(found.name, style: t.headline(22, color: c.onFeature), maxLines: 1),
                          Text('${found.city}  /  $_ping ms', style: t.body(13, color: c.onFeature, medium: true)),
                          Text(
                            '${game.standing(found.id).record}  /  ${game.standing(found.id).rp} RP',
                            style: t.body(13, color: c.onFeature, bold: true),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'On ${data.track(_trackId!).title}  /  ${data.track(_trackId!).bpm} BPM',
                textAlign: TextAlign.center,
                style: t.body(13, color: c.textMuted),
              ),
              const SizedBox(height: 14),
              GenreButton(
                label: 'Accept match',
                icon: BdIcons.bolt,
                expand: true,
                big: true,
                onPressed: () => widget.onBattle(found, _trackId!),
              ),
              const SizedBox(height: 10),
              GenreButton(
                label: 'Search again',
                icon: BdIcons.refresh,
                kind: ButtonKind.secondary,
                expand: true,
                onPressed: _search,
              ),
              const SizedBox(height: 4),
              PlayerSafetyRow(playerId: found.id, playerName: found.name, onBlocked: _search),
            ],
          ],
        ),
      ),
    );
  }
}

/// Report and block controls shown wherever another player appears.
class PlayerSafetyRow extends ConsumerWidget {
  const PlayerSafetyRow({super.key, required this.playerId, required this.playerName, this.onBlocked});
  final String playerId;
  final String playerName;
  final VoidCallback? onBlocked;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.gt;
    final extras = ref.watch(extrasProvider);
    final reported = extras.reported.contains(playerId);
    final style = TextButton.styleFrom(
      foregroundColor: t.colors.textMuted,
      minimumSize: const Size(44, 44),
      textStyle: t.body(13, medium: true),
    );
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 8,
      children: [
        TextButton(
          style: style,
          onPressed: reported
              ? null
              : () {
                  ref.read(extrasProvider.notifier).report(playerId);
                  showToast(context, 'Reported $playerName. Thanks for flagging it.');
                },
          child: Text(reported ? 'Reported' : 'Report $playerName'),
        ),
        TextButton(
          style: style,
          onPressed: () {
            ref.read(extrasProvider.notifier).block(playerId);
            showToast(context, 'Blocked $playerName.');
            onBlocked?.call();
          },
          child: const Text('Block'),
        ),
      ],
    );
  }
}

class _RadarPainter extends CustomPainter {
  _RadarPainter(this.v, this.color);
  final double v;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    for (var i = 0; i < 3; i++) {
      final p = (v + i / 3) % 1;
      canvas.drawCircle(
        centre,
        r * p,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = color.withValues(alpha: 1 - p),
      );
    }
    canvas.drawCircle(centre, 5, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_RadarPainter old) => old.v != v || old.color != color;
}
