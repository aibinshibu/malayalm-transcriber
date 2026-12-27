import 'dart:io';

/// Describes a downloadable model or vocabulary file required for offline ASR.
class ModelAsset {
  const ModelAsset({
    required this.fileName,
    required this.url,
    required this.displayName,
  });

  final String fileName;
  final String url;
  final String displayName;
}


const String indicConformerBaseUrl =
    'https://huggingface.co/jeswinjestin/sherpa-onnx-nemo-ctc-indicconformer-malayalam/resolve/main';

const List<ModelAsset> malayalamModelAssets = [
  ModelAsset(
    fileName: 'ml_model.onnx',
    url: '$indicConformerBaseUrl/model.onnx',
    displayName: 'Malayalam Conformer Model',
  ),
  ModelAsset(
    fileName: 'ml_tokens.txt',
    url: '$indicConformerBaseUrl/tokens.txt',
    displayName: 'Vocabulary Tokens',
  ),
  ModelAsset(
    fileName: 'silero_vad.onnx',
    url:
        'https://github.com/k2-fsa/sherpa-onnx/releases/download/asr-models/silero_vad.onnx',
    displayName: 'Silero Voice Activity Detector',
  ),
];

/// Returns true when every required model file exists under [rootDir].
bool areModelsReady(String rootDir) {
  return malayalamModelAssets.every(
    (asset) => File('$rootDir/${asset.fileName}').existsSync(),
  );
}
