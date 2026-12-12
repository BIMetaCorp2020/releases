import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../data/genre_data.dart';
import '../state/battle_controller.dart';
import '../state/battle_engine.dart';
import '../state/core_providers.dart';
import '../state/extras.dart';
import '../state/game_state.dart';
import '../state/leaderboard.dart';
import '../widgets/arena_widgets.dart';
import '../widgets/genre_widgets.dart';
import '../widgets/share_card.dart';
import 'battle_launcher.dart';

/// After both sides have gone: vote, then the judges, the winner, and what's next.
class RoundResultsScreen extends ConsumerWidget {
  const RoundResultsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.gt;
    final c = t.colors;
    final battle = ref.watch(battleProvider);
    if (battle == null || battle.score == null) return const GenreScaffold(child: SizedBox.expand());

    final data = ref.watch(genreDataProvider);
    final score = battle.score!;
    final a = data.competitor(battle.setup.aId), b = data.competitor(battle.setup.bId);
    final revealed = battle.phase == BattlePhase.revealed;
    final controller = ref.read(battleProvider.notifier);
    final winner = score.winner == 0 ? a : b;
    final summary = battle.summary;
    final tid = battle.setup.tournamentId;

    void leave() {
      context.go(tid == null ? '/lobby' : '/cups/bracket/$tid');
      controller.end();
    }

    return PopScope(
      canPop: false,
      child: GenreScaffold(
        child: Stack(
          children: [
            ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              children: [
                Text('ROUND ${battle.round} RESULT', style: t.headline(30)),
                const SizedBox(height: 4),
                Text(
                  revealed
                      ? 'The ${t.vocab('venue').toLowerCase()} has spoken.'
                      : (battle.setup.local ? "Room's call. Tap who took it." : 'Who took it? Tap a card to vote.'),
                  style: t.body(15, color: c.textMuted),
                ),
                const SizedBox(height: 16),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _VoteCard(
                        who: a,
                        pct: score.votePctA,
                        revealed: revealed,
                        voted: battle.userVote == 0,
                        won: revealed && score.winner == 0,
                        seed: 1,
                        onVote: revealed ? null : () => controller.reveal(vote: 0),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _VoteCard(
                        who: b,
                        pct: score.votePctB,
                        revealed: revealed,
                        voted: battle.userVote == 1,
                        won: revealed && score.winner == 1,
                        seed: 2,
                        onVote: revealed ? null : () => controller.reveal(vote: 1),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (!revealed)
                  GenreButton(
                    label: 'Skip the vote',
                    kind: ButtonKind.secondary,
                    expand: true,
                    onPressed: controller.reveal,
                  )
                else ...[
                  VoteBar(shareA: score.votePctA / 100, height: 10),
                  const SizedBox(height: 22),
                  GenrePanel(
                        kind: PanelKind.feature,
                        seed: 4,
                        child: Column(
                          children: [
                            BdIcon(BdIcons.crown, size: 30, color: c.onFeature),
                            const SizedBox(height: 4),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                winner.name.toUpperCase(),
                                maxLines: 1,
                                style: t.headline(32, color: c.onFeature),
                              ),
                            ),
                            Text(t.vocab('winner'), style: t.label(15, color: c.onFeature)),
                          ],
                        ),
                      )
                      .animate()
                      .scale(
                        begin: const Offset(0.7, 0.7),
                        end: const Offset(1, 1),
                        duration: t.motion.slow,
                        curve: t.motion.emphasis,
                      )
                      .fadeIn(duration: t.motion.fast),
                  if (battle.calledIt && !battle.setup.local) ...[
                    const SizedBox(height: 26),
                    Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        decoration: ShapeDecoration(
                          shape: t.chipShape,
                          color: c.card,
                          shadows: [
                            if (t.button.glow > 0) BoxShadow(color: c.highlight.withValues(alpha: 0.5), blurRadius: 12),
                          ],
                        ),
                        child: Text('+$callItBonus RP ${t.vocab('calledIt')}', style: t.label(15, color: c.accentText)),
                      ),
                    ).animate().fadeIn(delay: t.motion.slow).slideY(begin: 0.4, end: 0, curve: t.motion.emphasis),
                  ],
                  const SizedBox(height: 26),
                  _JudgesCard(score: score, a: a, b: b),
                  if (battle.timing(0) != null || battle.timing(1) != null || battle.takes.any((p) => p != null)) ...[
                    const SizedBox(height: 12),
                    _PerformanceCard(battle: battle, a: a, b: b, onPlay: controller.playTake),
                  ],
                  const SizedBox(height: 20),
                  if (summary == null)
                    GenreButton(
                      label: 'Next Round',
                      icon: BdIcons.chevron,
                      expand: true,
                      big: true,
                      onPressed: () {
                        controller.nextRound();
                        context.go('/arena');
                      },
                    )
                  else
                    _MatchOver(
                      summary: summary,
                      battle: battle,
                      data: data,
                      onRematch: () => launchBattle(
                        context,
                        ref,
                        BattleSetup(
                          aId: battle.setup.aId,
                          bId: battle.setup.bId,
                          trackId: battle.setup.trackId,
                          local: battle.setup.local,
                          online: battle.setup.online,
                        ),
                      ),
                      onLeave: leave,
                    ),
                ],
              ],
            ),
            if (summary?.championId != null) const Positioned.fill(child: Celebration()),
          ],
        ),
      ),
    );
  }
}

class _VoteCard extends StatelessWidget {
  const _VoteCard({
    required this.who,
    required this.pct,
    required this.revealed,
    required this.voted,
    required this.won,
    required this.seed,
    required this.onVote,
  });

  final Competitor who;
  final int pct;
  final bool revealed;
  final bool voted;
  final bool won;
  final int seed;
  final VoidCallback? onVote;

  @override
  Widget build(BuildContext context) {
    final t = context.gt;
    final c = t.colors;
    final fg = won ? c.onFeature : c.text;
    return GenrePanel(
      kind: won ? PanelKind.feature : PanelKind.card,
      seed: seed,
      ornaments: false,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
      semanticLabel: revealed ? '${who.name}, $pct percent' : 'Vote for ${who.name}',
      onTap: onVote,
      child: Column(
        children: [
          GenreAvatar(initials: who.initials, size: 56, seed: seed, ring: voted ? c.accent : null),
          const SizedBox(height: 8),
          Text(
            who.name,
            style: t.label(15, color: fg),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 6),
          if (revealed)
            Text('$pct%', style: t.number(30, color: fg))
          else
            Text('TAP TO VOTE', style: t.label(13, color: c.accentText)),
          SizedBox(
            height: 22,
            child: voted
                ? Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      BdIcon(BdIcons.check, size: 14, color: fg),
                      const SizedBox(width: 4),
                      Text('Your vote', style: t.body(12, color: fg, bold: true)),
                    ],
                  )
                : null,
          ),
        ],
      ),
    );
  }
}

class _JudgesCard extends StatelessWidget {
  const _JudgesCard({required this.score, required this.a, required this.b});
  final RoundScore score;
  final Competitor a;
  final Competitor b;

  @override
  Widget build(BuildContext context) {
    final t = context.gt;
    final c = t.colors;
    final cats = t.vocab.judgeCategories;
    Widget total(String label, String va, String vb, {bool strong = false}) => Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        children: [
          SizedBox(
            width: 52,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(va, maxLines: 1, style: strong ? t.number(20, color: c.accentText) : t.number(14)),
            ),
          ),
          Expanded(
            child: Text(
              label.toUpperCase(),
              textAlign: TextAlign.center,
              style: t.body(12, color: c.textMuted, bold: true),
            ),
          ),
          SizedBox(
            width: 52,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Text(vb, maxLines: 1, style: strong ? t.number(20) : t.number(14)),
            ),
          ),
        ],
      ),
    );
    return GenrePanel(
      seed: 6,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  a.name,
                  style: t.label(13, color: c.accentText),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Text("JUDGES' CARD", style: t.label(14)),
              ),
              Expanded(
                child: Text(
                  b.name,
                  style: t.label(13),
                  textAlign: TextAlign.end,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          for (var i = 0; i < cats.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Column(
                children: [
                  Row(
                    children: [
                      SizedBox(
                        width: 40,
                        child: Text(score.judgesA[i].toStringAsFixed(1), style: t.number(15, color: c.accentText)),
                      ),
                      Expanded(
                        child: Text(cats[i], textAlign: TextAlign.center, style: t.body(13, medium: true)),
                      ),
                      SizedBox(
                        width: 40,
                        child: Text(score.judgesB[i].toStringAsFixed(1), textAlign: TextAlign.end, style: t.number(15)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  VoteBar(shareA: score.judgesA[i] / (score.judgesA[i] + score.judgesB[i])),
                ],
              ),
            ),
          Divider(color: c.border.withValues(alpha: 0.5), height: 8),
          total('Judges', score.judgeTotalA.toStringAsFixed(1), score.judgeTotalB.toStringAsFixed(1)),
          total(
            'Crowd',
            '+${(score.votePctA / 10).toStringAsFixed(1)}',
            '+${(score.votePctB / 10).toStringAsFixed(1)}',
          ),
          total('Total', score.totalA.toStringAsFixed(1), score.totalB.toStringAsFixed(1), strong: true),
        ],
      ),
    );
  }
}

class _MatchOver extends StatelessWidget {
  const _MatchOver({
    required this.summary,
    required this.battle,
    required this.data,
    required this.onRematch,
    required this.onLeave,
  });

  final MatchSummary summary;
  final BattleState battle;
  final GenreData data;
  final VoidCallback onRematch;
  final VoidCallback onLeave;

  @override
  Widget build(BuildContext context) {
    final t = context.gt;
    final c = t.colors;
    final w = data.competitor(summary.winnerId), l = data.competitor(summary.loserId);
    final hi = battle.winsA > battle.winsB ? battle.winsA : battle.winsB;
    final lo = battle.winsA > battle.winsB ? battle.winsB : battle.winsA;
    final champion = summary.championId != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GenrePanel(
          seed: 9,
          child: Column(
            children: [
              Text(
                champion ? t.vocab('champion') : '${t.vocab('battle').toUpperCase()} OVER',
                textAlign: TextAlign.center,
                style: t.headline(26, color: c.accentText),
              ),
              const SizedBox(height: 6),
              Text('${w.name} wins $hi-$lo', textAlign: TextAlign.center, style: t.label(17)),
              const SizedBox(height: 10),
              if (battle.setup.local)
                Text(
                  'Friendly on one phone. Nothing ranked.',
                  textAlign: TextAlign.center,
                  style: t.body(14, color: c.textMuted),
                )
              else
                Row(
                  children: [
                    Expanded(
                      child: StatTile(label: w.name, value: '+${summary.gain} RP', color: c.accentText),
                    ),
                    Expanded(
                      child: StatTile(label: l.name, value: '-${summary.loss} RP'),
                    ),
                  ],
                ),
              if (battle.dailyBonus) ...[
                const SizedBox(height: 10),
                Text(
                  '+$dailyBonusRp RP  DAILY CHALLENGE CLEARED',
                  textAlign: TextAlign.center,
                  style: t.label(14, color: c.accentText),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),
        GenreButton(
          label: 'Share result',
          icon: BdIcons.share,
          kind: ButtonKind.secondary,
          expand: true,
          onPressed: () => showShareCard(
            context,
            ShareCardData(
              winner: w.name,
              loser: l.name,
              scoreLine: '$hi-$lo',
              trackLine: '${data.track(battle.setup.trackId).title}  /  ${data.track(battle.setup.trackId).bpm} BPM',
              footnote: champion ? t.vocab('champion') : (battle.setup.local ? null : '+${summary.gain} RP'),
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (!battle.setup.isBracket) ...[
          GenreButton(label: t.vocab('rematch'), icon: BdIcons.refresh, expand: true, big: true, onPressed: onRematch),
          const SizedBox(height: 12),
        ],
        GenreButton(
          label: battle.setup.isBracket ? 'Back to the bracket' : 'Back to the lobby',
          kind: battle.setup.isBracket ? ButtonKind.primary : ButtonKind.secondary,
          expand: true,
          onPressed: onLeave,
        ),
      ],
    );
  }
}

/// How each side did on the beat pad, and playback for recorded verses.
class _PerformanceCard extends StatelessWidget {
  const _PerformanceCard({required this.battle, required this.a, required this.b, required this.onPlay});
  final BattleState battle;
  final Competitor a;
  final Competitor b;
  final ValueChanged<int> onPlay;

  @override
  Widget build(BuildContext context) {
    final t = context.gt;
    final c = t.colors;
    String pct(int side) {
      final v = battle.timing(side);
      return v == null ? '-' : '${(v * 100).round()}%';
    }

    return GenrePanel(
      seed: 6,
      ornaments: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'ON THE BEAT',
            textAlign: TextAlign.center,
            style: t.label(14, color: c.accentText),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: StatTile(label: 'Timing', value: pct(0), color: c.accentText),
              ),
              Expanded(
                child: StatTile(label: 'Best combo', value: 'x${battle.bestCombo[0]}  /  x${battle.bestCombo[1]}'),
              ),
              Expanded(
                child: StatTile(label: 'Timing', value: pct(1)),
              ),
            ],
          ),
          for (var side = 0; side < 2; side++)
            if (battle.takes[side] != null) ...[
              const SizedBox(height: 10),
              GenreButton(
                label: 'Play ${(side == 0 ? a : b).name} verse',
                icon: BdIcons.play,
                kind: ButtonKind.secondary,
                expand: true,
                compact: true,
                onPressed: () => onPlay(side),
              ),
            ],
        ],
      ),
    );
  }
}
