# Beatdown

Music battle app for iPhone, built with Flutter. Pick a genre (Rap, R&B, Rock, EDM), choose an
instrumental, battle in timed rounds, let the crowd vote, climb the leaderboard and win cups.

Play solo against the roster, pass the phone to a friend, tap the beat pad to win the crowd, and
optionally record your verses.

Everything runs on local mock data; there is no backend. The online features (matchmaking, inbox,
community cups, account) are sample data and say so in the app. All audio is synthesised by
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
- `lib/online/` sample-data online features (matchmaking, inbox, community cups)

See [TESTFLIGHT.md](TESTFLIGHT.md) for release steps and [WIDGET.md](WIDGET.md) for the home screen widget.
