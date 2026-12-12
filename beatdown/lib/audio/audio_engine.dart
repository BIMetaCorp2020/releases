import 'dart:async';

import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';

/// Minimal playback surface the app needs, so tests can swap in a silent one.
abstract class AudioEngine {
  /// Loads [asset] and loops it until stopped.
  Future<void> playLoop(String asset);
  Future<void> pause();
  Future<void> resume();
  Future<void> stop();

  /// Ramps the volume to [volume] (0..1) over [duration].
  Future<void> fadeTo(double volume, {Duration duration});

  /// Master level for loops, 0..1 (the player's music volume setting).
  void setMusicVolume(double volume);

  /// Fires a short one-shot effect over whatever is playing.
  Future<void> playSfx(String asset, double volume);

  /// Plays a recorded take once, from a file on disk.
  Future<void> playFile(String path);

  /// Puts the audio session back to plain playback after a recording.
  Future<void> restorePlaybackSession();
  void dispose();
}

/// Plays the bundled WAV loops with just_audio in [LoopMode.one].
///
/// The audio session uses the iOS *playback* category, so loops are audible
/// even with the ring/silent switch set to silent.
class JustAudioEngine implements AudioEngine {
  AudioPlayer? _player;
  Timer? _fade;
  double _volume = 1;
  double _master = 1;
  bool _sessionReady = false;
  int _loadToken = 0;
  final Map<String, AudioPlayer> _sfx = {};
  AudioPlayer? _take;

  double get _level => (_volume * _master).clamp(0.0, 1.0);

  @override
  void setMusicVolume(double volume) {
    _master = volume.clamp(0.0, 1.0);
    _guard(() => _player?.setVolume(_level));
  }

  @override
  Future<void> playSfx(String asset, double volume) async {
    try {
      await _ensureSession();
      var p = _sfx[asset];
      if (p == null) {
        p = _sfx[asset] = AudioPlayer();
        await p.setAsset(asset);
      }
      await p.setVolume(volume.clamp(0.0, 1.0));
      await p.seek(Duration.zero);
      unawaited(p.play());
    } catch (e) {
      debugPrint('Could not play $asset: $e');
    }
  }

  @override
  Future<void> playFile(String path) async {
    try {
      await _ensureSession();
      final p = _take ??= AudioPlayer();
      await p.stop();
      await p.setFilePath(path);
      unawaited(p.play());
    } catch (e) {
      debugPrint('Could not play take: $e');
    }
  }

  @override
  Future<void> restorePlaybackSession() async {
    _sessionReady = false;
    await _ensureSession();
  }

  Future<void> _ensureSession() async {
    if (_sessionReady) return;
    _sessionReady = true;
    try {
      final session = await AudioSession.instance;
      await session.configure(const AudioSessionConfiguration.music());
    } catch (e) {
      debugPrint('Audio session setup failed: $e');
    }
  }

  @override
  Future<void> playLoop(String asset) async {
    final token = ++_loadToken;
    try {
      await _ensureSession();
      final player = _player ??= AudioPlayer();
      await player.stop();
      await player.setAsset(asset);
      if (token != _loadToken) return; // superseded by a newer request
      await player.setLoopMode(LoopMode.one);
      await player.setVolume(_level);
      unawaited(player.play());
    } catch (e) {
      debugPrint('Could not play $asset: $e');
    }
  }

  @override
  Future<void> pause() async {
    _loadToken++;
    await _guard(() => _player?.pause());
  }

  @override
  Future<void> resume() async {
    final p = _player;
    if (p != null) unawaited(_guard(p.play));
  }

  @override
  Future<void> stop() async {
    _loadToken++;
    await _guard(() => _player?.stop());
  }

  @override
  Future<void> fadeTo(double volume, {Duration duration = const Duration(milliseconds: 400)}) async {
    _fade?.cancel();
    final from = _volume;
    const steps = 12;
    var i = 0;
    final done = Completer<void>();
    _fade = Timer.periodic(duration ~/ steps, (timer) {
      i++;
      _volume = from + (volume - from) * (i / steps);
      _guard(() => _player?.setVolume(_level));
      if (i >= steps) {
        timer.cancel();
        _volume = volume;
        if (!done.isCompleted) done.complete();
      }
    });
    return done.future;
  }

  Future<void> _guard(Future<void>? Function() action) async {
    try {
      await action();
    } catch (e) {
      debugPrint('Audio error: $e');
    }
  }

  @override
  void dispose() {
    _fade?.cancel();
    _player?.dispose();
    _player = null;
    _take?.dispose();
    for (final p in _sfx.values) {
      p.dispose();
    }
    _sfx.clear();
  }
}

/// Does nothing; used in tests.
class SilentAudioEngine implements AudioEngine {
  final List<String> log = [];

  @override
  Future<void> playLoop(String asset) async => log.add('play $asset');
  @override
  Future<void> pause() async => log.add('pause');
  @override
  Future<void> resume() async => log.add('resume');
  @override
  Future<void> stop() async => log.add('stop');
  @override
  Future<void> fadeTo(double volume, {Duration duration = Duration.zero}) async => log.add('fade $volume');
  @override
  void setMusicVolume(double volume) {}
  @override
  Future<void> playSfx(String asset, double volume) async => log.add('sfx $asset');
  @override
  Future<void> playFile(String path) async => log.add('file $path');
  @override
  Future<void> restorePlaybackSession() async {}
  @override
  void dispose() {}
}
