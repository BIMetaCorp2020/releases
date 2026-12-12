# Beatdown

Music battle app for iPhone, built with Flutter. Pick a genre (Rap, R&B, Rock, EDM), choose an
instrumental, battle in timed rounds, let the crowd vote, climb the leaderboard and win cups.

Everything runs on local mock data; there is no backend. All audio is synthesised by
`tools/generate_loops.py`.

```sh
flutter pub get
flutter test
flutter run
```

- `lib/theme/` one `GenreTheme` (ThemeExtension) per genre: colours, fonts, painters, motion, haptics, wording
- `lib/data/` mock competitors, tracks and tournaments per genre
- `lib/audio/` loop playback
- `lib/state/` Riverpod providers, scoring, leaderboard and bracket logic
- `lib/screens/`, `lib/widgets/` screens and shared components

See [TESTFLIGHT.md](TESTFLIGHT.md) for release steps.
