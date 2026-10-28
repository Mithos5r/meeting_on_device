class MeetingChunk {
  final String id;
  final String meetingId;
  final int startTimeMs;
  final int endTimeMs;
  final String audioPath;
  final String? transcript;
  final DateTime createdAt;

  MeetingChunk({
    required this.id,
    required this.meetingId,
    required this.startTimeMs,
    required this.endTimeMs,
    required this.audioPath,
    this.transcript,
    required this.createdAt,
  });

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'meetingId': meetingId,
      'startTimeMs': startTimeMs,
      'endTimeMs': endTimeMs,
      'audioPath': audioPath,
      'transcript': transcript,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory MeetingChunk.fromJson(Map<String, dynamic> json) {
    return MeetingChunk(
      id: json['id'],
      meetingId: json['meetingId'],
      startTimeMs: json['startTimeMs'],
      endTimeMs: json['endTimeMs'],
      audioPath: json['audioPath'],
      transcript: json['transcript'],
      createdAt: DateTime.parse(json['createdAt']),
    );
  }

  MeetingChunk copyWith({
    String? transcript,
  }) {
    return MeetingChunk(
      id: id,
      meetingId: meetingId,
      startTimeMs: startTimeMs,
      endTimeMs: endTimeMs,
      audioPath: audioPath,
      transcript: transcript ?? this.transcript,
      createdAt: createdAt,
    );
  }
}
