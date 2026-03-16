import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:firebase_ai/firebase_ai.dart' as firebase_ai;
import 'package:flutter/foundation.dart';

import '../models/style_session.dart';
import '../utils/audio_output.dart';

const _kSystemPrompt =
    'You are StyleCast, a warm and editorial AI personal style advisor. '
    'You help people choose the perfect outfit from their existing wardrobe for a specific occasion. '
    'Be concise, inspiring, and specific. Speak like a trusted stylist friend — '
    'confident, encouraging, and never generic. Keep responses under 3 sentences unless asked for more.';

class StyleApiService {
  Future<String> createSession() async {
    return 'session_${DateTime.now().millisecondsSinceEpoch}';
  }

  Future<String> uploadClosetImage({
    required String sessionId,
    required Uint8List imageBytes,
  }) async {
    await Future.delayed(const Duration(milliseconds: 300));
    return 'gs://stylecast-bucket/$sessionId/closet.jpg';
  }

  /// Connect to Gemini Live API and return a [LiveAgentSession].
  Future<LiveAgentSession> startLiveAgent({
    required String sessionId,
    required String occasionTranscription,
    required String closetImageGcsUri,
  }) async {
    debugPrint('StyleCast: creating Live model (native audio)...');

    // gemini-live-2.5-flash-preview-native-audio-09-2025 streams real PCM audio.
    // outputAudioTranscription makes the SDK also deliver the spoken text so the
    // chat bubble can show what was said.
    final liveModel = firebase_ai.FirebaseAI.vertexAI().liveGenerativeModel(
      model: 'gemini-live-2.5-flash-preview-native-audio-09-2025',
      liveGenerationConfig: firebase_ai.LiveGenerationConfig(
        responseModalities: [firebase_ai.ResponseModalities.audio],
        outputAudioTranscription: firebase_ai.AudioTranscriptionConfig(),
      ),
      systemInstruction: firebase_ai.Content.system(_kSystemPrompt),
    );

    debugPrint('StyleCast: connecting...');
    final session = await liveModel.connect();
    debugPrint('StyleCast: connected!');

    return LiveAgentSession(
      sessionId: sessionId,
      occasionTranscription: occasionTranscription,
      closetImageGcsUri: closetImageGcsUri,
      session: session,
    );
  }

  /// Generate a mood board image using Imagen 3 via Vertex AI.
  Future<Uint8List> generateMoodBoard({
    required String sessionId,
    required OutfitSuggestion suggestion,
    required String occasionContext,
  }) async {
    final imagenModel = firebase_ai.FirebaseAI.vertexAI().imagenModel(
      model: 'imagen-3.0-fast-generate-001',
    );

    final prompt =
        'Fashion mood board: "${suggestion.title}". '
        'Outfit: ${suggestion.items.map((i) => '${i.color} ${i.name}').join(', ')}. '
        'Occasion: $occasionContext. '
        'Editorial fashion photography, elegant flat lay on white background, '
        'soft studio lighting, luxury fashion magazine aesthetic.';

    final response = await imagenModel.generateImages(prompt);
    if (response.images.isNotEmpty) {
      return response.images.first.bytesBase64Encoded;
    }
    return Uint8List(0);
  }

  void dispose() {}
}

// ---------------------------------------------------------------------------
// LiveAgentSession — native audio output + text transcription in chat
// ---------------------------------------------------------------------------

class LiveAgentSession {
  final String sessionId;
  final String occasionTranscription;
  final String closetImageGcsUri;
  final firebase_ai.LiveSession _session;
  final AudioOutput _audioOutput = AudioOutput();

  bool _isActive = false;

  final List<Function(AgentMessage)> _messageListeners = [];
  final List<Function(SessionState)> _stateListeners = [];

  // Accumulates spoken-word transcription chunks for the current turn.
  final StringBuffer _transcriptionBuffer = StringBuffer();

  // Completer that resolves when a full turn (turnComplete) arrives.
  Completer<String>? _pendingTurn;

  LiveAgentSession({
    required this.sessionId,
    required this.occasionTranscription,
    required this.closetImageGcsUri,
    required firebase_ai.LiveSession session,
  }) : _session = session {
    _startReceiveLoop();
  }

  bool get isActive => _isActive;

  void onMessage(Function(AgentMessage) listener) =>
      _messageListeners.add(listener);
  void onStateChange(Function(SessionState) listener) =>
      _stateListeners.add(listener);

  void _startReceiveLoop() {
    unawaited(_receiveLoop());
  }

  Future<void> _receiveLoop() async {
    try {
      await for (final response in _session.receive()) {
        await _handleServerResponse(response);
      }
    } catch (e) {
      debugPrint('StyleCast: receive loop error: $e');
      final c = _pendingTurn;
      _pendingTurn = null;
      if (c != null && !c.isCompleted) c.completeError(e);
      _notifyState(SessionState.error);
    }
  }

  Future<void> _handleServerResponse(
      firebase_ai.LiveServerResponse response) async {
    final message = response.message;

    if (message is firebase_ai.LiveServerContent) {
      // --- Audio chunks ---
      final parts = message.modelTurn?.parts ?? [];
      for (final part in parts) {
        if (part is firebase_ai.InlineDataPart &&
            part.mimeType.startsWith('audio')) {
          _audioOutput.addChunk(part.bytes);
          // Flip to speaking state on first audio chunk
          _notifyState(SessionState.agentSpeaking);
        } else if (part is firebase_ai.TextPart) {
          // Fallback: some model variants may still emit text parts
          _transcriptionBuffer.write(part.text);
        }
      }

      // --- Output transcription (spoken words as text) ---
      final transcription = message.outputTranscription;
      if (transcription?.text != null && transcription!.text!.isNotEmpty) {
        _transcriptionBuffer.write(transcription.text);
        debugPrint(
            'StyleCast: transcription chunk="${transcription.text!.substring(0, transcription.text!.length.clamp(0, 60))}"');
      }

      // --- Turn complete ---
      if (message.turnComplete == true) {
        final text = _transcriptionBuffer.toString().trim();
        _transcriptionBuffer.clear();
        debugPrint('StyleCast: turn complete — "${text.substring(0, text.length.clamp(0, 80))}"');

        if (text.isNotEmpty) {
          _notifyMessage(
            AgentMessage(text: text, isAgent: true, timestamp: DateTime.now()),
          );
        }

        final c = _pendingTurn;
        _pendingTurn = null;
        if (c != null && !c.isCompleted) c.complete(text);
      }
    }
  }

  // ── Public API ────────────────────────────────────────────────────────────

  Future<void> start() async {
    _isActive = true;
    _notifyState(SessionState.agentThinking);

    try {
      await _audioOutput.init();
      await _audioOutput.playStream();

      _pendingTurn = Completer<String>();
      await _session.sendTextRealtime(
        'The user wants styling advice for: "$occasionTranscription". '
        '${closetImageGcsUri.isNotEmpty ? "They have provided their wardrobe for reference." : ""} '
        'Greet them warmly as StyleCast and ask one short clarifying question to better tailor their look.',
      );
      debugPrint('StyleCast: greeting prompt sent — waiting for audio...');

      await _pendingTurn!.future.timeout(
        const Duration(seconds: 30),
        onTimeout: () {
          debugPrint('StyleCast: greeting timed out — using fallback');
          _pendingTurn = null;
          const fallback =
              "Hello! I'm StyleCast, your personal style advisor. "
              "What vibe are you going for?";
          _notifyMessage(
            AgentMessage(
                text: fallback, isAgent: true, timestamp: DateTime.now()),
          );
          _notifyState(SessionState.agentSpeaking);
          return fallback;
        },
      );
    } catch (e) {
      debugPrint('StyleCast: start() error: $e');
      _notifyState(SessionState.error);
    }
  }

  Future<void> sendUserMessage(String text) async {
    _notifyMessage(
      AgentMessage(text: text, isAgent: false, timestamp: DateTime.now()),
    );
    _notifyState(SessionState.agentThinking);

    // Stop any currently-playing audio and start a fresh buffer for the reply.
    await _audioOutput.stopStream();
    await _audioOutput.playStream();

    _pendingTurn = Completer<String>();
    await _session.sendTextRealtime(text);

    await _pendingTurn!.future.timeout(
      const Duration(seconds: 30),
      onTimeout: () {
        _pendingTurn = null;
        return '';
      },
    );
  }

  Future<List<OutfitSuggestion>> requestSuggestions() async {
    _notifyState(SessionState.agentThinking);

    await _audioOutput.stopStream();
    await _audioOutput.playStream();

    _pendingTurn = Completer<String>();
    await _session.sendTextRealtime(
      'Based on our conversation, provide exactly 3 outfit suggestions. '
      'Respond ONLY with a JSON array — no preamble, no markdown, just raw JSON. '
      'Format: [{"id":"outfit_1","title":"...","styleReasoning":"...","items":[{"name":"...","category":"...","color":"...","description":"..."}]}]',
    );

    final responseText = await _pendingTurn!.future.timeout(
      const Duration(seconds: 45),
      onTimeout: () {
        _pendingTurn = null;
        return '';
      },
    );

    try {
      final start = responseText.indexOf('[');
      final end = responseText.lastIndexOf(']');
      if (start != -1 && end != -1 && end > start) {
        final list = jsonDecode(responseText.substring(start, end + 1)) as List;
        return list
            .map((e) => OutfitSuggestion.fromJson(e as Map<String, dynamic>))
            .toList();
      }
    } catch (e) {
      debugPrint('StyleCast: suggestion parse error: $e — text: $responseText');
    }
    return _fallbackSuggestions();
  }

  Future<void> interrupt() async {
    await _audioOutput.stopStream();
    _notifyState(SessionState.idle);
  }

  void close() {
    _isActive = false;
    _messageListeners.clear();
    _stateListeners.clear();
    unawaited(_audioOutput.stopStream());
    unawaited(_audioOutput.dispose());
    _session.close();
  }

  void _notifyMessage(AgentMessage m) {
    for (final l in _messageListeners) {
      l(m);
    }
  }

  void _notifyState(SessionState s) {
    for (final l in _stateListeners) {
      l(s);
    }
  }

  List<OutfitSuggestion> _fallbackSuggestions() => [
        OutfitSuggestion(
          id: 'outfit_1',
          title: 'The Elevated Classic',
          styleReasoning:
              'A timeless combination that works for almost any occasion. '
              'Clean lines and neutral tones let your confidence do the talking.',
          items: const [
            OutfitItem(
                name: 'Tailored Blazer', category: 'Outerwear', color: 'Navy'),
            OutfitItem(
                name: 'Slim Trousers', category: 'Bottoms', color: 'Charcoal'),
            OutfitItem(
                name: 'Silk Blouse', category: 'Tops', color: 'White'),
            OutfitItem(
                name: 'Leather Loafers', category: 'Shoes', color: 'Tan'),
          ],
          isMoodBoardLoading: true,
        ),
        OutfitSuggestion(
          id: 'outfit_2',
          title: 'Effortless Chic',
          styleReasoning:
              'Relaxed silhouettes with intentional details. '
              'This look reads put-together without appearing to try too hard.',
          items: const [
            OutfitItem(
                name: 'Wrap Dress', category: 'Dress', color: 'Terracotta'),
            OutfitItem(
                name: 'Strappy Sandals', category: 'Shoes', color: 'Nude'),
            OutfitItem(
                name: 'Gold Hoops', category: 'Accessory', color: 'Gold'),
            OutfitItem(
                name: 'Mini Crossbody', category: 'Bag', color: 'Cream'),
          ],
          isMoodBoardLoading: true,
        ),
        OutfitSuggestion(
          id: 'outfit_3',
          title: 'Modern Edge',
          styleReasoning:
              'A confident, fashion-forward look with unexpected contrasts. '
              'The mix of textures creates visual interest that\'s memorable.',
          items: const [
            OutfitItem(
                name: 'Leather Trousers',
                category: 'Bottoms',
                color: 'Black'),
            OutfitItem(
                name: 'Oversized Knit', category: 'Tops', color: 'Ivory'),
            OutfitItem(
                name: 'Ankle Boots', category: 'Shoes', color: 'Black'),
            OutfitItem(
                name: 'Statement Belt',
                category: 'Accessory',
                color: 'Gold'),
          ],
          isMoodBoardLoading: true,
        ),
      ];
}
