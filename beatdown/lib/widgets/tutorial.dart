import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../state/extras.dart';
import 'genre_widgets.dart';

/// First-run walkthrough: four cards, in the arena's own words.
Future<void> showTutorial(BuildContext context, WidgetRef ref) async {
  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    // Nearly opaque so the lobby does not read through the card.
    barrierColor: GenreTheme.of(context).colors.bg.withValues(alpha: 0.94),
    builder: (_) => const _TutorialDialog(),
  );
  ref.read(extrasProvider.notifier).update((e) => e.copyWith(tutorialSeen: true));
}

class _TutorialDialog extends StatefulWidget {
  const _TutorialDialog();

  @override
  State<_TutorialDialog> createState() => _TutorialDialogState();
}

class _TutorialDialogState extends State<_TutorialDialog> {
  int _step = 0;

  @override
  Widget build(BuildContext context) {
    final t = context.gt;
    final c = t.colors;
    final v = t.vocab;
    final steps = [
      (
        BdIcons.disc,
        'Pick your ${v('tabTracks').toLowerCase()}',
        'Every ${v('battle').toLowerCase()} runs over an instrumental. Choose one, or let the lobby pick.',
      ),
      (
        BdIcons.target,
        'Stay on the beat',
        'When you have the stage, tap the pad as the ring lands. Perfect hits and combos lift the crowd.',
      ),
      (
        BdIcons.hands,
        'The crowd decides',
        'After both sides go, vote for who took it. Judges score four categories, the crowd adds the rest.',
      ),
      (
        BdIcons.ranks,
        'Climb',
        'Best of three. Wins earn RP, move you up the ranks, and carry you through cup brackets.',
      ),
    ];
    final (icon, title, body) = steps[_step];
    final last = _step == steps.length - 1;
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(20),
      child: SingleChildScrollView(
        child: GenrePanel(
          kind: PanelKind.card,
          glass: false,
          seed: 3,
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('HOW IT WORKS  ${_step + 1}/${steps.length}', style: t.label(12, color: c.textMuted)),
              const SizedBox(height: 16),
              AnimatedSwitcher(
                duration: t.motion.medium,
                switchInCurve: t.motion.curve,
                child: Column(
                  key: ValueKey(_step),
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    BdIcon(icon, size: 44, color: c.accentText),
                    const SizedBox(height: 12),
                    Text(title, style: t.headline(26)),
                    const SizedBox(height: 8),
                    Text(body, style: t.body(15, color: c.textMuted)),
                  ],
                ),
              ),
              const SizedBox(height: 22),
              GenreButton(
                label: last ? "Let's go" : 'Next',
                icon: last ? BdIcons.bolt : BdIcons.chevron,
                expand: true,
                onPressed: () => last ? Navigator.of(context).pop() : setState(() => _step++),
              ),
              if (!last) ...[
                const SizedBox(height: 8),
                GenreButton(
                  label: 'Skip',
                  kind: ButtonKind.secondary,
                  expand: true,
                  compact: true,
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
