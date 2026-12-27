import 'dart:io';
import 'dart:typed_data';

/// Finds the byte offset of the PCM `data` chunk payload in a RIFF/WAVE file.
///
/// Throws a [FormatException] if the file is not a valid WAV container or lacks
/// a `data` subchunk.
int findWavDataOffset(RandomAccessFile file) {
  final fileLength = file.lengthSync();
  if (fileLength < 12) {
    throw const FormatException('Invalid WAV file: header too short');
  }

  file.setPositionSync(0);
  final riffHeader = file.readSync(12);
  if (riffHeader.length < 12 ||
      String.fromCharCodes(riffHeader, 0, 4) != 'RIFF' ||
      String.fromCharCodes(riffHeader, 8, 12) != 'WAVE') {
    throw const FormatException('Invalid WAV file: missing RIFF/WAVE header');
  }

  var pos = 12;
  while (pos + 8 <= fileLength) {
    file.setPositionSync(pos);
    final chunkHeader = file.readSync(8);
    if (chunkHeader.length < 8) break;

    final chunkId = String.fromCharCodes(chunkHeader, 0, 4);
    final chunkSize = ByteData.sublistView(chunkHeader).getUint32(4, Endian.little);
    final payloadOffset = pos + 8;

    if (chunkId == 'data') {
      if (payloadOffset > fileLength) {
        throw const FormatException('Invalid WAV file: truncated data chunk');
      }
      return payloadOffset;
    }

    // RIFF chunks are word-aligned (padded to an even byte boundary).
    final paddedSize = chunkSize + (chunkSize & 1);
    final nextPos = payloadOffset + paddedSize;
    if (nextPos <= pos) {
      throw const FormatException('Invalid WAV file: malformed chunk size');
    }
    pos = nextPos;
  }

  throw const FormatException('Invalid WAV file: missing data chunk');
}
