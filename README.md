# Malayalam Transcriber

Offline Malayalam speech-to-text Android application built with Flutter, **sherpa-onnx** (AI4Bharat IndicConformer INT8 ONNX + Silero VAD), and FFmpeg.

## Features

- **100% Offline Transcription**: Downloads the Malayalam IndicConformer ONNX model (`model.int8.onnx`), vocabulary (`tokens.txt`), and Silero VAD (`silero_vad.onnx`) once (~200 MB), then transcribes locally on-device.
- **Consent-First Discussion Recording**: Displays a Malayalam + English recording consent prompt before opening a high-visibility red recording beacon (`RecordingBeaconScreen`) with wake lock and Android foreground service support.
- **Audio File Import**: Converts `.mp3`, `.m4a`, `.wav`, `.ogg`, `.aac`, `.opus`, and `.flac` files to 16 kHz mono PCM WAV via FFmpeg before transcription.
- **Resumable Background Processing**: Runs VAD + NeMo CTC inference in a Dart background isolate (`lib/worker.dart`), persisting segment progress in SQLite (`sqflite`) so interrupted sessions can resume from the last processed timestamp.
- **Transcript Viewer**: View transcripts in **Timestamped** or **Continuous** tabs, search segments, copy to clipboard, or export/share as `.txt`.

## Project Structure

```text
lib/
├── main.dart                                # App initialization & DI
├── worker.dart                              # Isolate VAD + IndicConformer CTC worker
├── domain/models/                           # TranscriptSession, TranscriptSegment, ModelAsset
├── data/
│   ├── repositories/                        # TranscriptionRepository
│   └── services/                            # SQLite, Dio downloader, Audio/FFmpeg, Foreground service, WAV parser
└── ui/
    ├── core/                                # Material 3 theme
    └── features/
        ├── home/                            # HomeScreen, HomeViewModel, RecordingBeaconScreen
        └── transcript/                      # TranscriptScreen, TranscriptViewModel
```

## Building Locally

1. Install the [Flutter SDK](https://docs.flutter.dev/get-started/install) and Android SDK (API 24+).
2. Generate the Gradle wrapper once if not present locally:
   ```bash
   flutter create --platforms=android --project-name malayalam_transcriber /tmp/flutter_skel
   # Copy gradlew, gradlew.bat, and gradle/wrapper/gradle-wrapper.jar into android/
   ```
   Or run `gradle wrapper` inside `android/`.
3. Fetch dependencies, analyze, test, and build the APK:
   ```bash
   flutter pub get
   flutter analyze
   flutter test
   flutter build apk --release
   ```

## CI Build

Push to GitHub or trigger the **Build APK** workflow (`Actions` tab) in [`.github/workflows/build.yml`](.github/workflows/build.yml) to build and download `app-release.apk` as a workflow artifact.
