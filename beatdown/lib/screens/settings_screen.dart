import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../online/matchmaking.dart';
import '../state/core_providers.dart';
import '../state/extras.dart';
import '../widgets/genre_switcher.dart';
import '../widgets/genre_widgets.dart';
import '../widgets/tutorial.dart';

/// Sound, feel, recording, account and blocked players.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.gt;
    final c = t.colors;
    final e = ref.watch(extrasProvider);
    final ctl = ref.read(extrasProvider.notifier);
    final data = ref.watch(genreDataProvider);

    Widget toggle(String label, String note, bool value, ValueChanged<bool> onChanged) => MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: t.body(15, medium: true)),
                  Text(note, style: t.body(12, color: c.textMuted)),
                ],
              ),
            ),
            Switch(value: value, activeTrackColor: c.accent, activeThumbColor: c.onAccent, onChanged: onChanged),
          ],
        ),
      ),
    );

    Widget volume(String label, double value, ValueChanged<double> onChanged) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: Text(label, style: t.body(15, medium: true))),
            Text('${(value * 100).round()}%', style: t.number(14, color: c.accentText)),
          ],
        ),
        Slider(
          value: value,
          divisions: 10,
          semanticFormatterCallback: (v) => '$label ${(v * 100).round()} percent',
          activeColor: c.accent,
          inactiveColor: c.border,
          onChanged: onChanged,
        ),
      ],
    );

    return GenreScaffold(
      child: Column(
        children: [
          GenreTopBar(title: 'SETTINGS', switcher: false, onBack: () => Navigator.of(context).pop()),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
              children: [
                const SectionHeader('Sound'),
                GenrePanel(
                  seed: 1,
                  ornaments: false,
                  child: Column(
                    children: [
                      volume('Music', e.musicVolume, (v) => ctl.update((x) => x.copyWith(musicVolume: v))),
                      volume('Effects', e.sfxVolume, (v) {
                        ctl.update((x) => x.copyWith(sfxVolume: v));
                        ref.read(sfxProvider)(Sfx.hit);
                      }),
                    ],
                  ),
                ),
                const SectionHeader('Feel'),
                GenrePanel(
                  seed: 2,
                  ornaments: false,
                  child: Column(
                    children: [
                      toggle(
                        'Haptics',
                        'Taps and hits you can feel.',
                        e.haptics,
                        (v) => ctl.update((x) => x.copyWith(haptics: v)),
                      ),
                      toggle(
                        'Reduce motion',
                        'Fewer bursts, slides and intro animation.',
                        e.reduceMotion,
                        (v) => ctl.update((x) => x.copyWith(reduceMotion: v)),
                      ),
                    ],
                  ),
                ),
                const SectionHeader('Battles'),
                GenrePanel(
                  seed: 3,
                  ornaments: false,
                  child: Column(
                    children: [
                      toggle(
                        'Record my verses',
                        'Uses the microphone during your turn so you can play it back. Takes stay on this phone.',
                        e.recordVerses,
                        (v) => ctl.update((x) => x.copyWith(recordVerses: v)),
                      ),
                      toggle(
                        'Call-out alerts',
                        'Tell me when someone calls me out.',
                        e.alerts,
                        (v) => ctl.update((x) => x.copyWith(alerts: v)),
                      ),
                      const SizedBox(height: 6),
                      GenreButton(
                        label: 'Replay the tutorial',
                        icon: BdIcons.refresh,
                        kind: ButtonKind.secondary,
                        expand: true,
                        compact: true,
                        onPressed: () => showTutorial(context, ref),
                      ),
                    ],
                  ),
                ),
                const SectionHeader('Account', trailing: SampleTag()),
                GenrePanel(
                  seed: 4,
                  ornaments: false,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        e.signedIn ? 'Signed in as ${data.user.handle}' : 'Playing as a guest',
                        style: t.body(15, medium: true),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        e.signedIn
                            ? 'Your record would sync across devices here.'
                            : 'Sign in to keep your record and battle real people.',
                        style: t.body(12, color: c.textMuted),
                      ),
                      const SizedBox(height: 10),
                      GenreButton(
                        label: e.signedIn ? 'Sign out' : 'Sign in',
                        icon: BdIcons.user,
                        kind: e.signedIn ? ButtonKind.secondary : ButtonKind.primary,
                        expand: true,
                        compact: true,
                        onPressed: () {
                          ctl.update((x) => x.copyWith(signedIn: !x.signedIn));
                          showToast(context, e.signedIn ? 'Signed out.' : 'Signed in (sample account).');
                        },
                      ),
                    ],
                  ),
                ),
                const SectionHeader('Blocked players'),
                GenrePanel(
                  seed: 5,
                  ornaments: false,
                  child: e.blocked.isEmpty
                      ? Text('Nobody blocked.', style: t.body(14, color: c.textMuted))
                      : Column(
                          children: [
                            for (final id in e.blocked)
                              Row(
                                children: [
                                  Expanded(child: Text(data.competitor(id).name, style: t.body(15, medium: true))),
                                  TextButton(
                                    style: TextButton.styleFrom(
                                      foregroundColor: c.accentText,
                                      minimumSize: const Size(44, 44),
                                    ),
                                    onPressed: () => ctl.block(id),
                                    child: Text('Unblock ${data.competitor(id).name}'),
                                  ),
                                ],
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
