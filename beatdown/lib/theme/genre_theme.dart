import 'dart:ui' show lerpDouble;

import 'package:material_ui/material_ui.dart';

import 'genre.dart';

/// How a genre "feels" in the hand.
enum HapticStyle { heavy, light, heavyShake, rhythmic }

/// Which kind of panel is being drawn.
enum PanelKind { card, feature }

@immutable
class GenreColors {
  const GenreColors({
    required this.bg,
    required this.card,
    required this.cardAlt,
    required this.feature,
    required this.onFeature,
    required this.accent,
    required this.onAccent,
    required this.accentText,
    required this.secondary,
    required this.highlight,
    required this.text,
    required this.textMuted,
    required this.border,
    required this.danger,
  });

  /// Screen background.
  final Color bg;

  /// Regular card surface and a slightly raised variant.
  final Color card;
  final Color cardAlt;

  /// Hero panel surface (yellow slab, satin, torn paper, glass) and text on it.
  final Color feature;
  final Color onFeature;

  /// Primary fill colour (buttons, bars) and the text colour that sits on it.
  final Color accent;
  final Color onAccent;

  /// Accent tuned for use as *text* on [bg] / [card] (always >= 4.5:1).
  final Color accentText;

  /// Second competitor / secondary decoration colour.
  final Color secondary;

  /// Sparkle colour for small highlights (LIVE tags, streaks).
  final Color highlight;

  final Color text;
  final Color textMuted;
  final Color border;

  /// Warning colour (timer under 10s, destructive actions).
  final Color danger;

  static GenreColors lerp(GenreColors a, GenreColors b, double t) => GenreColors(
    bg: Color.lerp(a.bg, b.bg, t)!,
    card: Color.lerp(a.card, b.card, t)!,
    cardAlt: Color.lerp(a.cardAlt, b.cardAlt, t)!,
    feature: Color.lerp(a.feature, b.feature, t)!,
    onFeature: Color.lerp(a.onFeature, b.onFeature, t)!,
    accent: Color.lerp(a.accent, b.accent, t)!,
    onAccent: Color.lerp(a.onAccent, b.onAccent, t)!,
    accentText: Color.lerp(a.accentText, b.accentText, t)!,
    secondary: Color.lerp(a.secondary, b.secondary, t)!,
    highlight: Color.lerp(a.highlight, b.highlight, t)!,
    text: Color.lerp(a.text, b.text, t)!,
    textMuted: Color.lerp(a.textMuted, b.textMuted, t)!,
    border: Color.lerp(a.border, b.border, t)!,
    danger: Color.lerp(a.danger, b.danger, t)!,
  );
}

/// Base text styles (family + weight only). Size and colour are applied by
/// the helpers on [GenreTheme].
@immutable
class GenreFonts {
  const GenreFonts({
    required this.headline,
    required this.label,
    required this.tagline,
    required this.number,
    required this.body,
    required this.bodyMedium,
    required this.bodyBold,
    this.taglineTilt = 0,
    this.labelSpacing = 1,
    this.headlineSpacing = 0,
    this.headlineScale = 1,
    this.labelScale = 1,
  });

  final TextStyle headline;
  final TextStyle label;
  final TextStyle tagline;
  final TextStyle number;
  final TextStyle body;
  final TextStyle bodyMedium;
  final TextStyle bodyBold;

  /// Rotation (radians) applied to taglines.
  final double taglineTilt;
  final double labelSpacing;
  final double headlineSpacing;

  /// Optical size corrections so every family reads at the same visual size.
  final double headlineScale;
  final double labelScale;
}

@immutable
class GenreMotion {
  const GenreMotion({
    required this.fast,
    required this.medium,
    required this.slow,
    required this.curve,
    required this.emphasis,
    this.shake = 0,
    this.tilt = 0,
    this.pulses = false,
  });

  final Duration fast;
  final Duration medium;
  final Duration slow;
  final Curve curve;

  /// Curve for "big moment" entrances (winner banner, podium).
  final Curve emphasis;

  /// Screen-shake amplitude in logical pixels on big moments (0 = none).
  final double shake;

  /// Max rotation (radians) applied to panels for a hand-placed look.
  final double tilt;

  /// Whether outlines pulse in time with the BPM.
  final bool pulses;
}

@immutable
class GenreButtonSpec {
  const GenreButtonSpec({
    required this.shape,
    this.height = 52,
    this.uppercase = true,
    this.fontSize = 16,
    this.hardShadow,
    this.glow = 0,
    this.outlineWidth = 1.5,
  });

  final ShapeBorder shape;
  final double height;
  final bool uppercase;
  final double fontSize;

  /// Solid offset "sticker" shadow (no blur).
  final Offset? hardShadow;

  /// Neon glow blur radius (0 = none).
  final double glow;
  final double outlineWidth;
}

/// The genre's words. Screens never hardcode genre wording; they look it up
/// here by key.
@immutable
class Vocab {
  const Vocab({required this.words, required this.reactions, required this.judgeCategories, required this.subGenres});

  final Map<String, String> words;

  /// Three crowd reactions.
  final List<String> reactions;

  /// Four judging categories.
  final List<String> judgeCategories;
  final List<String> subGenres;

  /// Keys every genre must define.
  static const requiredKeys = <String>[
    'competitor',
    'competitors',
    'unit',
    'units',
    'battle',
    'battles',
    'verb',
    'pass',
    'rematch',
    'onNow',
    'upNext',
    'crew',
    'track',
    'tracks',
    'vault',
    'venue',
    'headline',
    'tagline',
    'arenaTag',
    'winner',
    'champion',
    'quick',
    'callOut',
    'trackOfNight',
    'battleOnIt',
    'crowd',
    'calledIt',
    'enter',
    'claim',
    'host',
    'mute',
    'tabTracks',
  ];

  String call(String key) {
    assert(words.containsKey(key), 'Missing vocab key "$key"');
    return words[key] ?? key;
  }
}

/// Painters and shapes a genre decorates the app with. Implemented once per
/// genre; shared widgets call into it so screens stay genre-agnostic.
/// How the genre answers a touch on screen.
enum TapStyle { spray, ripple, crack, neon }

abstract class GenreDecor {
  const GenreDecor();

  /// Painted behind every screen. [beat] runs 0..1 once per beat.
  CustomPainter backdrop(GenreColors c, double beat);

  /// Outline shape of panels. [seed] varies hand-made shapes.
  ShapeBorder panelShape(double radius, int seed);

  /// Painted on top of a panel's surface, clipped to its shape.
  CustomPainter? panelOverlay(GenreColors c, PanelKind kind, int seed) => null;

  /// Painted over a panel without clipping (tape, pins, drips).
  CustomPainter? panelOrnament(GenreColors c, PanelKind kind, int seed) => null;

  BorderSide panelBorder(GenreColors c, PanelKind kind, double beat);

  List<BoxShadow> panelGlow(GenreColors c, PanelKind kind, double beat) => const [];

  /// Blur panels' backgrounds (frosted glass).
  bool get frosted => false;

  /// Strip painted across the top of each screen, and its height.
  CustomPainter? topStripe(GenreColors c) => null;
  double get topStripeHeight => 0;

  /// Background + top edge of the tab bar.
  CustomPainter tabBar(GenreColors c, double beat);

  /// Painted behind the round timer.
  CustomPainter? timerGlow(GenreColors c, double beat, bool warning) => null;

  /// Full-screen champion celebration, [t] runs 0..1.
  CustomPainter celebration(GenreColors c, double t);

  /// Short name of the celebration (for semantics).
  String get celebrationName;

  /// Burst drawn under a finger wherever the screen is touched.
  TapStyle get tapStyle;
}

@immutable
class GenreTheme extends ThemeExtension<GenreTheme> {
  const GenreTheme({
    required this.genre,
    required this.title,
    required this.blurb,
    required this.colors,
    required this.fonts,
    required this.radius,
    required this.decor,
    required this.button,
    required this.motion,
    required this.haptics,
    required this.vocab,
    required this.pulseBpm,
  });

  final Genre genre;
  final String title;

  /// One-line description of the arena's vibe.
  final String blurb;
  final GenreColors colors;
  final GenreFonts fonts;
  final double radius;
  final GenreDecor decor;
  final GenreButtonSpec button;
  final GenreMotion motion;
  final HapticStyle haptics;
  final Vocab vocab;

  /// Tempo used for pulsing decorations when nothing is playing.
  final double pulseBpm;

  static GenreTheme of(BuildContext context) => Theme.of(context).extension<GenreTheme>()!;

  // ---- text helpers ------------------------------------------------------

  TextStyle headline(double size, {Color? color}) => fonts.headline.copyWith(
    fontSize: size * fonts.headlineScale,
    color: color ?? colors.text,
    height: 1.02,
    letterSpacing: fonts.headlineSpacing,
  );

  TextStyle label(double size, {Color? color}) => fonts.label.copyWith(
    fontSize: size * fonts.labelScale,
    color: color ?? colors.text,
    letterSpacing: fonts.labelSpacing,
    height: 1.15,
  );

  TextStyle number(double size, {Color? color}) =>
      fonts.number.copyWith(fontSize: size, color: color ?? colors.text, height: 1.05);

  TextStyle tagline(double size, {Color? color}) =>
      fonts.tagline.copyWith(fontSize: size, color: color ?? colors.accentText, height: 1.1);

  TextStyle body(double size, {Color? color, bool bold = false, bool medium = false}) =>
      (bold ? fonts.bodyBold : (medium ? fonts.bodyMedium : fonts.body)).copyWith(
        fontSize: size,
        color: color ?? colors.text,
        height: 1.3,
      );

  ShapeBorder panelShape([int seed = 0]) => decor.panelShape(radius, seed);

  ShapeBorder get chipShape =>
      radius >= 12 ? const StadiumBorder() : RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius));

  // ---- ThemeExtension ----------------------------------------------------

  @override
  GenreTheme copyWith({GenreColors? colors, double? radius}) => GenreTheme(
    genre: genre,
    title: title,
    blurb: blurb,
    colors: colors ?? this.colors,
    fonts: fonts,
    radius: radius ?? this.radius,
    decor: decor,
    button: button,
    motion: motion,
    haptics: haptics,
    vocab: vocab,
    pulseBpm: pulseBpm,
  );

  /// Colours and radius blend smoothly; fonts, painters and wording flip at
  /// the midpoint so a genre swap reads as a cross-fade.
  @override
  GenreTheme lerp(covariant GenreTheme? other, double t) {
    if (other == null || identical(other, this)) return this;
    final base = t < 0.5 ? this : other;
    return base.copyWith(
      colors: GenreColors.lerp(colors, other.colors, t),
      radius: lerpDouble(radius, other.radius, t),
    );
  }

  /// Material [ThemeData] derived from this genre, carrying the extension.
  ThemeData toThemeData() {
    final c = colors;
    final b = body(15);
    final textTheme = TextTheme(
      displayLarge: headline(48),
      displayMedium: headline(40),
      displaySmall: headline(34),
      headlineLarge: headline(30),
      headlineMedium: headline(26),
      headlineSmall: headline(22),
      titleLarge: label(20),
      titleMedium: label(17),
      titleSmall: label(15),
      bodyLarge: body(17),
      bodyMedium: b,
      bodySmall: body(13, color: c.textMuted),
      labelLarge: label(15),
      labelMedium: label(13),
      labelSmall: label(12),
    );
    final panel = RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius));
    return ThemeData(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: c.bg,
      canvasColor: c.bg,
      colorScheme: ColorScheme.dark(
        primary: c.accent,
        onPrimary: c.onAccent,
        secondary: c.secondary,
        onSecondary: c.bg,
        surface: c.card,
        onSurface: c.text,
        error: c.danger,
        onError: c.bg,
        outline: c.border,
      ),
      textTheme: textTheme,
      splashFactory: InkRipple.splashFactory,
      splashColor: c.accent.withValues(alpha: 0.18),
      highlightColor: c.accent.withValues(alpha: 0.08),
      dividerColor: c.border,
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: c.accentText,
        selectionColor: c.accent.withValues(alpha: 0.35),
        selectionHandleColor: c.accentText,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: c.card,
        hintStyle: body(15, color: c.textMuted),
        labelStyle: body(15, color: c.textMuted),
        floatingLabelStyle: label(14, color: c.accentText),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radius),
          borderSide: BorderSide(color: c.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radius),
          borderSide: BorderSide(color: c.accentText, width: 2),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: c.bg,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(radius)),
          side: BorderSide(color: c.border),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: c.card,
        surfaceTintColor: Colors.transparent,
        shape: panel.copyWith(side: BorderSide(color: c.border)),
        titleTextStyle: label(20),
        contentTextStyle: b,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: c.feature,
        contentTextStyle: body(15, color: c.onFeature, bold: true),
        behavior: SnackBarBehavior.floating,
        shape: panel,
      ),
      extensions: [this],
    );
  }
}

extension GenreThemeContext on BuildContext {
  /// Shorthand for `Theme.of(context).extension<GenreTheme>()!`.
  GenreTheme get gt => GenreTheme.of(this);
}
