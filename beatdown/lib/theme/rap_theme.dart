import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../widgets/painters.dart';
import 'genre.dart';
import 'genre_theme.dart';

/// RAP: spray paint garage. Flat colours only, no gradients.
const _colors = GenreColors(
  bg: Color(0xFF0B0B0C),
  card: Color(0xFF141412),
  cardAlt: Color(0xFF1F1F1C),
  feature: Color(0xFFFFD60A),
  onFeature: Color(0xFF0B0B0C),
  accent: Color(0xFFFFD60A),
  onAccent: Color(0xFF0B0B0C),
  accentText: Color(0xFFFFD60A),
  secondary: Color(0xFFF2F2EE),
  highlight: Color(0xFFFFD60A),
  text: Color(0xFFF2F2EE),
  textMuted: Color(0xFFA9A9A0),
  border: Color(0xFF2E2E29),
  danger: Color(0xFFFF5A47),
);

class _RapDecor extends GenreDecor {
  const _RapDecor();

  @override
  CustomPainter backdrop(GenreColors c, double beat) => CompositePainter([
    FillPainter(c.bg),
    SprayDotsPainter(c.accent.withValues(alpha: 0.5), seed: 4, clusters: 3, dots: 110),
  ]);

  @override
  ShapeBorder panelShape(double radius, int seed) =>
      RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius));

  @override
  CustomPainter? panelOverlay(GenreColors c, PanelKind kind, int seed) => kind == PanelKind.feature
      ? SprayDotsPainter(c.onFeature.withValues(alpha: 0.28), seed: seed + 2, clusters: 2, dots: 60, spread: 0.5)
      : null;

  @override
  CustomPainter? panelOrnament(GenreColors c, PanelKind kind, int seed) =>
      kind == PanelKind.feature ? DripPainter(c.feature, seed: seed + 1) : null;

  @override
  BorderSide panelBorder(GenreColors c, PanelKind kind, double beat) =>
      kind == PanelKind.feature ? BorderSide.none : BorderSide(color: c.border, width: 1.5);

  @override
  CustomPainter? topStripe(GenreColors c) => HazardTapePainter(c.accent, c.bg);

  @override
  double get topStripeHeight => 10;

  @override
  CustomPainter tabBar(GenreColors c, double beat) => DashedTopPainter(c.card, c.accent);

  @override
  CustomPainter? timerGlow(GenreColors c, double beat, bool warning) => SprayDotsPainter(
    (warning ? c.danger : c.accent).withValues(alpha: 0.6),
    seed: 12,
    clusters: 1,
    dots: 150,
    spread: 0.5,
  );

  @override
  CustomPainter celebration(GenreColors c, double t) => SplatterPainter(c.accent, t);

  @override
  String get celebrationName => 'Paint splatter';

  @override
  TapStyle get tapStyle => TapStyle.spray;
}

final GenreTheme rapTheme = GenreTheme(
  genre: Genre.rap,
  title: 'RAP',
  blurb: 'Spray paint garage',
  colors: _colors,
  radius: 3,
  decor: const _RapDecor(),
  pulseBpm: 90,
  haptics: HapticStyle.heavy,
  fonts: GenreFonts(
    headline: GoogleFonts.rubikSprayPaint(),
    label: GoogleFonts.blackOpsOne(),
    number: GoogleFonts.blackOpsOne(),
    tagline: GoogleFonts.permanentMarker(),
    body: GoogleFonts.spaceGrotesk(fontWeight: FontWeight.w400),
    bodyMedium: GoogleFonts.spaceGrotesk(fontWeight: FontWeight.w500),
    bodyBold: GoogleFonts.spaceGrotesk(fontWeight: FontWeight.w700),
    taglineTilt: -0.045,
    labelSpacing: 0.8,
    headlineScale: 0.94,
  ),
  button: const GenreButtonSpec(
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(3))),
    hardShadow: Offset(4, 4),
    outlineWidth: 2,
  ),
  motion: const GenreMotion(
    fast: Duration(milliseconds: 90),
    medium: Duration(milliseconds: 180),
    slow: Duration(milliseconds: 340),
    curve: Curves.easeOutCubic,
    emphasis: Curves.easeOutBack,
  ),
  vocab: const Vocab(
    reactions: ['BARS', 'HEAT', 'OOOH'],
    judgeCategories: ['Punchlines', 'Flow', 'Delivery', 'Crowd Control'],
    subGenres: ['Boom Bap', 'Trap', 'Drill', 'G-Funk', 'Grime'],
    words: {
      'competitor': 'MC',
      'competitors': 'MCs',
      'unit': 'bar',
      'units': 'Bars',
      'battle': 'Battle',
      'battles': 'Battles',
      'verb': 'spit',
      'pass': 'Pass the Mic',
      'rematch': 'Rewind',
      'onNow': 'ON THE MIC',
      'upNext': 'UP NEXT',
      'crew': 'Crew',
      'track': 'Beat',
      'tracks': 'Beats',
      'vault': 'Beat Vault',
      'venue': 'Cypher',
      'headline': 'WHO RUNS THE CYPHER?',
      'tagline': 'no hooks. just bars.',
      'arenaTag': 'spit or sit down',
      'winner': 'TOOK THE ROUND',
      'champion': 'KING OF THE CYPHER',
      'quick': 'Quick Battle',
      'callOut': 'Call Someone Out',
      'trackOfNight': 'Track of the Night',
      'battleOnIt': 'Battle on it',
      'crowd': 'Crowd Hype',
      'calledIt': 'for calling it',
      'enter': 'Enter the Arena',
      'claim': 'Claim a Spot',
      'host': 'Host Your Own',
      'mute': 'Mute',
      'tabTracks': 'Beats',
    },
  ),
);
