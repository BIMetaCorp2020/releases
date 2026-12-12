import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/extras_data.dart';
import '../state/core_providers.dart';
import '../state/extras.dart';
import '../widgets/genre_widgets.dart';
import 'matchmaking.dart';

/// Cups hosted by other players, with a join toggle. Sample data for now.
class CommunityCups extends ConsumerWidget {
  const CommunityCups({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.gt;
    final c = t.colors;
    final data = ref.watch(genreDataProvider);
    final extras = ref.watch(extrasProvider);
    final cups = sampleCommunityCups(data).where((cup) => !extras.blocked.contains(cup.hostId)).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader('Community cups', trailing: SampleTag()),
        for (final (i, cup) in cups.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Builder(
              builder: (context) {
                final joined = extras.communityJoined.contains(cup.id);
                final filled = cup.filled + (joined ? 1 : 0);
                return GenrePanel(
                  seed: i + 20,
                  glass: false,
                  ornaments: false,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(cup.name, style: t.label(16), maxLines: 1, overflow: TextOverflow.ellipsis),
                            const SizedBox(height: 3),
                            Text(
                              'Hosted by ${data.competitor(cup.hostId).name}  /  ${cup.starts}',
                              style: t.body(12, color: c.textMuted),
                            ),
                            const SizedBox(height: 6),
                            GenreMeter(value: filled / cup.size, height: 6),
                            const SizedBox(height: 3),
                            Text('$filled/${cup.size} spots', style: t.body(12, color: c.textMuted, bold: true)),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      GenreButton(
                        label: joined ? 'Leave ${cup.name}' : 'Join ${cup.name}',
                        display: joined ? 'In' : 'Join',
                        icon: joined ? BdIcons.check : BdIcons.plus,
                        kind: joined ? ButtonKind.secondary : ButtonKind.primary,
                        compact: true,
                        onPressed: () {
                          ref.read(extrasProvider.notifier).joinCommunity(cup.id);
                          showToast(context, joined ? 'Gave up your spot in ${cup.name}.' : 'You are in ${cup.name}.');
                        },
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
