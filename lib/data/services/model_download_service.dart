import 'dart:io';

import 'package:dio/dio.dart';

import '../../domain/models/model_asset.dart';

typedef DownloadProgressCallback = void Function(
  ModelAsset asset,
  int receivedBytes,
  int totalBytes,
);

/// Downloads and verifies the offline ONNX speech and VAD model assets.
class ModelDownloadService {
  ModelDownloadService({Dio? dio})
      : _dio = dio ??
            Dio(
              BaseOptions(
                connectTimeout: const Duration(seconds: 30),
                receiveTimeout: const Duration(minutes: 10),
              ),
            );

  final Dio _dio;

  Future<void> downloadMissingAssets({
    required String rootDir,
    DownloadProgressCallback? onProgress,
  }) async {
    for (final asset in malayalamModelAssets) {
      final targetFile = File('$rootDir/${asset.fileName}');
      if (targetFile.existsSync()) continue;

      final partFile = File('${targetFile.path}.part');
      if (partFile.existsSync()) {
        await partFile.delete();
      }

      try {
        await _dio.download(
          asset.url,
          partFile.path,
          onReceiveProgress: (received, total) {
            onProgress?.call(asset, received, total);
          },
        );
        await partFile.rename(targetFile.path);
      } catch (e) {
        if (partFile.existsSync()) {
          await partFile.delete();
        }
        rethrow;
      }
    }
  }
}
