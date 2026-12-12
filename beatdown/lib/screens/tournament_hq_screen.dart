import '../online/community_cups.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../data/genre_data.dart';
import '../state/core_providers.dart';
import '../state/game_state.dart';
import '../widgets/genre_switcher.dart';
import '../widgets/genre_widgets.dart';

String formatLabel(GenreTheme t, TournamentFormat f) =>
    f == TournamentFormat.crew ? '2v2 ${t.vocab('crew')} War' : f.label;

String _formatBlurb(GenreTheme t, TournamentFormat f) => switch (f) {
  TournamentFormat.singleElim => 'One loss and you are out. Best of three every round.',
  TournamentFormat.doubleElim => 'Lose once and drop to the lower bracket. Lose twice and go home.',
  TournamentFormat.crew =>
    'Two ${t.vocab('competitors')} a side, trading ${t.vocab('units').toLowerCase()}. One score.',
};

class TournamentHqScreen extends ConsumerWidget {
  const TournamentHqScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.gt;
    final c = t.colors;
    final data = ref.watch(genreDataProvider);
    final game = ref.watch(gameProvider);
    final controller = ref.read(gameProvider.notifier);
    final cup = data.featuredTournament;
    final joined = game.joined.contains(cup.id);
    final filled = cup.filled + (joined ? 1 : 0);
    final format = TournamentFormat.values[game.formatIndex.clamp(0, TournamentFormat.values.length - 1)];
    final upcoming = [
      ...data.tournaments.where((x) => !x.featured),
      ...game.hosted,
    ].where((x) => x.format == format).toList();

    return GenreScaffold(
      child: Column(
        children: [
          const GenreTopBar(title: 'CUPS'),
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
                      GenrePanel(
                        kind: PanelKind.feature,
                        seed: 3,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('FEATURED CUP', style: t.label(13, color: c.onFeature)),
                            const SizedBox(height: 4),
                            Text(cup.name, style: t.headline(28, color: c.onFeature)),
                            const SizedBox(height: 10),
                            _Fact(
                              icon: BdIcons.user,
                              text: '${cup.size} ${t.vocab('competitors')}  /  ${formatLabel(t, cup.format)}',
                            ),
                            _Fact(icon: BdIcons.clock, text: cup.starts),
                            _Fact(icon: BdIcons.cup, text: cup.prize),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(
                                  child: GenreMeter(value: filled / cup.size, color: c.onFeature, height: 10),
                                ),
                                const SizedBox(width: 10),
                                Text('$filled/${cup.size} spots', style: t.body(13, color: c.onFeature, bold: true)),
                              ],
                            ),
                            const SizedBox(height: 14),
                            _InverseButton(
                              label: joined ? 'Spot claimed. Tap to give it up' : t.vocab('claim'),
                              icon: joined ? BdIcons.check : BdIcons.plus,
                              filled: !joined,
                              onTap: () {
                                controller.toggleJoin(cup.id);
                                showToast(context, joined ? 'Spot released.' : 'You are in. See you in the bracket.');
                              },
                            ),
                            const SizedBox(height: 10),
                            _InverseButton(
                              label: 'View bracket',
                              icon: BdIcons.chevron,
                              filled: false,
                              onTap: () => context.go('/cups/bracket/${cup.id}'),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      const SectionHeader('Format'),
                      Wrap(
                        spacing: 8,
                        children: [
                          for (final f in TournamentFormat.values)
                            GenreChip(
                              label: formatLabel(t, f),
                              selected: f == format,
                              onTap: () => controller.setFormat(f.index),
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(_formatBlurb(t, format), style: t.body(14, color: c.textMuted)),
                      const CommunityCups(),
                      const SectionHeader('Upcoming'),
                      if (upcoming.isEmpty)
                        Text(
                          'Nothing scheduled in this format yet. Host one below.',
                          style: t.body(14, color: c.textMuted),
                        ),
                      for (final (i, cupItem) in upcoming.indexed)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: _UpcomingRow(
                            cup: cupItem,
                            seed: i,
                            joined: game.joined.contains(cupItem.id),
                            onOpen: () => context.go('/cups/bracket/${cupItem.id}'),
                            onToggle: () => controller.toggleJoin(cupItem.id),
                          ),
                        ),
                      const SizedBox(height: 14),
                      GenreButton(
                        label: t.vocab('host'),
                        icon: BdIcons.plus,
                        expand: true,
                        onPressed: () => _showHostSheet(context, initial: format),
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

class _Fact extends StatelessWidget {
  const _Fact({required this.icon, required this.text});
  final BdIcons icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final t = context.gt;
    final c = t.colors;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          BdIcon(icon, size: 16, color: c.onFeature),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text, style: t.body(14, color: c.onFeature, medium: true)),
          ),
        ],
      ),
    );
  }
}

/// Button for use on the feature surface, where the normal accent fill may
/// be the same colour as the panel.
class _InverseButton extends StatelessWidget {
  const _InverseButton({required this.label, required this.icon, required this.filled, required this.onTap});
  final String label;
  final BdIcons icon;
  final bool filled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.gt;
    final c = t.colors;
    final fg = filled ? c.feature : c.onFeature;
    final shape = t.chipShape;
    return Semantics(
      container: true,
      button: true,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: filled ? c.onFeature : Colors.transparent,
        shape: shape is OutlinedBorder ? shape.copyWith(side: BorderSide(color: c.onFeature, width: 2)) : shape,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            Fx.tap(context);
            onTap();
          },
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  BdIcon(icon, size: 18, color: fg),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      t.button.uppercase ? label.toUpperCase() : label,
                      textAlign: TextAlign.center,
                      style: t.label(14, color: fg),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _UpcomingRow extends StatelessWidget {
  const _UpcomingRow({
    required this.cup,
    required this.seed,
    required this.joined,
    required this.onOpen,
    required this.onToggle,
  });

  final Tournament cup;
  final int seed;
  final bool joined;
  final VoidCallback onOpen;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final t = context.gt;
    final c = t.colors;
    final filled = cup.filled + (joined ? 1 : 0);
    return GenrePanel(
      seed: seed + 10,
      glass: false,
      ornaments: false,
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
      semanticLabel: '${cup.name}. Open bracket',
      onTap: onOpen,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(cup.hosted ? '${cup.name}  (yours)' : cup.name, style: t.label(16)),
                const SizedBox(height: 3),
                Text('${cup.starts}  /  ${cup.prize}', style: t.body(13, color: c.textMuted)),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(child: GenreMeter(value: filled / cup.size, height: 6)),
                    const SizedBox(width: 8),
                    Text('$filled/${cup.size}', style: t.body(12, color: c.textMuted, bold: true)),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          GenreIconButton(
            icon: joined ? BdIcons.check : BdIcons.plus,
            label: joined ? 'Give up spot in ${cup.name}' : 'Claim a spot in ${cup.name}',
            filled: joined,
            onPressed: onToggle,
          ),
        ],
      ),
    );
  }
}

Future<void> _showHostSheet(BuildContext context, {required TournamentFormat initial}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _HostSheet(initial: initial),
  );
}

class _HostSheet extends ConsumerStatefulWidget {
  const _HostSheet({required this.initial});
  final TournamentFormat initial;

  @override
  ConsumerState<_HostSheet> createState() => _HostSheetState();
}

class _HostSheetState extends ConsumerState<_HostSheet> {
  static const _starts = ['Tonight 9:00 PM', 'Tomorrow 8:00 PM', 'Sat 10:00 PM'];
  final _name = TextEditingController();
  late TournamentFormat _format = widget.initial;
  int _size = 8;
  String _start = _starts.first;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _create() {
    final name = _name.text.trim();
    if (name.length < 3) {
      setState(() => _error = 'Give it a name (3 characters or more).');
      return;
    }
    final game = ref.read(gameProvider.notifier);
    game.hostTournament(name: name, format: _format, size: _size, starts: _start, prize: '${_size * 125} RP');
    game.setFormat(_format.index);
    Navigator.of(context).pop();
    showToast(context, '$name is on the board. You have the first spot.');
  }

  @override
  Widget build(BuildContext context) {
    final t = context.gt;
    final c = t.colors;
    Widget title(String s) => Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 4),
      child: Text(s.toUpperCase(), style: t.label(13, color: c.textMuted)),
    );
    return Padding(
      // Keep the form above the keyboard.
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(t.vocab('host').toUpperCase(), style: t.headline(26)),
              title('Name'),
              TextField(
                controller: _name,
                style: t.body(16),
                maxLength: 28,
                textCapitalization: TextCapitalization.words,
                onChanged: (_) {
                  if (_error != null) setState(() => _error = null);
                },
                decoration: InputDecoration(
                  hintText: 'e.g. Friday Night ${t.vocab('venue')}',
                  errorText: _error,
                  errorStyle: t.body(13, color: c.danger, bold: true),
                  counterStyle: t.body(12, color: c.textMuted),
                ),
              ),
              title('Format'),
              Wrap(
                spacing: 8,
                children: [
                  for (final f in TournamentFormat.values)
                    GenreChip(
                      label: formatLabel(t, f),
                      selected: f == _format,
                      onTap: () => setState(() => _format = f),
                    ),
                ],
              ),
              title('Size'),
              Wrap(
                spacing: 8,
                children: [
                  for (final n in const [8, 16])
                    GenreChip(
                      label: '$n ${t.vocab('competitors')}',
                      selected: n == _size,
                      onTap: () => setState(() => _size = n),
                    ),
                ],
              ),
              title('Starts'),
              Wrap(
                spacing: 8,
                children: [
                  for (final s in _starts)
                    GenreChip(label: s, selected: s == _start, onTap: () => setState(() => _start = s)),
                ],
              ),
              const SizedBox(height: 20),
              GenreButton(label: 'Create cup', icon: BdIcons.cup, expand: true, big: true, onPressed: _create),
            ],
          ),
        ),
      ),
    );
  }
}
