import 'dart:io';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:sherpa_onnx/sherpa_onnx.dart' as so;

import 'data/services/wav_parser.dart';
import 'domain/models/model_asset.dart';

typedef Msg = ({double start, double end, double total, String text});

/// Runs offline VAD + IndicConformer CTC transcription on [wav] in a background
/// isolate, resuming from [from] seconds.
Stream<Msg> runWorker(String wav, String root, double from) async* {
  if (!File(wav).existsSync()) {
    throw StateError('Audio file not found: $wav');
  }
  if (!areModelsReady(root)) {
    throw StateError('Speech recognition models are missing. Please download them first.');
  }

  final port = ReceivePort();
  await Isolate.spawn(
    _work,
    (port.sendPort, wav, root, from),
    onError: port.sendPort,
    onExit: port.sendPort,
  );

  try {
    await for (final m in port) {
      if (m == null) {
        throw StateError('Transcription stopped early. Tap play to resume.');
      }
      if (m == true) break;
      if (m is List) {
        throw StateError(m.first.toString());
      }
      yield m as Msg;
    }
  } finally {
    port.close();
  }
}

void _work((SendPort, String, String, double) job) {
  final (out, wav, root, from) = job;
  so.initBindings();

  so.OfflineRecognizer? rec;
  so.VoiceActivityDetector? vad;
  RandomAccessFile? file;

  try {
    rec = so.OfflineRecognizer(
      so.OfflineRecognizerConfig(
        model: so.OfflineModelConfig(
          nemoCtc: so.OfflineNemoEncDecCtcModelConfig(
            model: '$root/ml_model.onnx',
          ),
          tokens: '$root/ml_tokens.txt',
          numThreads: 2,
          debug: false,
          provider: 'cpu',
        ),
      ),
    );

    vad = so.VoiceActivityDetector(
      config: so.VadModelConfig(
        sileroVad: so.SileroVadModelConfig(
          model: '$root/silero_vad.onnx',
          minSilenceDuration: 0.5,
          minSpeechDuration: 0.25,
          maxSpeechDuration: 14,
        ),
        sampleRate: 16000,
        numThreads: 1,
      ),
      bufferSizeInSeconds: 60,
    );

    file = File(wav).openSync();
    final offset = findWavDataOffset(file);
    final dataBytes = max(0, file.lengthSync() - offset);
    final total = dataBytes / 32000;
    final totalSamples = dataBytes ~/ 2;
    final base = min(max(0, (from * 16000).round()), totalSamples);
    file.setPositionSync(offset + base * 2);

    void drain() {
      final activeVad = vad!;
      final activeRec = rec!;
      while (!activeVad.isEmpty()) {
        final seg = activeVad.front();
        const limit = 15 * 16000;
        // Silero's maxSpeechDuration is soft, so enforce a hard 15 s cap here.
        for (var i = 0; i < seg.samples.length; i += limit) {
          final part = Float32List.sublistView(
            seg.samples,
            i,
            min(i + limit, seg.samples.length),
          );
          if (part.length < 6400) continue; // Skip clips shorter than 0.4 s.
          final stream = activeRec.createStream();
          try {
            stream.acceptWaveform(samples: part, sampleRate: 16000);
            activeRec.decode(stream);
            final text = activeRec.getResult(stream).text.trim();
            final start = (base + seg.start + i) / 16000;
            out.send((
              start: start,
              end: start + part.length / 16000,
              total: total,
              text: text,
            ));
          } finally {
            stream.free();
          }
        }
        activeVad.pop();
      }
    }

    while (true) {
      final bytes = file.readSync(1024);
      if (bytes.isEmpty) break;
      final evenLength = bytes.length & ~1;
      if (evenLength == 0) break;
      final data = ByteData.sublistView(bytes, 0, evenLength);
      final samples = Float32List(evenLength ~/ 2);
      for (var i = 0; i < samples.length; i++) {
        samples[i] = data.getInt16(i * 2, Endian.little) / 32768.0;
      }
      vad.acceptWaveform(samples);
      drain();
    }

    vad.flush();
    drain();
    out.send((start: total, end: total, total: total, text: ''));
    out.send(true);
  } finally {
    file?.closeSync();
    vad?.free();
    rec?.free();
  }
}
