class MeetingSession {
  final String id;
  final String title;
  final DateTime createdAt;
  final DateTime? completedAt;
  final int durationMs;
  final String language;
  final String? audioPath;
  final String? fullTranscript;
  final String? summary;
  final List<String> keyPoints;
  final List<ActionItem> actionItems;
  final List<SpeakerSegment> speakerSegments;

  /// Speaker → role-in-conversation, produced by the LLM analysis (empty
  /// for pre-roles meetings; shown in the Speaker Breakdown).
  final List<SpeakerRole> speakerRoles;

  /// Free-form notes written during the recording (Fase 5); no timestamps.
  final List<String> notes;
  final MeetingStatus status;

  MeetingSession({
    required this.id,
    required this.title,
    required this.createdAt,
    this.completedAt,
    this.durationMs = 0,
    this.language = 'auto',
    this.audioPath,
    this.fullTranscript,
    this.summary,
    this.keyPoints = const [],
    this.actionItems = const [],
    this.speakerSegments = const [],
    this.speakerRoles = const [],
    this.notes = const [],
    this.status = MeetingStatus.recording,
  });

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'createdAt': createdAt.toIso8601String(),
      'completedAt': completedAt?.toIso8601String(),
      'durationMs': durationMs,
      'language': language,
      'audioPath': audioPath,
      'fullTranscript': fullTranscript,
      'summary': summary,
      'keyPoints': keyPoints,
      'actionItems': actionItems.map((e) => e.toJson()).toList(),
      'speakerSegments': speakerSegments.map((e) => e.toJson()).toList(),
      'speakerRoles': speakerRoles.map((e) => e.toJson()).toList(),
      'notes': notes,
      'status': status.name,
    };
  }

  factory MeetingSession.fromJson(Map<String, dynamic> json) {
    return MeetingSession(
      id: json['id'],
      title: json['title'],
      createdAt: DateTime.parse(json['createdAt']),
      completedAt: json['completedAt'] != null
          ? DateTime.parse(json['completedAt'])
          : null,
      durationMs: json['durationMs'] ?? 0,
      language: json['language'] ?? 'auto',
      audioPath: json['audioPath'],
      fullTranscript: json['fullTranscript'],
      summary: json['summary'],
      keyPoints:
          (json['keyPoints'] as List?)?.map((e) => e as String).toList() ??
          const [],
      actionItems:
          (json['actionItems'] as List?)
              ?.map((e) => ActionItem.fromJson(e))
              .toList() ??
          [],
      speakerSegments:
          (json['speakerSegments'] as List?)
              ?.map((e) => SpeakerSegment.fromJson(e))
              .toList() ??
          [],
      speakerRoles:
          (json['speakerRoles'] as List?)
              ?.map((e) => SpeakerRole.fromJson(e))
              .toList() ??
          const [],
      notes:
          (json['notes'] as List?)?.map((e) => e as String).toList() ??
          const [],
      status: MeetingStatus.values.firstWhere(
        (e) => e.name == json['status'],
        orElse: () => MeetingStatus.recording,
      ),
    );
  }

  MeetingSession copyWith({
    String? title,
    DateTime? completedAt,
    int? durationMs,
    String? language,
    String? fullTranscript,
    String? summary,
    List<String>? keyPoints,
    List<ActionItem>? actionItems,
    List<SpeakerSegment>? speakerSegments,
    List<SpeakerRole>? speakerRoles,
    List<String>? notes,
    MeetingStatus? status,
  }) {
    return MeetingSession(
      id: id,
      title: title ?? this.title,
      createdAt: createdAt,
      completedAt: completedAt ?? this.completedAt,
      durationMs: durationMs ?? this.durationMs,
      language: language ?? this.language,
      audioPath: audioPath,
      fullTranscript: fullTranscript ?? this.fullTranscript,
      summary: summary ?? this.summary,
      keyPoints: keyPoints ?? this.keyPoints,
      actionItems: actionItems ?? this.actionItems,
      speakerSegments: speakerSegments ?? this.speakerSegments,
      speakerRoles: speakerRoles ?? this.speakerRoles,
      notes: notes ?? this.notes,
      status: status ?? this.status,
    );
  }

  String get durationFormatted {
    final duration = Duration(milliseconds: durationMs);
    final hours = duration.inHours;
    final minutes = duration.inMinutes.remainder(60);
    final seconds = duration.inSeconds.remainder(60);
    if (hours > 0) {
      return '${hours.toString().padLeft(2, '0')}:${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
    }
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  String get previewSummary {
    if (summary != null && summary!.isNotEmpty) {
      return summary!.length > 100
          ? '${summary!.substring(0, 100)}...'
          : summary!;
    }
    if (fullTranscript != null && fullTranscript!.isNotEmpty) {
      return fullTranscript!.length > 100
          ? '${fullTranscript!.substring(0, 100)}...'
          : fullTranscript!;
    }
    return 'Processing...';
  }
}

enum MeetingStatus { recording, processing, completed, error }

class ActionItem {
  final String id;
  final String description;
  final bool completed;

  ActionItem({
    required this.id,
    required this.description,
    this.completed = false,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'description': description,
    'completed': completed,
  };

  factory ActionItem.fromJson(Map<String, dynamic> json) => ActionItem(
    id: json['id'],
    description: json['description'],
    completed: json['completed'] ?? false,
  );

  ActionItem copyWith({String? description, bool? completed}) => ActionItem(
    id: id,
    description: description ?? this.description,
    completed: completed ?? this.completed,
  );
}

class SpeakerSegment {
  final String speakerId;
  final String text;
  final int startTimeMs;
  final int endTimeMs;

  SpeakerSegment({
    required this.speakerId,
    required this.text,
    required this.startTimeMs,
    required this.endTimeMs,
  });

  Map<String, dynamic> toJson() => {
    'speakerId': speakerId,
    'text': text,
    'startTimeMs': startTimeMs,
    'endTimeMs': endTimeMs,
  };

  factory SpeakerSegment.fromJson(Map<String, dynamic> json) => SpeakerSegment(
    speakerId: json['speakerId'],
    text: json['text'],
    startTimeMs: json['startTimeMs'],
    endTimeMs: json['endTimeMs'],
  );
}

/// Speaker and their role in the conversation (LLM diarization output).
class SpeakerRole {
  final String name;
  final String role;

  const SpeakerRole({required this.name, required this.role});

  Map<String, dynamic> toJson() => {'name': name, 'role': role};

  factory SpeakerRole.fromJson(Map<String, dynamic> json) =>
      SpeakerRole(name: json['name'] ?? 'Speaker', role: json['role'] ?? '');
}
