import 'dart:io';

import 'package:ffmpeg_kit_flutter_new_audio/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_new_audio/return_code.dart';
import 'package:file_picker/file_picker.dart';
import 'package:record/record.dart';

/// Supported extensions for imported audio files.
const List<String> supportedAudioExtensions = [
  'mp3',
  'm4a',
  'wav',
  'ogg',
  'aac',
  'opus',
  'flac',
];

/// Wraps microphone recording, file picking, and FFmpeg 16 kHz PCM conversion.
class AudioService {
  AudioRecorder? _activeRecorder;

  Future<bool> hasMicrophonePermission() async {
    final recorder = AudioRecorder();
    try {
      return await recorder.hasPermission();
    } finally {
      await recorder.dispose();
    }
  }

  Future<void> startRecording(String outputWavPath) async {
    await stopRecording();
    final recorder = AudioRecorder();
    final permitted = await recorder.hasPermission();
    if (!permitted) {
      await recorder.dispose();
      throw StateError('Microphone permission denied');
    }
    _activeRecorder = recorder;
    await recorder.start(
      const RecordConfig(
        encoder: AudioEncoder.wav,
        sampleRate: 16000,
        numChannels: 1,
      ),
      path: outputWavPath,
    );
  }

  Future<void> stopRecording() async {
    final recorder = _activeRecorder;
    _activeRecorder = null;
    if (recorder == null) return;
    try {
      if (await recorder.isRecording()) {
        await recorder.stop();
      }
    } finally {
      await recorder.dispose();
    }
  }

  Future<PlatformFile?> pickAudioFile() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: supportedAudioExtensions,
    );
    if (result == null || result.files.isEmpty) return null;
    return result.files.single;
  }

  Future<void> convertToMono16kWav({
    required String inputPath,
    required String outputWavPath,
  }) async {
    final session = await FFmpegKit.executeWithArguments([
      '-y',
      '-i',
      inputPath,
      '-ar',
      '16000',
      '-ac',
      '1',
      '-c:a',
      'pcm_s16le',
      outputWavPath,
    ]);
    final returnCode = await session.getReturnCode();
    if (!ReturnCode.isSuccess(returnCode)) {
      final outFile = File(outputWavPath);
      if (outFile.existsSync()) {
        await outFile.delete();
      }
      throw StateError('Could not convert audio file to 16 kHz WAV');
    }
  }
}
