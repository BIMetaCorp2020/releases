import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

/// Records the player's verse with the microphone.
abstract class VerseRecorder {
  /// Starts a take called [name]. Returns false if recording could not start
  /// (no permission, no microphone).
  Future<bool> start(String name);

  /// Ends the take and returns the file path, or null if nothing was recorded.
  Future<String?> stop();
  void dispose();
}

/// Records AAC takes into the temporary directory with the `record` plugin.
class MicVerseRecorder implements VerseRecorder {
  AudioRecorder? _rec;
  bool _recording = false;

  @override
  Future<bool> start(String name) async {
    try {
      final rec = _rec ??= AudioRecorder();
      if (_recording) await rec.stop();
      if (!await rec.hasPermission()) return false;
      final dir = await getTemporaryDirectory();
      await rec.start(const RecordConfig(numChannels: 1, bitRate: 96000), path: '${dir.path}/$name.m4a');
      _recording = true;
      return true;
    } catch (e) {
      debugPrint('Could not start recording: $e');
      return false;
    }
  }

  @override
  Future<String?> stop() async {
    if (!_recording) return null;
    _recording = false;
    try {
      return await _rec?.stop();
    } catch (e) {
      debugPrint('Could not stop recording: $e');
      return null;
    }
  }

  @override
  void dispose() {
    _rec?.dispose();
    _rec = null;
  }
}

/// Pretends to record; used in tests.
class FakeVerseRecorder implements VerseRecorder {
  final List<String> log = [];
  String? _name;

  @override
  Future<bool> start(String name) async {
    _name = name;
    log.add('start $name');
    return true;
  }

  @override
  Future<String?> stop() async {
    final n = _name;
    _name = null;
    if (n == null) return null;
    log.add('stop $n');
    return '/tmp/$n.m4a';
  }

  @override
  void dispose() {}
}

final verseRecorderProvider = Provider<VerseRecorder>((ref) {
  final r = MicVerseRecorder();
  ref.onDispose(r.dispose);
  return r;
});
