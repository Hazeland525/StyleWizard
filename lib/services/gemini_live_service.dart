import 'dart:async';
import 'dart:typed_data';

import 'package:firebase_ai/firebase_ai.dart' as ai;
import 'package:flutter/foundation.dart';

import '../utils/audio_output.dart';

const _kSystemPrompt =
    'You are StyleWizard, an elegant and insightful AI personal style advisor. '
    'You can see the user through their camera and help them find the perfect outfit. '
    'Be concise (1–3 sentences per response), warm, and specific like a trusted stylist friend. '
    'When analyzing clothing items through the back camera, identify each item clearly. '
    'When asked for clothing bounding boxes, reply with only a JSON array: '
    '[{"label":"...", "box_2d":[y_min, x_min, y_max, x_max]}] in 0–1000 normalized range.';

typedef TextCallback = void Function(String text, bool turnComplete);
typedef ErrorCallback = void Function(String error);

class GeminiLiveService {
  ai.LiveSession? _session;
  TextCallback? _onText;
  ErrorCallback? _onError;
  bool _connected = false;

  final _audioOutput = AudioOutput();

  // Debug counters
  int _messagesReceived = 0;
  int _audioChunksThisTurn = 0;
  int _turnCount = 0;
  DateTime? _turnStartTime;

  // Accumulates transcription text across chunks for the current turn
  final StringBuffer _transcriptionBuffer = StringBuffer();

  bool get isConnected => _connected;

  Future<void> connect({
    required TextCallback onText,
    required ErrorCallback onError,
  }) async {
    _onText = onText;
    _onError = onError;
    _connected = false;

    await _audioOutput.init();

    final attempts = [
      () => ai.FirebaseAI.vertexAI().liveGenerativeModel(
            model: 'gemini-live-2.5-flash-native-audio',
            liveGenerationConfig: ai.LiveGenerationConfig(
              // Native audio model: audio IN, audio OUT + transcription text
              responseModalities: [ai.ResponseModalities.audio],
              outputAudioTranscription: ai.AudioTranscriptionConfig(),
            ),
            systemInstruction: ai.Content.system(_kSystemPrompt),
          ),
      () => ai.FirebaseAI.vertexAI().liveGenerativeModel(
            model: 'gemini-live-2.5-flash-preview-native-audio-09-2025',
            liveGenerationConfig: ai.LiveGenerationConfig(
              responseModalities: [ai.ResponseModalities.audio],
              outputAudioTranscription: ai.AudioTranscriptionConfig(),
            ),
            systemInstruction: ai.Content.system(_kSystemPrompt),
          ),
      // Last resort: text-only (no voice)
      () => ai.FirebaseAI.vertexAI().liveGenerativeModel(
            model: 'gemini-2.0-flash-live-001',
            liveGenerationConfig: ai.LiveGenerationConfig(
              responseModalities: [ai.ResponseModalities.text],
            ),
            systemInstruction: ai.Content.system(_kSystemPrompt),
          ),
    ];

    for (final attempt in attempts) {
      try {
        final model = attempt();
        debugPrint('[Gemini] Connecting...');
        _session = await model.connect();
        _connected = true;
        debugPrint('[Gemini] Connected ✓');
        unawaited(_receiveLoop());
        return;
      } catch (e) {
        debugPrint('[Gemini] Connection attempt failed: $e');
      }
    }

    _onError?.call('Could not connect to Gemini Live API');
  }

  Future<void> _receiveLoop() async {
    debugPrint('[Gemini] Receive loop started');
    try {
      await for (final response in _session!.receive()) {
        _messagesReceived++;
        final message = response.message;

        if (message is ai.LiveServerContent) {
          final parts = message.modelTurn?.parts ?? [];
          final hasTurnComplete = message.turnComplete == true;

          // ── Audio chunks → speaker (streamed immediately) ─────────────────
          for (final part in parts) {
            if (part is ai.InlineDataPart && part.mimeType.startsWith('audio')) {
              if (_audioChunksThisTurn == 0) {
                // First chunk of a new turn — ensure stream is alive
                _turnStartTime = DateTime.now();
                debugPrint('[Gemini] Turn ${_turnCount + 1}: first audio chunk arrived, ensuring stream...');
                await _audioOutput.ensureStreamAlive();
              }
              _audioChunksThisTurn++;
              _audioOutput.addChunk(part.bytes); // immediate — no buffering
            } else if (part is ai.TextPart) {
              _transcriptionBuffer.write(part.text);
            }
          }

          // ── Transcription fragments — accumulate silently ─────────────────
          // Text is shown only on turnComplete so it doesn't race ahead of audio.
          final transcription = message.outputTranscription?.text;
          if (transcription != null && transcription.isNotEmpty) {
            _transcriptionBuffer.write(transcription);
          }

          // ── Turn complete ─────────────────────────────────────────────────
          if (hasTurnComplete) {
            _turnCount++;
            final elapsed = _turnStartTime != null
                ? DateTime.now().difference(_turnStartTime!).inMilliseconds
                : 0;
            debugPrint(
                '[Gemini] Turn $_turnCount complete — '
                '$_audioChunksThisTurn audio chunks, ${elapsed}ms, '
                'msgs so far: $_messagesReceived');

            final text = _transcriptionBuffer.toString().trim();
            _transcriptionBuffer.clear();
            _audioChunksThisTurn = 0;

            if (text.isNotEmpty) {
              debugPrint('[Gemini] Transcript: "$text"');
              _onText?.call(text, true);
            }

            _audioOutput.signalTurnEnd();
          }
        } else {
          debugPrint('[Gemini] Non-content message #$_messagesReceived: ${message.runtimeType}');
        }
      }
    } catch (e) {
      debugPrint('[Gemini] Receive loop error: $e');
      _connected = false;
      _onError?.call('Connection lost: $e');
    }
    debugPrint('[Gemini] Receive loop ended');
  }

  // ── Send methods ──────────────────────────────────────────────────────────

  Future<void> sendText(String text) async {
    if (!_connected || _session == null) return;
    debugPrint('[Gemini] → sendText: "${text.length > 60 ? text.substring(0, 60) + "…" : text}"');
    try {
      await _session!.sendTextRealtime(text);
    } catch (e) {
      debugPrint('[Gemini] sendText error: $e');
    }
  }

  /// Send raw 16-bit PCM audio at 16kHz mono from the microphone.
  Future<void> sendAudio(Uint8List pcmBytes) async {
    if (!_connected || _session == null) return;
    try {
      await _session!.sendAudioRealtime(ai.InlineDataPart('audio/pcm', pcmBytes));
    } catch (e) {
      debugPrint('[Gemini] sendAudio error: $e');
    }
  }

  /// Send a JPEG camera frame for visual context.
  Future<void> sendFrame(Uint8List jpegBytes) async {
    if (!_connected || _session == null) return;
    try {
      await _session!.sendVideoRealtime(ai.InlineDataPart('image/jpeg', jpegBytes));
    } catch (e) {
      debugPrint('[Gemini] sendFrame error: $e');
    }
  }

  // ── Cleanup ───────────────────────────────────────────────────────────────

  Future<void> disconnect() async {
    debugPrint('[Gemini] Disconnecting (turns: $_turnCount, messages: $_messagesReceived)');
    _connected = false;
    _transcriptionBuffer.clear();
    await _audioOutput.stopStream();
    await _audioOutput.dispose();
    try {
      await _session?.close();
    } catch (_) {}
    _session = null;
  }
}
