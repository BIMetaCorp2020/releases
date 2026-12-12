/// The four arenas. Everything in the app (theme, wording, tracks, data) is keyed off this.
enum Genre {
  rap('RAP'),
  rnb('R&B'),
  rock('ROCK'),
  edm('EDM');

  const Genre(this.label);
  final String label;

  static Genre? fromName(String? name) {
    for (final g in values) {
      if (g.name == name) return g;
    }
    return null;
  }
}
