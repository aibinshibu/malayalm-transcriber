import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:malayalam_transcriber/data/repositories/transcription_repository.dart';
import 'package:malayalam_transcriber/data/services/model_download_service.dart';
import 'package:malayalam_transcriber/domain/models/transcript_session.dart';
import 'package:malayalam_transcriber/main.dart';
import 'package:malayalam_transcriber/ui/features/home/view_models/home_view_model.dart';

class FakeTranscriptionRepository implements TranscriptionRepository {
  FakeTranscriptionRepository({
    this.ready = true,
    List<TranscriptSession>? initialSessions,
    Map<int, List<TranscriptSegment>>? segmentsBySession,
  })  : _sessions = List.of(initialSessions ?? const []),
        _segmentsBySession = Map.of(segmentsBySession ?? const {});

  bool ready;
  final List<TranscriptSession> _sessions;
  final Map<int, List<TranscriptSegment>> _segmentsBySession;

  @override
  String get rootDir => '/tmp';

  @override
  bool get modelsReady => ready;

  @override
  Future<List<TranscriptSession>> listSessions() async => List.of(_sessions);

  @override
  Future<List<TranscriptSegment>> listSegments(int sessionId) async =>
      List.of(_segmentsBySession[sessionId] ?? const []);

  @override
  Future<void> downloadModels({DownloadProgressCallback? onProgress}) async {
    ready = true;
  }

  @override
  Future<int?> importAndPrepareAudio() async => null;

  @override
  Future<bool> hasMicrophonePermission() async => true;

  @override
  Future<String> beginRecording() async => '/tmp/rec.wav';

  @override
  Future<int> finishRecordingAndSaveSession({
    required String wavPath,
    required String title,
  }) async =>
      1;

  @override
  Future<void> abortRecording(String wavPath) async {}

  @override
  Future<void> transcribeSession(
    int sessionId, {
    TranscriptionProgressCallback? onProgress,
  }) async {}

  @override
  Future<void> renameSession(int sessionId, String newTitle) async {
    final idx = _sessions.indexWhere((s) => s.id == sessionId);
    if (idx != -1) {
      _sessions[idx] = _sessions[idx].copyWith(title: newTitle);
    }
  }

  @override
  Future<void> deleteSession(TranscriptSession session) async {
    _sessions.removeWhere((s) => s.id == session.id);
  }

  @override
  Future<File> writeTranscriptExportFile(int sessionId, String content) async =>
      File('/tmp/transcript_$sessionId.txt');

  @override
  Future<void> stopForegroundService() async {}
}

void main() {
  testWidgets('shows download prompt when models are not ready', (tester) async {
    final repo = FakeTranscriptionRepository(ready: false);
    final vm = HomeViewModel(repository: repo);

    await tester.pumpWidget(
      MalayalamTranscriberApp(homeViewModel: vm, repository: repo),
    );
    await tester.pumpAndSettle();

    expect(find.text('Download Malayalam model (~200 MB)'), findsOneWidget);
    expect(find.text('Record Discussion'), findsNothing);
  });

  testWidgets('shows consent dialog on Record Discussion and opens Transcript',
      (tester) async {
    final repo = FakeTranscriptionRepository(
      ready: true,
      initialSessions: const [
        TranscriptSession(
          id: 1,
          title: 'Community Meeting',
          wavPath: '/tmp/1.wav',
          status: SessionStatus.completed,
          doneSeconds: 10,
          totalSeconds: 10,
        ),
      ],
      segmentsBySession: const {
        1: [
          TranscriptSegment(
            id: 1,
            sessionId: 1,
            startSeconds: 0,
            endSeconds: 4,
            text: 'നമസ്കാരം',
          ),
          TranscriptSegment(
            id: 2,
            sessionId: 1,
            startSeconds: 5,
            endSeconds: 9,
            text: 'സ്വാഗതം',
          ),
        ],
      },
    );
    final vm = HomeViewModel(repository: repo);

    await tester.pumpWidget(
      MalayalamTranscriberApp(homeViewModel: vm, repository: repo),
    );
    await tester.pumpAndSettle();

    expect(find.text('Record Discussion'), findsOneWidget);
    expect(find.text('Import Audio'), findsOneWidget);
    expect(find.text('Community Meeting'), findsOneWidget);

    await tester.tap(find.text('Record Discussion'));
    await tester.pumpAndSettle();

    final startButton = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Start'),
    );
    expect(startButton.onPressed, isNull);

    await tester.tap(find.byType(CheckboxListTile));
    await tester.pumpAndSettle();

    final enabledStart = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Start'),
    );
    expect(enabledStart.onPressed, isNotNull);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Community Meeting'));
    await tester.pumpAndSettle();

    expect(find.text('Timestamped'), findsOneWidget);
    expect(find.text('Continuous'), findsOneWidget);
    expect(find.textContaining('[00:00:00 - 00:00:04] നമസ്കാരം'), findsOneWidget);

    await tester.tap(find.text('Continuous'));
    await tester.pumpAndSettle();
    expect(find.text('നമസ്കാരം സ്വാഗതം'), findsOneWidget);
  });
}
