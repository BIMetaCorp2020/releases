import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../widgets/painters.dart';
import 'genre.dart';
import 'genre_theme.dart';

/// EDM: neon rave. Glow, glass and a grid floor that moves with the beat.
const _colors = GenreColors(
  bg: Color(0xFF070B1A),
  card: Color(0xFF101836),
  cardAlt: Color(0xFF18224A),
  feature: Color(0xFF1B1446),
  onFeature: Color(0xFFEAF6FF),
  accent: Color(0xFF00F0FF),
  onAccent: Color(0xFF070B1A),
  accentText: Color(0xFF00F0FF),
  secondary: Color(0xFFFF2BD6),
  highlight: Color(0xFFB6FF00),
  text: Color(0xFFEAF6FF),
  textMuted: Color(0xFFA3B5DA),
  border: Color(0xFF00F0FF),
  danger: Color(0xFFFF4FB0),
);

/// 1 right on the beat, decaying to 0 before the next one.
double _pulse(double beat) => (1 - beat) * (1 - beat);

class _EdmDecor extends GenreDecor {
  const _EdmDecor();

  @override
  CustomPainter backdrop(GenreColors c, double beat) => CompositePainter([
    FillPainter(c.bg),
    RadialGlowPainter(
      c.secondary,
      alignment: const Alignment(0, -1.1),
      radius: 1.0,
      intensity: 0.14 + 0.08 * _pulse(beat),
    ),
    GridFloorPainter(c.accent.withValues(alpha: 0.55), c.secondary, phase: beat),
    ScanlinePainter(c.text.withValues(alpha: 0.035)),
  ]);

  @override
  ShapeBorder panelShape(double radius, int seed) =>
      RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius));

  @override
  CustomPainter? panelOverlay(GenreColors c, PanelKind kind, int seed) =>
      kind == PanelKind.feature ? ScanlinePainter(c.text.withValues(alpha: 0.05), spacing: 3) : null;

  @override
  BorderSide panelBorder(GenreColors c, PanelKind kind, double beat) => BorderSide(
    color: (kind == PanelKind.feature ? c.secondary : c.accent).withValues(alpha: 0.4 + 0.6 * _pulse(beat)),
    width: 1.4,
  );

  @override
  List<BoxShadow> panelGlow(GenreColors c, PanelKind kind, double beat) => [
    BoxShadow(
      color: (kind == PanelKind.feature ? c.secondary : c.accent).withValues(alpha: 0.16 + 0.3 * _pulse(beat)),
      blurRadius: 10 + 14 * _pulse(beat),
    ),
  ];

  @override
  bool get frosted => true;

  @override
  CustomPainter tabBar(GenreColors c, double beat) => FillPainter(
    c.bg.withValues(alpha: 0.92),
    topLine: c.accent.withValues(alpha: 0.5 + 0.5 * _pulse(beat)),
    topLineWidth: 1.5,
    topGlow: 5,
  );

  @override
  CustomPainter? timerGlow(GenreColors c, double beat, bool warning) =>
      RadialGlowPainter(warning ? c.danger : c.accent, radius: 0.7, intensity: 0.2 + 0.25 * _pulse(beat));

  @override
  CustomPainter celebration(GenreColors c, double t) =>
      ConfettiPainter([c.accent, c.secondary, c.highlight, c.text], t);

  @override
  String get celebrationName => 'Confetti';

  @override
  TapStyle get tapStyle => TapStyle.neon;
}

final GenreTheme edmTheme = GenreTheme(
  genre: Genre.edm,
  title: 'EDM',
  blurb: 'Neon rave',
  colors: _colors,
  radius: 14,
  decor: const _EdmDecor(),
  pulseBpm: 128,
  haptics: HapticStyle.rhythmic,
  fonts: GenreFonts(
    headline: GoogleFonts.orbitron(fontWeight: FontWeight.w800),
    label: GoogleFonts.audiowide(),
    number: GoogleFonts.orbitron(fontWeight: FontWeight.w800),
    tagline: GoogleFonts.audiowide(),
    body: GoogleFonts.exo2(fontWeight: FontWeight.w400),
    bodyMedium: GoogleFonts.exo2(fontWeight: FontWeight.w500),
    bodyBold: GoogleFonts.exo2(fontWeight: FontWeight.w700),
    labelSpacing: 1.0,
    headlineSpacing: 1.5,
    headlineScale: 0.8,
    labelScale: 0.9,
  ),
  button: const GenreButtonSpec(
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(12))),
    glow: 16,
  ),
  motion: const GenreMotion(
    fast: Duration(milliseconds: 117),
    medium: Duration(milliseconds: 234),
    slow: Duration(milliseconds: 468),
    curve: Curves.easeOutQuart,
    emphasis: Curves.easeOutBack,
    pulses: true,
  ),
  vocab: const Vocab(
    reactions: ['BASS', 'HANDS UP', 'REWIND'],
    judgeCategories: ['Mixing', 'Track Selection', 'Drops', 'Crowd Energy'],
    subGenres: ['House', 'Dubstep', 'Techno', 'Drum & Bass'],
    words: {
      'competitor': 'DJ',
      'competitors': 'DJs',
      'unit': 'drop',
      'units': 'Drops',
      'battle': 'Clash',
      'battles': 'Clashes',
      'verb': 'mix',
      'pass': 'Drop It',
      'rematch': 'Rewind',
      'onNow': 'ON THE DECKS',
      'upNext': 'CUED UP',
      'crew': 'Duo',
      'track': 'Track',
      'tracks': 'Tracks',
      'vault': 'Track Crate',
      'venue': 'Main Stage',
      'headline': 'WHO OWNS THE DROP?',
      'tagline': 'lights down. levels up.',
      'arenaTag': 'build it. drop it.',
      'winner': 'OWNED THE DROP',
      'champion': 'HEADLINER',
      'quick': 'Quick Clash',
      'callOut': 'Call Someone Out',
      'trackOfNight': 'Track of the Night',
      'battleOnIt': 'Clash on it',
      'crowd': 'Crowd Energy',
      'calledIt': 'for calling it',
      'enter': 'Enter the Arena',
      'claim': 'Claim a Spot',
      'host': 'Host Your Own',
      'mute': 'Mute',
      'tabTracks': 'Tracks',
    },
  ),
);
