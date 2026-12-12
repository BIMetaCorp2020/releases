import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/genre_data.dart';
import '../state/core_providers.dart';
import '../theme/themes.dart';
import '../widgets/genre_switcher.dart';
import '../widgets/genre_widgets.dart';

/// First launch: pick an arena. Tapping a card previews its sound and swaps
/// the screen into its theme; "Enter" commits.
class GenreSelectScreen extends ConsumerStatefulWidget {
  const GenreSelectScreen({super.key});

  @override
  ConsumerState<GenreSelectScreen> createState() => _GenreSelectScreenState();
}

class _GenreSelectScreenState extends ConsumerState<GenreSelectScreen> {
  Genre? _preview;

  void _tap(Genre g) {
    setState(() => _preview = g);
    ref.read(audioProvider.notifier).play(dataFor(g).tracks.first);
  }

  void _enter(Genre g) {
    ref.read(audioProvider.notifier).stop();
    ref.read(genreProvider.notifier).select(g);
  }

  @override
  Widget build(BuildContext context) {
    final preview = _preview;
    return AnimatedTheme(
      data: themeDataFor(preview ?? Genre.rap),
      duration: const Duration(milliseconds: 450),
      child: Builder(
        builder: (context) {
          final t = context.gt;
          return GenreScaffold(
            child: LayoutBuilder(
              builder: (context, box) => SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: box.maxHeight),
                  child: IntrinsicHeight(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              BdIcon(BdIcons.mic, color: t.colors.accentText, size: 22),
                              const SizedBox(width: 6),
                              Text('BEATDOWN', style: t.label(15, color: t.colors.accentText)),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Semantics(
                            header: true,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text('PICK YOUR ARENA', maxLines: 1, style: t.headline(36)),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            preview == null
                                ? 'Tap a card to hear it.'
                                : 'Sounds right? Step in. You can switch any time.',
                            style: t.body(14, color: t.colors.textMuted),
                          ),
                          const SizedBox(height: 12),
                          for (final g in Genre.values) ...[
                            Expanded(
                              flex: g == preview ? 4 : 3,
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(minHeight: 112),
                                child: GenreCard(
                                  genre: g,
                                  selected: g == preview,
                                  onTap: () => _tap(g),
                                  footer: g == preview
                                      ? Theme(
                                          data: themeDataFor(g),
                                          child: Builder(
                                            builder: (context) => GenreButton(
                                              label: 'Enter the ${themeFor(g).vocab('venue')}',
                                              icon: BdIcons.bolt,
                                              compact: true,
                                              big: true,
                                              onPressed: () => _enter(g),
                                            ),
                                          ),
                                        )
                                      : null,
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
