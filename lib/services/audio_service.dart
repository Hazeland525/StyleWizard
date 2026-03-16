import 'dart:async';
import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

enum AudioRecordingState { idle, recording, processing, done, error }

class AudioService with ChangeNotifier {
  AudioRecordingState _state = AudioRecordingState.idle;
  String? _recordingPath;
  Duration _recordingDuration = Duration.zero;
  Timer? _durationTimer;
  bool _isPlaying = false;

  final AudioRecorder _recorder = AudioRecorder();
  final AudioPlayer _audioPlayer = AudioPlayer();

  AudioRecordingState get state => _state;
  String? get recordingPath => _recordingPath;
  Duration get recordingDuration => _recordingDuration;
  bool get isRecording => _state == AudioRecordingState.recording;
  bool get isPlaying => _isPlaying;
  bool get hasRecording => _recordingPath != null;

  Future<bool> requestPermission() async {
    if (kIsWeb) return true;
    return _recorder.hasPermission();
  }

  Future<void> startRecording() async {
    if (_state == AudioRecordingState.recording) return;

    final hasPermission = await requestPermission();
    if (!hasPermission) {
      _state = AudioRecordingState.error;
      notifyListeners();
      return;
    }

    try {
      final dir = await getTemporaryDirectory();
      final path =
          '${dir.path}/stylecast_occasion_${DateTime.now().millisecondsSinceEpoch}.wav';

      await _recorder.start(
        const RecordConfig(encoder: AudioEncoder.wav, sampleRate: 16000),
        path: path,
      );

      _recordingPath = null; // clear previous
      _state = AudioRecordingState.recording;
      _recordingDuration = Duration.zero;
      _startDurationTimer();
      notifyListeners();
    } catch (e) {
      debugPrint('AudioService: startRecording error: $e');
      _state = AudioRecordingState.error;
      notifyListeners();
    }
  }

  Future<String?> stopRecording() async {
    if (_state != AudioRecordingState.recording) return null;

    _durationTimer?.cancel();
    _state = AudioRecordingState.processing;
    notifyListeners();

    try {
      final path = await _recorder.stop();
      _recordingPath = path;
      _state = AudioRecordingState.done;
      notifyListeners();
      return path;
    } catch (e) {
      debugPrint('AudioService: stopRecording error: $e');
      _state = AudioRecordingState.error;
      notifyListeners();
      return null;
    }
  }

  Future<void> playRecording() async {
    if (_recordingPath == null) return;

    try {
      await _audioPlayer.play(DeviceFileSource(_recordingPath!));
      _isPlaying = true;
      notifyListeners();

      _audioPlayer.onPlayerComplete.listen((_) {
        _isPlaying = false;
        notifyListeners();
      });
    } catch (e) {
      debugPrint('AudioService: playRecording error: $e');
      _isPlaying = false;
      notifyListeners();
    }
  }

  Future<void> stopPlayback() async {
    try {
      await _audioPlayer.stop();
    } catch (_) {}
    _isPlaying = false;
    notifyListeners();
  }

  /// Returns the raw bytes of the recorded audio file, or null if unavailable.
  Future<Uint8List?> getAudioBytes() async {
    if (_recordingPath == null) return null;
    try {
      final file = File(_recordingPath!);
      if (await file.exists()) return await file.readAsBytes();
    } catch (e) {
      debugPrint('AudioService: getAudioBytes error: $e');
    }
    return null;
  }

  void reset() {
    _durationTimer?.cancel();
    _state = AudioRecordingState.idle;
    _recordingPath = null;
    _recordingDuration = Duration.zero;
    _isPlaying = false;
    notifyListeners();
  }

  void _startDurationTimer() {
    _durationTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      _recordingDuration += const Duration(seconds: 1);
      notifyListeners();
    });
  }

  String get formattedDuration {
    final minutes = _recordingDuration.inMinutes.remainder(60);
    final seconds = _recordingDuration.inSeconds.remainder(60);
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  @override
  void dispose() {
    _durationTimer?.cancel();
    _recorder.dispose();
    _audioPlayer.dispose();
    super.dispose();
  }
}
