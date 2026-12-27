/// Status values persisted for each transcription session.
abstract final class SessionStatus {
  static const String incomplete = 'Incomplete';
  static const String completed = 'Completed';
}

/// Formats a duration in seconds as `HH:MM:SS`.
String formatClock(num seconds) {
  if (seconds.isNaN || seconds.isInfinite || seconds < 0) {
    return '00:00:00';
  }
  return Duration(seconds: seconds.toInt())
      .toString()
      .split('.')
      .first
      .padLeft(8, '0');
}

/// Domain model representing a recorded or imported audio transcription session.
class TranscriptSession {
  const TranscriptSession({
    required this.id,
    required this.title,
    required this.wavPath,
    required this.status,
    required this.doneSeconds,
    required this.totalSeconds,
  });

  final int id;
  final String title;
  final String wavPath;
  final String status;
  final double doneSeconds;
  final double totalSeconds;

  bool get isCompleted => status == SessionStatus.completed;

  double? get progress {
    if (totalSeconds <= 0) return null;
    return (doneSeconds / totalSeconds).clamp(0.0, 1.0);
  }

  factory TranscriptSession.fromMap(Map<String, Object?> map) {
    return TranscriptSession(
      id: (map['id'] as num).toInt(),
      title: map['title'] as String,
      wavPath: map['wav'] as String,
      status: map['status'] as String,
      doneSeconds: ((map['done'] as num?) ?? 0).toDouble(),
      totalSeconds: ((map['total'] as num?) ?? 0).toDouble(),
    );
  }

  TranscriptSession copyWith({
    int? id,
    String? title,
    String? wavPath,
    String? status,
    double? doneSeconds,
    double? totalSeconds,
  }) {
    return TranscriptSession(
      id: id ?? this.id,
      title: title ?? this.title,
      wavPath: wavPath ?? this.wavPath,
      status: status ?? this.status,
      doneSeconds: doneSeconds ?? this.doneSeconds,
      totalSeconds: totalSeconds ?? this.totalSeconds,
    );
  }
}

/// Domain model representing a single transcribed speech segment.
class TranscriptSegment {
  const TranscriptSegment({
    required this.id,
    required this.sessionId,
    required this.startSeconds,
    required this.endSeconds,
    required this.text,
  });

  final int id;
  final int sessionId;
  final double startSeconds;
  final double endSeconds;
  final String text;

  factory TranscriptSegment.fromMap(Map<String, Object?> map) {
    return TranscriptSegment(
      id: (map['id'] as num).toInt(),
      sessionId: (map['sid'] as num).toInt(),
      startSeconds: (map['start'] as num).toDouble(),
      endSeconds: (map['end'] as num).toDouble(),
      text: map['text'] as String,
    );
  }
}
