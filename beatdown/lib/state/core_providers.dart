import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../audio/audio_engine.dart';
import '../data/genre_data.dart';
import '../theme/themes.dart';

/// Overridden in main() with the loaded instance.
final sharedPreferencesProvider = Provider<SharedPreferences>(
  (ref) => throw UnimplementedError('sharedPreferencesProvider not overridden'),
);

/// Source of randomness for votes, judges and simulated matches.
/// Whether the launch intro plays. Tests switch it off.
final introEnabledProvider = Provider<bool>((ref) => true);

final rngProvider = Provider<math.Random>((ref) => math.Random());

final audioEngineProvider = Provider<AudioEngine>((ref) {
  final engine = JustAudioEngine();
  ref.onDispose(engine.dispose);
  return engine;
});

const _genreKey = 'beatdown.genre';

/// The chosen arena, or null before the first pick. Persisted.
class GenreController extends Notifier<Genre?> {
  @override
  Genre? build() => Genre.fromName(ref.watch(sharedPreferencesProvider).getString(_genreKey));

  void select(Genre genre) {
    if (genre == state) return;
    ref.read(audioProvider.notifier).stop();
    state = genre;
    ref.read(sharedPreferencesProvider).setString(_genreKey, genre.name);
  }
}

final genreProvider = NotifierProvider<GenreController, Genre?>(GenreController.new);

/// The active genre, defaulting to rap until one is picked.
final activeGenreProvider = Provider<Genre>((ref) => ref.watch(genreProvider) ?? Genre.rap);

final genreDataProvider = Provider<GenreData>((ref) => dataFor(ref.watch(activeGenreProvider)));

// ------------------------------------------------------------- audio ----

class AudioState {
  const AudioState({this.trackId, this.playing = false, this.muted = false, this.bpm});
  final String? trackId;
  final bool playing;
  final bool muted;

  /// Tempo of the loaded track (drives beat-synced visuals).
  final int? bpm;

  bool isPlaying(String id) => playing && trackId == id;

  AudioState copyWith({bool? playing, bool? muted}) =>
      AudioState(trackId: trackId, bpm: bpm, playing: playing ?? this.playing, muted: muted ?? this.muted);
}

class AudioController extends Notifier<AudioState> {
  AudioEngine get _engine => ref.read(audioEngineProvider);

  @override
  AudioState build() => const AudioState();

  /// Starts looping [track] from the top.
  void play(Track track) {
    state = AudioState(trackId: track.id, playing: true, muted: state.muted, bpm: track.bpm);
    _engine.playLoop(track.asset);
  }

  /// Play/pause for preview buttons.
  void toggle(Track track) {
    if (state.trackId == track.id) {
      if (state.playing) {
        _engine.pause();
        state = state.copyWith(playing: false);
      } else {
        // Reload rather than resume: the player may have been stopped.
        play(track);
      }
    } else {
      play(track);
    }
  }

  void pause() {
    if (!state.playing) return;
    _engine.pause();
    state = state.copyWith(playing: false);
  }

  /// Stops playback and forgets the loaded track.
  void stop() {
    if (state.trackId == null) return;
    _engine.stop();
    state = AudioState(muted: state.muted);
  }

  /// Fades the volume down (or back up) rather than cutting it.
  void setMuted(bool muted) {
    if (muted == state.muted) return;
    state = state.copyWith(muted: muted);
    _engine.fadeTo(muted ? 0 : 1, duration: const Duration(milliseconds: 450));
  }
}

final audioProvider = NotifierProvider<AudioController, AudioState>(AudioController.new);
