import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../widgets/painters.dart';
import 'genre.dart';
import 'genre_theme.dart';

/// ROCK: grunge stage. Torn paper, photocopy grain, tape and pins.
const _colors = GenreColors(
  bg: Color(0xFF0D0D0D),
  card: Color(0xFF1B1A18),
  cardAlt: Color(0xFF262422),
  feature: Color(0xFFEDE6D6),
  onFeature: Color(0xFF0D0D0D),
  accent: Color(0xFFC1121F),
  onAccent: Color(0xFFF7F2E7),
  accentText: Color(0xFFFF5964),
  secondary: Color(0xFF6B6B6B),
  highlight: Color(0xFFEDE6D6),
  text: Color(0xFFEDE6D6),
  textMuted: Color(0xFFABA69B),
  border: Color(0xFF6B6B6B),
  danger: Color(0xFFFF5964),
);

class _RockDecor extends GenreDecor {
  const _RockDecor();

  @override
  CustomPainter backdrop(GenreColors c, double beat) =>
      CompositePainter([FillPainter(c.bg), GrainPainter(c.text.withValues(alpha: 0.16), seed: 3)]);

  @override
  ShapeBorder panelShape(double radius, int seed) => TornBorder(seed: seed);

  @override
  CustomPainter? panelOverlay(GenreColors c, PanelKind kind, int seed) => GrainPainter(
    (kind == PanelKind.feature ? c.onFeature : c.text).withValues(alpha: kind == PanelKind.feature ? 0.22 : 0.12),
    seed: seed + 20,
    density: 0.004,
  );

  @override
  CustomPainter? panelOrnament(GenreColors c, PanelKind kind, int seed) => TapeAndPinPainter(
    tape: c.secondary,
    pin: const Color(0xFFBFC3C7),
    seed: seed,
    showPin: kind == PanelKind.feature,
  );

  @override
  BorderSide panelBorder(GenreColors c, PanelKind kind, double beat) =>
      kind == PanelKind.feature ? BorderSide.none : BorderSide(color: c.border.withValues(alpha: 0.6), width: 1);

  @override
  List<BoxShadow> panelGlow(GenreColors c, PanelKind kind, double beat) => const [
    BoxShadow(color: Color(0x99000000), blurRadius: 0, offset: Offset(3, 4)),
  ];

  @override
  CustomPainter tabBar(GenreColors c, double beat) => CompositePainter([
    ShapeFillPainter(const TornBorder(seed: 77, depth: 5), c.accent, inset: const EdgeInsets.only(bottom: -12)),
    ShapeFillPainter(const TornBorder(seed: 78, depth: 4), c.card, inset: const EdgeInsets.only(top: 4, bottom: -12)),
    GrainPainter(c.text.withValues(alpha: 0.1), seed: 9, density: 0.004),
  ]);

  @override
  CustomPainter celebration(GenreColors c, double t) =>
      GuitarSmashPainter(body: c.accent, neck: c.feature, spark: c.highlight, t: t);

  @override
  String get celebrationName => 'Smashed guitar';

  @override
  TapStyle get tapStyle => TapStyle.crack;
}

const _condensed = TextStyle(fontFamily: 'Roboto Condensed');

final GenreTheme rockTheme = GenreTheme(
  genre: Genre.rock,
  title: 'ROCK',
  blurb: 'Grunge stage',
  colors: _colors,
  radius: 2,
  decor: const _RockDecor(),
  pulseBpm: 120,
  haptics: HapticStyle.heavyShake,
  fonts: GenreFonts(
    headline: GoogleFonts.metalMania(),
    label: GoogleFonts.oswald(fontWeight: FontWeight.w600),
    number: GoogleFonts.oswald(fontWeight: FontWeight.w600),
    tagline: GoogleFonts.metalMania(),
    // Roboto Condensed is not in the google_fonts catalogue; it is bundled
    // through the `fonts:` section of pubspec.yaml instead.
    body: _condensed.copyWith(fontWeight: FontWeight.w400),
    bodyMedium: _condensed.copyWith(fontWeight: FontWeight.w500),
    bodyBold: _condensed.copyWith(fontWeight: FontWeight.w700),
    taglineTilt: 0.03,
    labelSpacing: 1.2,
    headlineSpacing: 0.5,
    headlineScale: 1.06,
  ),
  button: const GenreButtonSpec(shape: TornBorder(seed: 40, depth: 3, step: 8), outlineWidth: 2),
  motion: const GenreMotion(
    fast: Duration(milliseconds: 80),
    medium: Duration(milliseconds: 160),
    slow: Duration(milliseconds: 300),
    curve: Curves.easeOutExpo,
    emphasis: Curves.elasticOut,
    shake: 9,
    tilt: 0.012,
  ),
  vocab: const Vocab(
    reactions: ['HORNS UP', 'ENCORE', 'MOSH'],
    judgeCategories: ['Technique', 'Energy', 'Tone', 'Showmanship'],
    subGenres: ['Punk', 'Metal', 'Grunge', 'Classic'],
    words: {
      'competitor': 'Shredder',
      'competitors': 'Shredders',
      'unit': 'riff',
      'units': 'Riffs',
      'battle': 'Face-Off',
      'battles': 'Face-Offs',
      'verb': 'shred',
      'pass': 'Drop the Solo',
      'rematch': 'Encore',
      'onNow': 'ON STAGE',
      'upNext': 'SIDE STAGE',
      'crew': 'Band',
      'track': 'Backing Track',
      'tracks': 'Backing Tracks',
      'vault': 'Riff Locker',
      'venue': 'Stage',
      'headline': 'WHO OWNS THE STAGE?',
      'tagline': 'louder than last night',
      'arenaTag': 'turn it up or go home',
      'winner': 'BLEW THE ROOF OFF',
      'champion': 'LAST BAND STANDING',
      'quick': 'Quick Face-Off',
      'callOut': 'Call Someone Out',
      'trackOfNight': 'Track of the Night',
      'battleOnIt': 'Shred on it',
      'crowd': 'Pit Energy',
      'calledIt': 'for calling it',
      'enter': 'Hit the Stage',
      'claim': 'Claim a Spot',
      'host': 'Host Your Own',
      'mute': 'Mute',
      'tabTracks': 'Riffs',
    },
  ),
);
