import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../widgets/painters.dart';
import 'genre.dart';
import 'genre_theme.dart';

/// R&B: late-night velvet lounge.
const _colors = GenreColors(
  bg: Color(0xFF1A0F1F),
  card: Color(0xFF24152B),
  cardAlt: Color(0xFF2F1C38),
  feature: Color(0xFF34203D),
  onFeature: Color(0xFFF6E9E2),
  accent: Color(0xFFE8B4A0),
  onAccent: Color(0xFF1A0F1F),
  accentText: Color(0xFFE8B4A0),
  secondary: Color(0xFFC08FB3),
  highlight: Color(0xFFF2D6A2),
  text: Color(0xFFF6E9E2),
  textMuted: Color(0xFFC7ADC2),
  border: Color(0x66E8B4A0),
  danger: Color(0xFFFF9A8F),
);

class _RnbDecor extends GenreDecor {
  const _RnbDecor();

  @override
  CustomPainter backdrop(GenreColors c, double beat) => CompositePainter([
    FillPainter(c.bg),
    RadialGlowPainter(c.accent, alignment: const Alignment(0.9, -0.85), radius: 1.1, intensity: 0.16),
    RadialGlowPainter(c.secondary, alignment: const Alignment(-1, 0.9), radius: 1.0, intensity: 0.12),
  ]);

  @override
  ShapeBorder panelShape(double radius, int seed) =>
      RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius));

  @override
  CustomPainter? panelOverlay(GenreColors c, PanelKind kind, int seed) =>
      SatinSheenPainter(c.accent, strength: kind == PanelKind.feature ? 0.2 : 0.08);

  @override
  BorderSide panelBorder(GenreColors c, PanelKind kind, double beat) =>
      BorderSide(color: kind == PanelKind.feature ? c.highlight.withValues(alpha: 0.75) : c.border, width: 0.8);

  @override
  List<BoxShadow> panelGlow(GenreColors c, PanelKind kind, double beat) => kind == PanelKind.feature
      ? [BoxShadow(color: c.accent.withValues(alpha: 0.14), blurRadius: 28, spreadRadius: 1)]
      : const [BoxShadow(color: Color(0x55000000), blurRadius: 18, offset: Offset(0, 8))];

  @override
  CustomPainter tabBar(GenreColors c, double beat) =>
      FillPainter(c.card, topLine: c.highlight.withValues(alpha: 0.6), topLineWidth: 0.8);

  @override
  CustomPainter? timerGlow(GenreColors c, double beat, bool warning) =>
      RadialGlowPainter(warning ? c.danger : c.highlight, radius: 0.72, intensity: 0.42);

  @override
  CustomPainter celebration(GenreColors c, double t) => ShimmerPainter(c.highlight, t);

  @override
  String get celebrationName => 'Gold shimmer';

  @override
  TapStyle get tapStyle => TapStyle.ripple;
}

final GenreTheme rnbTheme = GenreTheme(
  genre: Genre.rnb,
  title: 'R&B',
  blurb: 'Late-night velvet lounge',
  colors: _colors,
  radius: 20,
  decor: const _RnbDecor(),
  pulseBpm: 72,
  haptics: HapticStyle.light,
  fonts: GenreFonts(
    headline: GoogleFonts.playfairDisplay(fontWeight: FontWeight.w700, fontStyle: FontStyle.italic),
    label: GoogleFonts.cormorantGaramond(fontWeight: FontWeight.w700),
    number: GoogleFonts.playfairDisplay(fontWeight: FontWeight.w700, fontStyle: FontStyle.italic),
    tagline: GoogleFonts.playfairDisplay(fontWeight: FontWeight.w400, fontStyle: FontStyle.italic),
    body: GoogleFonts.inter(fontWeight: FontWeight.w400),
    bodyMedium: GoogleFonts.inter(fontWeight: FontWeight.w500),
    bodyBold: GoogleFonts.inter(fontWeight: FontWeight.w700),
    labelSpacing: 1.4,
    labelScale: 1.16,
  ),
  button: const GenreButtonSpec(shape: StadiumBorder(), outlineWidth: 1),
  motion: const GenreMotion(
    fast: Duration(milliseconds: 220),
    medium: Duration(milliseconds: 460),
    slow: Duration(milliseconds: 820),
    curve: Curves.easeInOutSine,
    emphasis: Curves.easeOutQuart,
  ),
  vocab: const Vocab(
    reactions: ['CHILLS', 'RUN IT BACK', 'SANG'],
    judgeCategories: ['Vocals', 'Runs', 'Emotion', 'Stage Presence'],
    subGenres: ['Neo-Soul', 'Slow Jam', '90s', 'Alt R&B'],
    words: {
      'competitor': 'Singer',
      'competitors': 'Singers',
      'unit': 'verse',
      'units': 'Verses',
      'battle': 'Sing-Off',
      'battles': 'Sing-Offs',
      'verb': 'sing',
      'pass': 'Hit the High Note',
      'rematch': 'Run It Back',
      'onNow': 'IN THE SPOTLIGHT',
      'upNext': 'WAITING IN THE WINGS',
      'crew': 'Duet',
      'track': 'Instrumental',
      'tracks': 'Instrumentals',
      'vault': 'The Songbook',
      'venue': 'Lounge',
      'headline': 'Who owns the room tonight?',
      'tagline': 'dim the lights. take your time.',
      'arenaTag': 'sing it like you mean it',
      'winner': 'STOLE THE ROOM',
      'champion': 'VOICE OF THE LOUNGE',
      'quick': 'Quick Sing-Off',
      'callOut': 'Call Someone Out',
      'trackOfNight': 'Track of the Night',
      'battleOnIt': 'Sing on it',
      'crowd': 'Room Temperature',
      'calledIt': 'for calling it',
      'enter': 'Take the Stage',
      'claim': 'Claim a Spot',
      'host': 'Host Your Own',
      'mute': 'Mute',
      'tabTracks': 'Songs',
    },
  ),
);
