import 'dart:ui';

import 'package:beatdown/theme/themes.dart';
import 'package:beatdown/widgets/tap_fx.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('every genre has its own tap burst and it paints across its whole life', () {
    final styles = {for (final g in Genre.values) themeFor(g).decor.tapStyle};
    expect(styles, hasLength(Genre.values.length));
    for (final g in Genre.values) {
      final t = themeFor(g);
      for (final v in [0.0, 0.01, 0.5, 0.99, 1.0]) {
        final recorder = PictureRecorder();
        paintTapBurst(Canvas(recorder), const Offset(40, 40), v, t.decor.tapStyle, t.colors, 7);
        recorder.endRecording().dispose();
      }
    }
  });
}
