import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:malayalam_transcriber/domain/models/model_asset.dart';
import 'package:malayalam_transcriber/domain/models/transcript_session.dart';

void main() {
  test('formatClock formats durations and handles invalid values safely', () {
    expect(formatClock(0), '00:00:00');
    expect(formatClock(65), '00:01:05');
    expect(formatClock(3661), '01:01:01');
    expect(formatClock(-5), '00:00:00');
    expect(formatClock(double.nan), '00:00:00');
    expect(formatClock(double.infinity), '00:00:00');
  });

  test('TranscriptSession maps fields and computes progress', () {
    final session = TranscriptSession.fromMap({
      'id': 42,
      'title': 'Team Sync',
      'wav': '/tmp/test.wav',
      'status': SessionStatus.incomplete,
      'done': 15.0,
      'total': 60.0,
    });

    expect(session.id, 42);
    expect(session.title, 'Team Sync');
    expect(session.isCompleted, isFalse);
    expect(session.progress, closeTo(0.25, 1e-6));

    final completed = session.copyWith(status: SessionStatus.completed);
    expect(completed.isCompleted, isTrue);
  });

  test('areModelsReady requires all model assets to exist', () async {
    final dir = await Directory.systemTemp.createTemp('model_ready_test_');
    try {
      expect(areModelsReady(dir.path), isFalse);

      for (final asset in malayalamModelAssets) {
        await File('${dir.path}/${asset.fileName}').writeAsString('ok');
      }
      expect(areModelsReady(dir.path), isTrue);
    } finally {
      await dir.delete(recursive: true);
    }
  });
}
