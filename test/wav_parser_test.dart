import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:malayalam_transcriber/data/services/wav_parser.dart';

Uint8List _ascii(String s) => Uint8List.fromList(s.codeUnits);

Uint8List _u32(int value) {
  final bd = ByteData(4)..setUint32(0, value, Endian.little);
  return bd.buffer.asUint8List();
}

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('wav_parser_test_');
  });

  tearDown(() async {
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('returns offset 44 for standard 44-byte PCM WAV header', () async {
    final file = File('${tempDir.path}/standard.wav');
    final bytes = BytesBuilder()
      ..add(_ascii('RIFF'))
      ..add(_u32(36 + 8))
      ..add(_ascii('WAVE'))
      ..add(_ascii('fmt '))
      ..add(_u32(16))
      ..add(Uint8List(16))
      ..add(_ascii('data'))
      ..add(_u32(8))
      ..add(Uint8List(8));
    await file.writeAsBytes(bytes.toBytes());

    final raf = file.openSync();
    try {
      expect(findWavDataOffset(raf), 44);
    } finally {
      raf.closeSync();
    }
  });

  test('skips extra odd-length chunks and pads to word boundary', () async {
    final file = File('${tempDir.path}/extra_chunks.wav');
    final bytes = BytesBuilder()
      ..add(_ascii('RIFF'))
      ..add(_u32(100))
      ..add(_ascii('WAVE'))
      ..add(_ascii('fmt '))
      ..add(_u32(16))
      ..add(Uint8List(16))
      ..add(_ascii('JUNK'))
      ..add(_u32(3)) // Odd size -> padded to 4 bytes
      ..add(Uint8List(4))
      ..add(_ascii('data'))
      ..add(_u32(4))
      ..add(Uint8List(4));
    await file.writeAsBytes(bytes.toBytes());

    final raf = file.openSync();
    try {
      // 12 (RIFF) + 8+16 (fmt ) + 8+4 (JUNK + pad) + 8 (data hdr) = 56
      expect(findWavDataOffset(raf), 56);
    } finally {
      raf.closeSync();
    }
  });

  test('throws FormatException on non-WAV or missing data chunk', () async {
    final badHeader = File('${tempDir.path}/bad.wav');
    await badHeader.writeAsBytes(_ascii('NOT_A_WAV_FILE_123'));

    final badRaf = badHeader.openSync();
    try {
      expect(() => findWavDataOffset(badRaf), throwsFormatException);
    } finally {
      badRaf.closeSync();
    }

    final noData = File('${tempDir.path}/nodata.wav');
    final bytes = BytesBuilder()
      ..add(_ascii('RIFF'))
      ..add(_u32(28))
      ..add(_ascii('WAVE'))
      ..add(_ascii('fmt '))
      ..add(_u32(16))
      ..add(Uint8List(16));
    await noData.writeAsBytes(bytes.toBytes());

    final noDataRaf = noData.openSync();
    try {
      expect(() => findWavDataOffset(noDataRaf), throwsFormatException);
    } finally {
      noDataRaf.closeSync();
    }
  });
}
