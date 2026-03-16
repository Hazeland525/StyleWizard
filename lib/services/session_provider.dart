import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import '../models/style_session.dart';
import 'style_api_service.dart';

class SessionProvider with ChangeNotifier {
  StyleSession _session = StyleSession(
    sessionId: '',
    createdAt: DateTime.now(),
    state: SessionState.idle,
  );

  final StyleApiService _api;
  LiveAgentSession? _liveSession;

  SessionProvider({StyleApiService? api})
      : _api = api ?? StyleApiService();

  StyleSession get session => _session;
  SessionState get state => _session.state;
  List<OutfitSuggestion> get suggestions => _session.suggestions;
  List<AgentMessage> get conversation => _session.conversation;
  bool get isAgentActive => _liveSession?.isActive ?? false;

  Future<void> initSession() async {
    final id = await _api.createSession();
    _session = StyleSession(
      sessionId: id,
      createdAt: DateTime.now(),
      state: SessionState.idle,
    );
    notifyListeners();
  }

  void setOccasion(OccasionModel occasion) {
    _session = _session.copyWith(
      occasion: occasion,
      state: SessionState.idle,
    );
    notifyListeners();
  }

  void setClosetImage(Uint8List bytes, {String? path}) {
    _session = _session.copyWith(
      closetImageBytes: bytes,
      closetImagePath: path,
      state: SessionState.idle,
    );
    notifyListeners();
  }

  Future<void> startLiveAgent() async {
    if (_session.sessionId.isEmpty) await initSession();

    _setState(SessionState.agentThinking);

    try {
      final closetGcsUri = _session.closetImageBytes != null
          ? await _api.uploadClosetImage(
              sessionId: _session.sessionId,
              imageBytes: _session.closetImageBytes!,
            )
          : '';

      _liveSession = await _api.startLiveAgent(
        sessionId: _session.sessionId,
        occasionTranscription: _session.occasion?.transcription ?? '',
        closetImageGcsUri: closetGcsUri,
      );

      _liveSession!.onMessage(_onAgentMessage);
      _liveSession!.onStateChange(_setState);

      await _liveSession!.start();
    } catch (e, stack) {
      debugPrint('SessionProvider: startLiveAgent error: $e');
      debugPrint('SessionProvider: $stack');
      _session = _session.copyWith(
        state: SessionState.error,
        errorMessage: 'Could not connect to style advisor: $e',
      );
      notifyListeners();
    }
  }

  Future<void> sendUserMessage(String text) async {
    await _liveSession?.sendUserMessage(text);
  }

  Future<void> requestOutfitSuggestions() async {
    if (_liveSession == null) return;

    final rawSuggestions = await _liveSession!.requestSuggestions();
    _session = _session.copyWith(suggestions: rawSuggestions);
    notifyListeners();

    // Generate mood boards concurrently
    for (var i = 0; i < rawSuggestions.length; i++) {
      _generateMoodBoard(i);
    }
  }

  Future<void> _generateMoodBoard(int index) async {
    try {
      final imageBytes = await _api.generateMoodBoard(
        sessionId: _session.sessionId,
        suggestion: _session.suggestions[index],
        occasionContext: _session.occasion?.transcription ?? '',
      );

      final updated = List<OutfitSuggestion>.from(_session.suggestions);
      updated[index] = updated[index].copyWith(
        moodBoardImageBytes: imageBytes,
        isMoodBoardLoading: false,
      );
      _session = _session.copyWith(suggestions: updated);
      notifyListeners();
    } catch (e) {
      final updated = List<OutfitSuggestion>.from(_session.suggestions);
      updated[index] = updated[index].copyWith(isMoodBoardLoading: false);
      _session = _session.copyWith(suggestions: updated);
      notifyListeners();
    }
  }

  Future<void> interruptAgent() async {
    await _liveSession?.interrupt();
  }

  void completeSession() {
    _setState(SessionState.complete);
    _liveSession?.close();
  }

  void resetSession() {
    _liveSession?.close();
    _liveSession = null;
    _session = StyleSession(
      sessionId: '',
      createdAt: DateTime.now(),
      state: SessionState.idle,
    );
    notifyListeners();
  }

  void _onAgentMessage(AgentMessage message) {
    final updated = List<AgentMessage>.from(_session.conversation)
      ..add(message);
    _session = _session.copyWith(conversation: updated);
    notifyListeners();
  }

  void _setState(SessionState state) {
    _session = _session.copyWith(state: state);
    notifyListeners();
  }

  @override
  void dispose() {
    _liveSession?.close();
    _api.dispose();
    super.dispose();
  }
}
