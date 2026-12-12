import 'dart:math' as math;
import 'dart:ui';

import 'package:beatdown/data/genre_data.dart';
import 'package:beatdown/theme/themes.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

double _lum(Color c) {
  double ch(double v) => v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * ch(c.r) + 0.7152 * ch(c.g) + 0.0722 * ch(c.b);
}

double contrast(Color a, Color b) {
  final la = _lum(a), lb = _lum(b);
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  for (final g in Genre.values) {
    group(g.label, () {
      final t = themeFor(g);
      final c = t.colors;

      test('text pairs meet 4.5:1', () {
        final pairs = <String, (Color, Color)>{
          'text on bg': (c.text, c.bg),
          'text on card': (c.text, c.card),
          'text on cardAlt': (c.text, c.cardAlt),
          'muted on bg': (c.textMuted, c.bg),
          'muted on card': (c.textMuted, c.card),
          'accentText on bg': (c.accentText, c.bg),
          'accentText on card': (c.accentText, c.card),
          'onAccent on accent': (c.onAccent, c.accent),
          'onFeature on feature': (c.onFeature, c.feature),
          'feature on onFeature (inverse buttons)': (c.feature, c.onFeature),
          'danger on bg': (c.danger, c.bg),
          'danger on card': (c.danger, c.card),
        };
        pairs.forEach((name, p) {
          expect(contrast(p.$1, p.$2), greaterThanOrEqualTo(4.5), reason: '${g.label}: $name');
        });
      });

      test('vocabulary is complete', () {
        for (final key in Vocab.requiredKeys) {
          expect(t.vocab.words[key], isNotNull, reason: 'missing "$key"');
          expect(t.vocab.words[key], isNotEmpty);
        }
        expect(t.vocab.reactions, hasLength(3));
        expect(t.vocab.judgeCategories, hasLength(4));
        expect(t.vocab.subGenres.length, greaterThanOrEqualTo(4));
      });

      test('ThemeData carries the extension', () {
        expect(themeDataFor(g).extension<GenreTheme>()!.genre, g);
      });

      test('mock data is complete and consistent', () {
        final d = dataFor(g);
        expect(d.competitors, hasLength(12));
        expect(d.competitors.map((x) => x.id).toSet(), hasLength(12));
        expect(d.competitors.map((x) => x.name).toSet(), hasLength(12));
        expect(d.tracks, hasLength(6));
        expect(d.tournaments, hasLength(4));
        expect(d.tournaments.where((x) => x.featured), hasLength(1));
        for (final c in d.competitors) {
          expect(c.skills, hasLength(4));
        }
        for (final tr in d.tracks) {
          expect(t.vocab.subGenres, contains(tr.style), reason: tr.title);
        }
        for (final l in d.liveBattles) {
          expect(d.competitors.any((x) => x.id == l.aId), isTrue);
          expect(d.competitors.any((x) => x.id == l.bId), isTrue);
          expect(d.tracks.any((x) => x.id == l.trackId), isTrue);
        }
      });
    });
  }

  test('lerp blends colours and radius, and flips wording at the midpoint', () {
    final a = themeFor(Genre.rap), b = themeFor(Genre.rnb);
    final early = a.lerp(b, 0.25), late = a.lerp(b, 0.75);
    expect(early.vocab('competitor'), 'MC');
    expect(late.vocab('competitor'), 'Singer');
    expect(early.radius, closeTo(3 + (20 - 3) * 0.25, 1e-9));
    expect(a.lerp(b, 0.5).colors.bg, Color.lerp(a.colors.bg, b.colors.bg, 0.5));
    expect(a.lerp(b, 1).colors.accent, b.colors.accent);
  });
}
