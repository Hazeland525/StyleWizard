import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Bridges to the native iOS AVAudioSession to enable hardware-level
/// Acoustic Echo Cancellation (AEC) during the Gemini Live session.
///
/// On iOS, `.voiceProcessing` mode is the same engine used by FaceTime —
/// it subtracts the speaker signal from the mic in real time, preventing
/// Gemini from hearing and replying to its own audio output.
///
/// On Android (and other platforms) this is a no-op; the `record` package
/// already requests hardware AEC via AudioSource.voiceCommunication.
class AudioSessionService {
  static const _channel = MethodChannel('stylecast/audio_session');

  /// Configure for live voice — enables AEC, noise suppression, AGC.
  /// Call this BEFORE starting the Gemini Live session / mic stream.
  static Future<void> configureForVoiceProcessing() async {
    if (!Platform.isIOS) return;
    try {
      await _channel.invokeMethod<bool>('configureForVoiceProcessing');
      debugPrint('[AudioSession] voiceProcessing mode active ✅');
    } catch (e) {
      debugPrint('[AudioSession] configureForVoiceProcessing error: $e');
    }
  }

  /// Switch back to plain playback when leaving the live session screen.
  static Future<void> configureForPlayback() async {
    if (!Platform.isIOS) return;
    try {
      await _channel.invokeMethod<bool>('configureForPlayback');
      debugPrint('[AudioSession] playback mode active ✅');
    } catch (e) {
      debugPrint('[AudioSession] configureForPlayback error: $e');
    }
  }

  /// Deactivate the session entirely (call on full app background if needed).
  static Future<void> deactivate() async {
    if (!Platform.isIOS) return;
    try {
      await _channel.invokeMethod<bool>('deactivate');
    } catch (e) {
      debugPrint('[AudioSession] deactivate error: $e');
    }
  }
}
