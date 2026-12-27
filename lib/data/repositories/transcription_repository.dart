import 'dart:io';

import 'package:flutter_foreground_task/flutter_foreground_task.dart';

import '../../domain/models/model_asset.dart';
import '../../domain/models/transcript_session.dart';
import '../../worker.dart';
import '../services/audio_service.dart';
import '../services/database_service.dart';
import '../services/foreground_task_service.dart';
import '../services/model_download_service.dart';

typedef TranscriptionProgressCallback = void Function(
  double doneSeconds,
  double totalSeconds,
);

/// Coordinates local database state, audio capture/conversion, model downloads,
/// foreground service lifecycle, and isolate transcription.
class TranscriptionRepository {
  TranscriptionRepository({
    required String rootDir,
    required DatabaseService databaseService,
    required ModelDownloadService modelDownloadService,
    required AudioService audioService,
    required ForegroundTaskService foregroundTaskService,
  })  : _rootDir = rootDir,
        _database = databaseService,
        _modelDownload = modelDownloadService,
        _audio = audioService,
        _foreground = foregroundTaskService;

  final String _rootDir;
  final DatabaseService _database;
  final ModelDownloadService _modelDownload;
  final AudioService _audio;
  final ForegroundTaskService _foreground;

  String get rootDir => _rootDir;

  bool get modelsReady => areModelsReady(_rootDir);

  Future<List<TranscriptSession>> listSessions() => _database.listSessions();

  Future<List<TranscriptSegment>> listSegments(int sessionId) =>
      _database.listSegments(sessionId);

  Future<void> downloadModels({DownloadProgressCallback? onProgress}) =>
      _modelDownload.downloadMissingAssets(
        rootDir: _rootDir,
        onProgress: onProgress,
      );

  String _createWavPath() =>
      '$_rootDir/${DateTime.now().millisecondsSinceEpoch}.wav';

  Future<int?> importAndPrepareAudio() async {
    final picked = await _audio.pickAudioFile();
    if (picked == null) return null;

    final sourcePath = picked.path;
    if (sourcePath == null || sourcePath.isEmpty) {
      throw StateError('Selected file is unavailable on local storage');
    }

    await _foreground.startOrUpdate(
      text: 'Preparing audio',
      serviceTypes: const [ForegroundServiceTypes.dataSync],
    );

    final outWav = _createWavPath();
    await _audio.convertToMono16kWav(
      inputPath: sourcePath,
      outputWavPath: outWav,
    );
    return _database.insertSession(title: picked.name, wavPath: outWav);
  }

  Future<bool> hasMicrophonePermission() => _audio.hasMicrophonePermission();

  Future<String> beginRecording() async {
    final permitted = await _audio.hasMicrophonePermission();
    if (!permitted) {
      throw StateError('Microphone permission denied');
    }
    await _foreground.startOrUpdate(
      text: 'Recording discussion',
      serviceTypes: const [
        ForegroundServiceTypes.microphone,
        ForegroundServiceTypes.dataSync,
      ],
    );
    final outWav = _createWavPath();
    await _audio.startRecording(outWav);
    await _foreground.enableWakelock();
    return outWav;
  }

  Future<int> finishRecordingAndSaveSession({
    required String wavPath,
    required String title,
  }) async {
    try {
      await _audio.stopRecording();
    } finally {
      await _foreground.disableWakelock();
    }
    return _database.insertSession(title: title, wavPath: wavPath);
  }

  Future<void> abortRecording(String wavPath) async {
    try {
      await _audio.stopRecording();
    } finally {
      await _foreground.disableWakelock();
    }
    final wavFile = File(wavPath);
    if (wavFile.existsSync()) {
      await wavFile.delete();
    }
  }

  Future<void> transcribeSession(
    int sessionId, {
    TranscriptionProgressCallback? onProgress,
  }) async {
    final session = await _database.getSession(sessionId);
    if (session == null) {
      throw StateError('Session not found');
    }

    await _foreground.startOrUpdate(
      text: 'Transcribing audio',
      serviceTypes: const [ForegroundServiceTypes.dataSync],
    );
    await _foreground.enableWakelock();

    try {
      await for (final msg in runWorker(
        session.wavPath,
        _rootDir,
        session.doneSeconds,
      )) {
        await _database.appendSegmentAndProgress(
          sessionId: sessionId,
          startSeconds: msg.start,
          endSeconds: msg.end,
          totalSeconds: msg.total,
          text: msg.text,
        );
        onProgress?.call(msg.end, msg.total);
        await _foreground.startOrUpdate(
          text:
              'Transcribing ${formatClock(msg.end)} / ${formatClock(msg.total)}',
          serviceTypes: const [ForegroundServiceTypes.dataSync],
        );
      }
      await _database.markCompleted(sessionId);
    } finally {
      await _foreground.disableWakelock();
    }
  }

  Future<void> renameSession(int sessionId, String newTitle) =>
      _database.renameSession(sessionId, newTitle.trim());

  Future<void> deleteSession(TranscriptSession session) async {
    await _database.deleteSession(session.id);
    final wavFile = File(session.wavPath);
    if (wavFile.existsSync()) {
      await wavFile.delete();
    }
    final txtFile = File('$_rootDir/transcript_${session.id}.txt');
    if (txtFile.existsSync()) {
      await txtFile.delete();
    }
  }

  Future<File> writeTranscriptExportFile(int sessionId, String content) =>
      File('$_rootDir/transcript_$sessionId.txt').writeAsString(content);

  Future<void> stopForegroundService() => _foreground.stop();
}
