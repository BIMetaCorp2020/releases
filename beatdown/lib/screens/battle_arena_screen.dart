import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../data/genre_data.dart';
import '../state/battle_controller.dart';
import '../state/battle_engine.dart';
import '../state/core_providers.dart';
import '../widgets/arena_widgets.dart';
import '../widgets/beat_pad.dart';
import '../widgets/genre_widgets.dart';

const _reactionIcons = [BdIcons.flame, BdIcons.hands, BdIcons.star];

/// Full-screen battle: face-off, live countdown, crowd, pass button.
class BattleArenaScreen extends ConsumerWidget {
  const BattleArenaScreen({super.key});

  Future<void> _confirmLeave(BuildContext context, WidgetRef ref) async {
    final t = context.gt;
    final leave = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Walk out?'),
        content: Text('This ${t.vocab('battle').toLowerCase()} will not count.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Stay')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Leave')),
        ],
      ),
    );
    if (leave == true && context.mounted) {
      final tid = ref.read(battleProvider)?.setup.tournamentId;
      context.go(tid == null ? '/lobby' : '/cups/bracket/$tid');
      ref.read(battleProvider.notifier).end();
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.gt;
    final c = t.colors;
    final battle = ref.watch(battleProvider);

    ref.listen(battleProvider.select((b) => b?.phase), (prev, next) {
      if (next == BattlePhase.voting) {
        Fx.big(context);
        context.go('/results');
      }
    });
    // Tick haptics in the last ten seconds, and a hit on every hand-over.
    ref.listen(battleProvider.select((b) => b?.secondsLeft), (prev, next) {
      if (next != null && next <= warningSeconds && next > 0 && next != prev) Fx.tap(context);
    });
    ref.listen(battleProvider.select((b) => b?.performer), (prev, next) {
      if (prev == 0 && next == 1) Fx.big(context);
    });

    if (battle == null) return const GenreScaffold(child: SizedBox.expand());

    final data = ref.watch(genreDataProvider);
    final muted = ref.watch(audioProvider.select((a) => a.muted));
    final a = data.competitor(battle.setup.aId), b = data.competitor(battle.setup.bId);
    final track = data.track(battle.setup.trackId);
    final controller = ref.read(battleProvider.notifier);
    final last = battle.performer == 1;
    final human = controller.isHuman(battle.setup, battle.performer);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmLeave(context, ref);
      },
      child: GenreScaffold(
        child: LayoutBuilder(
          builder: (context, box) {
            final ring = math.min(190.0, math.max(130.0, box.maxHeight * 0.24));
            return SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: box.maxHeight),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          GenreIconButton(
                            icon: BdIcons.close,
                            label: 'Leave',
                            onPressed: () => _confirmLeave(context, ref),
                          ),
                          Expanded(
                            child: Column(
                              children: [
                                Text('ROUND ${battle.round}/$maxRounds', style: t.label(18, color: c.accentText)),
                                Text(
                                  '${track.title}  /  ${track.bpm} BPM',
                                  style: t.body(12, color: c.textMuted),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                          GenreIconButton(
                            icon: muted ? BdIcons.mute : BdIcons.volume,
                            label: muted ? 'Unmute' : t.vocab('mute'),
                            color: muted ? c.danger : c.text,
                            onPressed: () => ref.read(audioProvider.notifier).setMuted(!muted),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: _Corner(who: a, active: battle.performer == 0, wins: battle.winsA, seed: 1),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            child: Text('VS', style: t.headline(30, color: c.accentText)),
                          ),
                          Expanded(
                            child: _Corner(who: b, active: battle.performer == 1, wins: battle.winsB, seed: 2),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Center(
                        child: TimerRing(
                          secondsLeft: battle.secondsLeft,
                          total: turnSeconds,
                          warning: battle.warning,
                          size: ring,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Text(t.vocab('units').toUpperCase(), style: t.label(12, color: c.textMuted)),
                          const Spacer(),
                          Text('${battle.segmentsDone}/$turnSegments', style: t.number(13, color: c.text)),
                        ],
                      ),
                      const SizedBox(height: 6),
                      SizedBox(
                        height: 16,
                        child: SegmentBar(done: battle.segmentsDone, total: turnSegments, warning: battle.warning),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Text(t.vocab('crowd').toUpperCase(), style: t.label(12, color: c.textMuted)),
                          const Spacer(),
                          Text('${(battle.hype * 100).round()}%', style: t.number(13, color: c.text)),
                        ],
                      ),
                      const SizedBox(height: 6),
                      GenreMeter(value: battle.hype, height: 10, color: battle.hype > 0.7 ? c.highlight : c.accent),
                      if (human) ...[
                        const SizedBox(height: 12),
                        BeatPad(
                          bpm: track.bpm,
                          combo: battle.combo,
                          grade: battle.lastGrade,
                          gradeCount: battle.gradeCount,
                          recording: battle.recording,
                          onTap: controller.beatTap,
                        ),
                      ],
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          for (var i = 0; i < 3; i++) ...[
                            if (i > 0) const SizedBox(width: 8),
                            Expanded(
                              child: _ReactionButton(
                                label: t.vocab.reactions[i],
                                icon: _reactionIcons[i],
                                count: battle.reactions[i],
                                onTap: () => controller.react(i),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 16),
                      GenreButton(
                        label: last ? 'Finish round' : t.vocab('pass'),
                        icon: last ? BdIcons.check : BdIcons.mic,
                        expand: true,
                        big: true,
                        onPressed: controller.pass,
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _Corner extends StatelessWidget {
  const _Corner({required this.who, required this.active, required this.wins, required this.seed});
  final Competitor who;
  final bool active;
  final int wins;
  final int seed;

  @override
  Widget build(BuildContext context) {
    final t = context.gt;
    final c = t.colors;
    return AnimatedScale(
      scale: active ? 1 : 0.93,
      duration: t.motion.medium,
      curve: t.motion.emphasis,
      child: AnimatedOpacity(
        opacity: active ? 1 : 0.72,
        duration: t.motion.medium,
        child: GenrePanel(
          kind: active ? PanelKind.feature : PanelKind.card,
          seed: seed,
          ornaments: active,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
          child: Column(
            children: [
              GenreAvatar(initials: who.initials, size: 52, seed: seed, ring: active ? c.accent : null),
              const SizedBox(height: 8),
              Text(
                who.name,
                style: t.label(15, color: active ? c.onFeature : c.text),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  active ? t.vocab('onNow') : t.vocab('upNext'),
                  maxLines: 1,
                  style: t.body(11, color: active ? c.onFeature : c.textMuted, bold: true),
                ),
              ),
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < roundsToWin; i++)
                    Container(
                      width: 12,
                      height: 12,
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      decoration: ShapeDecoration(
                        shape: t.chipShape,
                        color: i < wins
                            ? (active ? c.onFeature : c.accent)
                            : (active ? c.onFeature : c.text).withValues(alpha: 0.25),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ReactionButton extends StatefulWidget {
  const _ReactionButton({required this.label, required this.icon, required this.count, required this.onTap});
  final String label;
  final BdIcons icon;
  final int count;
  final VoidCallback onTap;

  @override
  State<_ReactionButton> createState() => _ReactionButtonState();
}

class _ReactionButtonState extends State<_ReactionButton> {
  bool _pop = false;

  @override
  Widget build(BuildContext context) {
    final t = context.gt;
    final c = t.colors;
    return AnimatedScale(
      scale: _pop ? 1.08 : 1,
      duration: t.motion.fast,
      curve: t.motion.emphasis,
      onEnd: () {
        if (_pop) setState(() => _pop = false);
      },
      child: GenrePanel(
        glass: false,
        ornaments: false,
        seed: widget.label.length,
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
        semanticLabel: '${widget.label}, ${widget.count}',
        onTap: () {
          Fx.big(context);
          setState(() => _pop = true);
          widget.onTap();
        },
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            BdIcon(widget.icon, size: 22, color: c.accentText),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(widget.label, maxLines: 1, style: t.label(12)),
            ),
            Text('${widget.count}', style: t.number(16, color: c.accentText)),
          ],
        ),
      ),
    );
  }
}
