import 'package:flutter/foundation.dart';

import '../../../../data/repositories/transcription_repository.dart';
import '../../../../domain/models/transcript_session.dart';

/// Manages the home screen's sessions list, model readiness, and active tasks.
class HomeViewModel extends ChangeNotifier {
  HomeViewModel({required TranscriptionRepository repository})
      : _repository = repository;

  final TranscriptionRepository _repository;

  List<TranscriptSession> _sessions = const [];
  List<TranscriptSession> get sessions => _sessions;

  bool get modelsReady => _repository.modelsReady;

  String? _busyMessage;
  String? get busyMessage => _busyMessage;

  double? _busyProgress;
  double? get busyProgress => _busyProgress;

  bool get isBusy => _busyMessage != null;

  String? _errorMessage;
  String? get errorMessage => _errorMessage;

  void clearError() {
    if (_errorMessage == null) return;
    _errorMessage = null;
    notifyListeners();
  }

  Future<void> refresh() async {
    _sessions = await _repository.listSessions();
    notifyListeners();
  }

  Future<T?> _runGuarded<T>(
    String initialStatus,
    Future<T> Function() action, {
    bool stopServiceOnFinish = true,
  }) async {
    if (_busyMessage != null) return null;
    _errorMessage = null;
    _busyMessage = initialStatus;
    _busyProgress = null;
    notifyListeners();

    try {
      return await action();
    } catch (e) {
      _errorMessage = e.toString();
      notifyListeners();
      return null;
    } finally {
      if (stopServiceOnFinish) {
        await _repository.stopForegroundService();
      }
      _busyMessage = null;
      _busyProgress = null;
      await refresh();
    }
  }

  Future<void> downloadModels() => _runGuarded(
        'Preparing model download…',
        () async {
          await _repository.downloadModels(
            onProgress: (asset, received, total) {
              if (total > 0) {
                final fraction = (received / total).clamp(0.0, 1.0);
                _busyProgress = fraction;
                _busyMessage =
                    'Downloading ${asset.fileName}: ${(fraction * 100).round()}%';
              } else {
                _busyProgress = null;
                _busyMessage = 'Downloading ${asset.fileName}…';
              }
              notifyListeners();
            },
          );
        },
        stopServiceOnFinish: false,
      );

  Future<void> importAudio() => _runGuarded(
        'Selecting audio file…',
        () async {
          _busyMessage = 'Preparing audio…';
          notifyListeners();
          final sessionId = await _repository.importAndPrepareAudio();
          if (sessionId == null) return;
          await refresh();
          await _transcribeInternal(sessionId);
        },
      );

  /// Starts microphone recording and invokes [waitForUserStop] while the
  /// recording beacon UI is visible, then transcribes the saved recording.
  Future<void> recordDiscussion(Future<void> Function() waitForUserStop) =>
      _runGuarded(
        'Starting recording…',
        () async {
          final wavPath = await _repository.beginRecording();
          _busyMessage = 'Recording discussion…';
          notifyListeners();

          try {
            await waitForUserStop();
          } catch (e) {
            await _repository.abortRecording(wavPath);
            rethrow;
          }

          _busyMessage = 'Saving recording…';
          notifyListeners();
          final stamp = DateTime.now().toString().substring(0, 16);
          final sessionId = await _repository.finishRecordingAndSaveSession(
            wavPath: wavPath,
            title: 'Discussion $stamp',
          );
          await refresh();
          await _transcribeInternal(sessionId);
        },
      );

  Future<void> transcribeSession(int sessionId) => _runGuarded(
        'Starting transcription…',
        () => _transcribeInternal(sessionId),
      );

  Future<void> _transcribeInternal(int sessionId) async {
    _busyMessage = 'Transcribing…';
    _busyProgress = null;
    notifyListeners();

    await _repository.transcribeSession(
      sessionId,
      onProgress: (done, total) {
        _busyProgress = total > 0 ? (done / total).clamp(0.0, 1.0) : null;
        _busyMessage =
            'Transcribing ${formatClock(done)} / ${formatClock(total)}';
        notifyListeners();
      },
    );
  }

  Future<void> renameSession(int sessionId, String title) async {
    final trimmed = title.trim();
    if (trimmed.isEmpty) return;
    await _repository.renameSession(sessionId, trimmed);
    await refresh();
  }

  Future<void> deleteSession(TranscriptSession session) async {
    await _repository.deleteSession(session);
    await refresh();
  }
}
