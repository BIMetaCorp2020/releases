import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../data/genre_data.dart';
import '../state/bracket.dart';
import '../state/core_providers.dart';
import '../state/game_state.dart';
import '../widgets/arena_widgets.dart';
import '../widgets/genre_switcher.dart';
import '../widgets/genre_widgets.dart';
import 'battle_launcher.dart';
import 'tournament_hq_screen.dart' show formatLabel;

const _cardW = 150.0;
const _cardH = 80.0;
const _colGap = 40.0;
const _vGap = 14.0;
const _headerH = 26.0;
const _champW = 132.0;

/// Top-left corner of match [m] in round [r] on the bracket canvas.
Offset _slot(int r, int m) {
  double y(int round, int match) {
    if (round == 0) return match * (_cardH + _vGap);
    return (y(round - 1, match * 2) + y(round - 1, match * 2 + 1)) / 2;
  }

  return Offset(r * (_cardW + _colGap), _headerH + y(r, m));
}

class BracketScreen extends ConsumerStatefulWidget {
  const BracketScreen({super.key, required this.tournamentId});
  final String tournamentId;

  @override
  ConsumerState<BracketScreen> createState() => _BracketScreenState();
}

class _BracketScreenState extends ConsumerState<BracketScreen> {
  int _celebrations = 0;

  String get _id => widget.tournamentId;

  @override
  Widget build(BuildContext context) {
    final t = context.gt;
    final c = t.colors;
    final data = ref.watch(genreDataProvider);
    final game = ref.watch(gameProvider);
    final controller = ref.read(gameProvider.notifier);
    final cup = controller.tournament(_id);

    ref.listen(gameProvider.select((g) => g.brackets[_id]?.champion), (prev, next) {
      if (prev == null && next != null) setState(() => _celebrations++);
    });

    if (cup == null) {
      // The genre changed underneath us; this cup lives in another arena.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) context.go('/cups');
      });
      return const GenreScaffold(child: SizedBox.expand());
    }

    final bracket = controller.bracketFor(_id);
    final userId = data.user.id;
    final joined = game.joined.contains(_id);
    final eliminated = bracket.isEliminated(userId);
    final mine = bracket.contains(userId) && !eliminated ? bracket.pendingMatchOf(userId) : null;
    final live = bracket.complete ? null : bracket.nextPlayable(except: userId);
    final champion = bracket.champion;

    void watchLive() {
      final m = bracket.rounds[live!.$1][live.$2];
      launchBattle(
        context,
        ref,
        BattleSetup(
          aId: m.a!,
          bId: m.b!,
          trackId: bracket.vetoPool.isEmpty ? data.tracks.first.id : bracket.vetoPool.first,
          tournamentId: _id,
          bracketRound: live.$1,
          bracketMatch: live.$2,
        ),
      );
    }

    void simNext() {
      final winner = controller.simulateNext(_id);
      if (winner != null) showToast(context, '${data.competitor(winner).name} advances.');
    }

    final rounds = bracket.rounds;
    final canvasW = rounds.length * (_cardW + _colGap) + _champW;
    final canvasH = _headerH + rounds.first.length * (_cardH + _vGap) - _vGap;
    final finalPos = _slot(rounds.length - 1, 0);

    return GenreScaffold(
      child: Stack(
        children: [
          Column(
            children: [
              GenreTopBar(
                title: 'BRACKET',
                switcher: false,
                onBack: () => context.canPop() ? context.pop() : context.go('/cups'),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.only(bottom: 28),
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(cup.name, style: t.label(18, color: c.accentText)),
                          Text(
                            '${formatLabel(t, cup.format)}  /  ${cup.starts}  /  ${cup.prize}',
                            style: t.body(13, color: c.textMuted),
                          ),
                        ],
                      ),
                    ),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      child: MediaQuery.withClampedTextScaling(
                        maxScaleFactor: 1.1,
                        child: SizedBox(
                          width: canvasW,
                          height: canvasH,
                          child: Stack(
                            clipBehavior: Clip.none,
                            children: [
                              Positioned.fill(
                                child: CustomPaint(
                                  painter: _ConnectorPainter(
                                    bracket: bracket,
                                    line: c.border.withValues(alpha: 0.7),
                                    won: c.accent,
                                    glow: t.button.glow,
                                  ),
                                ),
                              ),
                              for (var r = 0; r < rounds.length; r++)
                                Positioned(
                                  left: _slot(r, 0).dx,
                                  top: 0,
                                  width: _cardW,
                                  child: Text(
                                    Bracket.roundNames[r].toUpperCase(),
                                    maxLines: 1,
                                    style: t.label(12, color: c.textMuted),
                                  ),
                                ),
                              Positioned(
                                left: rounds.length * (_cardW + _colGap),
                                top: 0,
                                width: _champW,
                                child: Text('CHAMPION', maxLines: 1, style: t.label(12, color: c.textMuted)),
                              ),
                              for (var r = 0; r < rounds.length; r++)
                                for (var m = 0; m < rounds[r].length; m++)
                                  Positioned(
                                    left: _slot(r, m).dx,
                                    top: _slot(r, m).dy,
                                    width: _cardW,
                                    height: _cardH,
                                    child: _MatchCard(
                                      match: rounds[r][m],
                                      data: data,
                                      seed: r * 4 + m,
                                      isLive: live == (r, m),
                                      isMine: mine == (r, m),
                                      onTap: live == (r, m) ? watchLive : null,
                                    ),
                                  ),
                              Positioned(
                                left: rounds.length * (_cardW + _colGap),
                                top: finalPos.dy,
                                width: _champW,
                                height: _cardH,
                                child: GenrePanel(
                                  kind: champion == null ? PanelKind.card : PanelKind.feature,
                                  seed: 21,
                                  glass: false,
                                  ornaments: false,
                                  padding: const EdgeInsets.all(8),
                                  semanticLabel: champion == null
                                      ? 'Champion not decided'
                                      : 'Champion: ${data.competitor(champion).name}',
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      BdIcon(
                                        BdIcons.crown,
                                        size: 22,
                                        color: champion == null ? c.textMuted : c.onFeature,
                                      ),
                                      const SizedBox(height: 4),
                                      FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: Text(
                                          champion == null ? '???' : data.competitor(champion).name,
                                          maxLines: 1,
                                          style: t.label(16, color: champion == null ? c.textMuted : c.onFeature),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (champion != null)
                            GenrePanel(
                              kind: PanelKind.feature,
                              seed: 2,
                              child: Column(
                                children: [
                                  BdIcon(BdIcons.crown, size: 34, color: c.onFeature),
                                  Text(t.vocab('champion'), style: t.label(14, color: c.onFeature)),
                                  const SizedBox(height: 2),
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      data.competitor(champion).name.toUpperCase(),
                                      maxLines: 1,
                                      style: t.headline(32, color: c.onFeature),
                                    ),
                                  ),
                                ],
                              ),
                            )
                          else if (mine != null)
                            _YourMatch(
                              tournamentId: _id,
                              bracket: bracket,
                              round: mine.$1,
                              match: mine.$2,
                              data: data,
                              onSim: simNext,
                            )
                          else
                            GenrePanel(
                              seed: 2,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Text(eliminated ? 'YOU ARE OUT' : 'WATCHING FROM THE RAIL', style: t.label(16)),
                                  const SizedBox(height: 4),
                                  Text(
                                    eliminated
                                        ? 'Tough draw. See how it plays out, or run it back when it is over.'
                                        : 'You have not claimed a spot in this cup. Claiming one redraws the bracket.',
                                    style: t.body(14, color: c.textMuted),
                                  ),
                                  if (!eliminated && !joined) ...[
                                    const SizedBox(height: 12),
                                    GenreButton(
                                      label: t.vocab('claim'),
                                      icon: BdIcons.plus,
                                      compact: true,
                                      onPressed: () => controller.toggleJoin(_id),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          const SizedBox(height: 26),
                          if (champion != null)
                            GenreButton(
                              label: '${t.vocab('rematch')}: redraw the bracket',
                              icon: BdIcons.refresh,
                              expand: true,
                              onPressed: () => controller.resetBracket(_id),
                            )
                          else if (live != null) ...[
                            GenreButton(
                              label: 'Watch the live ${t.vocab('battle').toLowerCase()}',
                              icon: BdIcons.eye,
                              kind: ButtonKind.secondary,
                              expand: true,
                              onPressed: watchLive,
                            ),
                            const SizedBox(height: 12),
                            GenreButton(
                              label: 'Sim next match',
                              icon: BdIcons.chevron,
                              kind: ButtonKind.secondary,
                              expand: true,
                              onPressed: simNext,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (_celebrations > 0) Positioned.fill(child: Celebration(key: ValueKey(_celebrations))),
        ],
      ),
    );
  }
}

class _MatchCard extends StatelessWidget {
  const _MatchCard({
    required this.match,
    required this.data,
    required this.seed,
    required this.isLive,
    required this.isMine,
    this.onTap,
  });

  final BracketMatch match;
  final GenreData data;
  final int seed;
  final bool isLive;
  final bool isMine;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.gt;
    final c = t.colors;
    Widget row(String? id) {
      final won = id != null && match.winner == id;
      final lost = match.done && !won;
      final name = id == null ? 'TBD' : data.competitor(id).name;
      final color = won ? c.accentText : (lost || id == null ? c.textMuted : c.text);
      return Row(
        children: [
          Expanded(
            child: Text(
              id == data.user.id ? '$name (you)' : name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: (won ? t.body(14, color: color, bold: true) : t.body(14, color: color)).copyWith(
                decoration: lost && id != null ? TextDecoration.lineThrough : null,
                decorationColor: color,
              ),
            ),
          ),
          if (won) BdIcon(BdIcons.check, size: 14, color: c.accentText),
        ],
      );
    }

    final a = match.a == null ? 'TBD' : data.competitor(match.a!).name;
    final b = match.b == null ? 'TBD' : data.competitor(match.b!).name;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          child: GenrePanel(
            seed: seed,
            glass: false,
            ornaments: false,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            semanticLabel: '$a versus $b${isLive ? ', live, tap to watch' : ''}',
            onTap: onTap,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                row(match.a),
                Divider(height: 12, color: (isMine ? c.accent : c.border).withValues(alpha: 0.6)),
                row(match.b),
              ],
            ),
          ),
        ),
        if (isLive) const Positioned(top: -9, right: 6, child: LiveTag()),
        if (isMine && !isLive) const Positioned(top: -9, right: 6, child: LiveTag(label: 'YOURS')),
      ],
    );
  }
}

class _ConnectorPainter extends CustomPainter {
  _ConnectorPainter({required this.bracket, required this.line, required this.won, required this.glow});
  final Bracket bracket;
  final Color line;
  final Color won;
  final double glow;

  @override
  void paint(Canvas canvas, Size size) {
    final rounds = bracket.rounds;
    Paint paint(bool decided) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = decided ? 2.5 : 1.5
      ..strokeJoin = StrokeJoin.round
      ..color = decided ? won : line;
    void draw(Path path, bool decided) {
      if (decided && glow > 0) {
        canvas.drawPath(path, paint(true)..maskFilter = MaskFilter.blur(BlurStyle.normal, glow * 0.3));
      }
      canvas.drawPath(path, paint(decided));
    }

    for (var r = 0; r < rounds.length; r++) {
      for (var m = 0; m < rounds[r].length; m++) {
        final from = _slot(r, m) + const Offset(_cardW, _cardH / 2);
        final decided = rounds[r][m].done;
        if (r == rounds.length - 1) {
          // Final to the champion slot.
          draw(
            Path()
              ..moveTo(from.dx, from.dy)
              ..lineTo(from.dx + _colGap, from.dy),
            decided,
          );
          continue;
        }
        final to = _slot(r + 1, m ~/ 2) + const Offset(0, _cardH / 2);
        final midX = from.dx + _colGap / 2;
        draw(
          Path()
            ..moveTo(from.dx, from.dy)
            ..lineTo(midX, from.dy)
            ..lineTo(midX, to.dy)
            ..lineTo(to.dx, to.dy),
          decided,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_ConnectorPainter old) => old.bracket != bracket || old.line != line || old.won != won;
}

/// The user's next bracket match: opponent, track veto, and the way in.
class _YourMatch extends ConsumerWidget {
  const _YourMatch({
    required this.tournamentId,
    required this.bracket,
    required this.round,
    required this.match,
    required this.data,
    required this.onSim,
  });

  final String tournamentId;
  final Bracket bracket;
  final int round;
  final int match;
  final GenreData data;
  final VoidCallback onSim;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.gt;
    final c = t.colors;
    final m = bracket.rounds[round][match];
    final userId = data.user.id;
    final rivalId = m.a == userId ? m.b : m.a;
    final rival = rivalId == null ? null : data.competitor(rivalId);
    final controller = ref.read(gameProvider.notifier);
    final winnerTrack = bracket.vetoWinner;

    return GenrePanel(
      seed: 2,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('YOUR MATCH', style: t.label(16, color: c.accentText)),
              ),
              Text(Bracket.roundNames[round], style: t.body(13, color: c.textMuted, bold: true)),
            ],
          ),
          const SizedBox(height: 10),
          if (rival == null) ...[
            Text('Waiting on the other side of the bracket.', style: t.body(15)),
            const SizedBox(height: 12),
            GenreButton(label: 'Play the next match', icon: BdIcons.chevron, compact: true, onPressed: onSim),
          ] else ...[
            Row(
              children: [
                GenreAvatar(initials: rival.initials, size: 48, seed: 5),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('vs ${rival.name}', style: t.label(17)),
                      Text(rival.tagline, style: t.body(13, color: c.textMuted)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text('TRACK VETO', style: t.label(14)),
            const SizedBox(height: 2),
            Text(
              bracket.userStrike == null
                  ? 'Strike one. ${rival.name} strikes one. You play on what is left.'
                  : 'Both sides have struck. The last one standing is your ${t.vocab('track').toLowerCase()}.',
              style: t.body(13, color: c.textMuted),
            ),
            const SizedBox(height: 8),
            for (final id in bracket.vetoPool)
              _VetoRow(
                track: data.track(id),
                struckBy: id == bracket.userStrike
                    ? 'You'
                    : id == bracket.rivalStrike
                    ? rival.name
                    : null,
                chosen: id == winnerTrack,
                onStrike: bracket.userStrike == null ? () => controller.strikeTrack(tournamentId, id) : null,
              ),
            const SizedBox(height: 14),
            GenreButton(
              label: winnerTrack == null ? 'Strike a ${t.vocab('track').toLowerCase()} first' : t.vocab('enter'),
              icon: BdIcons.bolt,
              expand: true,
              big: true,
              onPressed: winnerTrack == null
                  ? null
                  : () => launchBattle(
                      context,
                      ref,
                      BattleSetup(
                        aId: userId,
                        bId: rival.id,
                        trackId: winnerTrack,
                        tournamentId: tournamentId,
                        bracketRound: round,
                        bracketMatch: match,
                      ),
                    ),
            ),
          ],
        ],
      ),
    );
  }
}

class _VetoRow extends StatelessWidget {
  const _VetoRow({required this.track, required this.struckBy, required this.chosen, required this.onStrike});
  final Track track;
  final String? struckBy;
  final bool chosen;
  final VoidCallback? onStrike;

  @override
  Widget build(BuildContext context) {
    final t = context.gt;
    final c = t.colors;
    final struck = struckBy != null;
    final color = struck ? c.textMuted : c.text;
    return Semantics(
      container: true,
      button: onStrike != null,
      label: struck
          ? '${track.title}, struck by $struckBy'
          : chosen
          ? '${track.title}, playing on this'
          : 'Strike ${track.title}',
      excludeSemantics: true,
      child: InkWell(
        onTap: onStrike == null
            ? null
            : () {
                Fx.big(context);
                onStrike!();
              },
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                BdIcon(
                  struck ? BdIcons.ban : (chosen ? BdIcons.check : BdIcons.note),
                  size: 20,
                  color: struck ? c.danger : (chosen ? c.accentText : c.text),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        track.title,
                        style: t
                            .label(15, color: chosen ? c.accentText : color)
                            .copyWith(
                              decoration: struck ? TextDecoration.lineThrough : null,
                              decorationColor: c.danger,
                              decorationThickness: 2.5,
                            ),
                      ),
                      Text(
                        struck
                            ? 'Struck by $struckBy'
                            : '${track.bpm} BPM  /  ${track.style}${chosen ? '  /  PLAYING ON THIS' : ''}',
                        style: t.body(12, color: struck ? c.textMuted : (chosen ? c.accentText : c.textMuted)),
                      ),
                    ],
                  ),
                ),
                if (onStrike != null) Text('STRIKE', style: t.label(12, color: c.danger)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
