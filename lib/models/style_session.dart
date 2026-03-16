import 'dart:typed_data';

enum SessionState {
  idle,
  recordingOccasion,
  capturingCloset,
  agentThinking,
  agentSpeaking,
  generatingMoodBoard,
  complete,
  error,
}

class OccasionModel {
  final String transcription;
  final String audioPath;
  final DateTime recordedAt;

  const OccasionModel({
    required this.transcription,
    required this.audioPath,
    required this.recordedAt,
  });

  OccasionModel copyWith({
    String? transcription,
    String? audioPath,
    DateTime? recordedAt,
  }) {
    return OccasionModel(
      transcription: transcription ?? this.transcription,
      audioPath: audioPath ?? this.audioPath,
      recordedAt: recordedAt ?? this.recordedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'transcription': transcription,
        'audioPath': audioPath,
        'recordedAt': recordedAt.toIso8601String(),
      };
}

class OutfitItem {
  final String name;
  final String category;
  final String color;
  final String? description;

  const OutfitItem({
    required this.name,
    required this.category,
    required this.color,
    this.description,
  });

  factory OutfitItem.fromJson(Map<String, dynamic> json) {
    return OutfitItem(
      name: json['name'] as String,
      category: json['category'] as String,
      color: json['color'] as String,
      description: json['description'] as String?,
    );
  }
}

class OutfitSuggestion {
  final String id;
  final String title;
  final String styleReasoning;
  final List<OutfitItem> items;
  final String? moodBoardImageUrl;
  final Uint8List? moodBoardImageBytes;
  final bool isMoodBoardLoading;

  const OutfitSuggestion({
    required this.id,
    required this.title,
    required this.styleReasoning,
    required this.items,
    this.moodBoardImageUrl,
    this.moodBoardImageBytes,
    this.isMoodBoardLoading = false,
  });

  OutfitSuggestion copyWith({
    String? id,
    String? title,
    String? styleReasoning,
    List<OutfitItem>? items,
    String? moodBoardImageUrl,
    Uint8List? moodBoardImageBytes,
    bool? isMoodBoardLoading,
  }) {
    return OutfitSuggestion(
      id: id ?? this.id,
      title: title ?? this.title,
      styleReasoning: styleReasoning ?? this.styleReasoning,
      items: items ?? this.items,
      moodBoardImageUrl: moodBoardImageUrl ?? this.moodBoardImageUrl,
      moodBoardImageBytes: moodBoardImageBytes ?? this.moodBoardImageBytes,
      isMoodBoardLoading: isMoodBoardLoading ?? this.isMoodBoardLoading,
    );
  }

  factory OutfitSuggestion.fromJson(Map<String, dynamic> json) {
    return OutfitSuggestion(
      id: json['id'] as String,
      title: json['title'] as String,
      styleReasoning: json['styleReasoning'] as String,
      items: (json['items'] as List<dynamic>)
          .map((e) => OutfitItem.fromJson(e as Map<String, dynamic>))
          .toList(),
      moodBoardImageUrl: json['moodBoardImageUrl'] as String?,
    );
  }
}

class AgentMessage {
  final String text;
  final bool isAgent;
  final DateTime timestamp;

  const AgentMessage({
    required this.text,
    required this.isAgent,
    required this.timestamp,
  });
}

class StyleSession {
  final String sessionId;
  final OccasionModel? occasion;
  final Uint8List? closetImageBytes;
  final String? closetImagePath;
  final List<OutfitSuggestion> suggestions;
  final List<AgentMessage> conversation;
  final SessionState state;
  final String? errorMessage;
  final DateTime createdAt;

  const StyleSession({
    required this.sessionId,
    this.occasion,
    this.closetImageBytes,
    this.closetImagePath,
    this.suggestions = const [],
    this.conversation = const [],
    this.state = SessionState.idle,
    this.errorMessage,
    required this.createdAt,
  });

  StyleSession copyWith({
    String? sessionId,
    OccasionModel? occasion,
    Uint8List? closetImageBytes,
    String? closetImagePath,
    List<OutfitSuggestion>? suggestions,
    List<AgentMessage>? conversation,
    SessionState? state,
    String? errorMessage,
    DateTime? createdAt,
  }) {
    return StyleSession(
      sessionId: sessionId ?? this.sessionId,
      occasion: occasion ?? this.occasion,
      closetImageBytes: closetImageBytes ?? this.closetImageBytes,
      closetImagePath: closetImagePath ?? this.closetImagePath,
      suggestions: suggestions ?? this.suggestions,
      conversation: conversation ?? this.conversation,
      state: state ?? this.state,
      errorMessage: errorMessage ?? this.errorMessage,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  bool get hasOccasion => occasion != null;
  bool get hasClosetImage => closetImageBytes != null || closetImagePath != null;
  bool get hasSuggestions => suggestions.isNotEmpty;
  bool get isComplete => state == SessionState.complete;
}
