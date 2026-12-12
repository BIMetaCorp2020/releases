import '../theme/genre.dart';
import 'edm_data.dart';
import 'models.dart';
import 'rap_data.dart';
import 'rnb_data.dart';
import 'rock_data.dart';

export 'models.dart';

GenreData dataFor(Genre genre) => switch (genre) {
  Genre.rap => rapData,
  Genre.rnb => rnbData,
  Genre.rock => rockData,
  Genre.edm => edmData,
};
