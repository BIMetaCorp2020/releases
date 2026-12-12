import 'package:material_ui/material_ui.dart' show ThemeData;

import 'edm_theme.dart';
import 'genre.dart';
import 'genre_theme.dart';
import 'rap_theme.dart';
import 'rnb_theme.dart';
import 'rock_theme.dart';

export 'genre.dart';
export 'genre_theme.dart';

GenreTheme themeFor(Genre genre) => switch (genre) {
  Genre.rap => rapTheme,
  Genre.rnb => rnbTheme,
  Genre.rock => rockTheme,
  Genre.edm => edmTheme,
};

final _themeData = <Genre, ThemeData>{};

/// Cached Material theme for [genre] (carries the [GenreTheme] extension).
ThemeData themeDataFor(Genre genre) => _themeData[genre] ??= themeFor(genre).toThemeData();
