import 'dart:io';

import 'package:flutter/foundation.dart';

import '../../../../data/repositories/transcription_repository.dart';
import '../../../../domain/models/transcript_session.dart';

/// Loads and formats transcript segments for a single session.
class TranscriptViewModel extends ChangeNotifier {
  TranscriptViewModel({
    required this.session,
    required TranscriptionRepository repository,
  }) : _repository = repository;

  final TranscriptSession session;
  final TranscriptionRepository _repository;

  List<TranscriptSegment> _segments = const [];
  List<TranscriptSegment> get segments => _segments;

  bool _isLoading = true;
  bool get isLoading => _isLoading;

  String _searchQuery = '';
  String get searchQuery => _searchQuery;

  List<TranscriptSegment> get filteredSegments {
    final query = _searchQuery.trim().toLowerCase();
    if (query.isEmpty) return _segments;
    return _segments
        .where((segment) => segment.text.toLowerCase().contains(query))
        .toList();
  }

  String get timestampedText {
    return filteredSegments
        .map(
          (s) =>
              '[${formatClock(s.startSeconds)} - ${formatClock(s.endSeconds)}] ${s.text}',
        )
        .join('\n\n');
  }

  String get continuousText {
    return filteredSegments.map((s) => s.text).join(' ');
  }

  Future<void> load() async {
    _isLoading = true;
    notifyListeners();
    try {
      _segments = await _repository.listSegments(session.id);
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void setSearchQuery(String query) {
    if (_searchQuery == query) return;
    _searchQuery = query;
    notifyListeners();
  }

  Future<File> exportTimestampedFile() =>
      _repository.writeTranscriptExportFile(session.id, timestampedText);
}
