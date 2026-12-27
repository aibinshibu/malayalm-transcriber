import 'package:flutter/material.dart';

import '../../../../domain/models/transcript_session.dart';

/// Full-screen high-visibility recording indicator shown while capturing audio.
class RecordingBeaconScreen extends StatelessWidget {
  const RecordingBeaconScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: Colors.red.shade900,
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.mic,
                    size: 56,
                    color: Colors.white,
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    '● RECORDING',
                    style: TextStyle(
                      fontSize: 34,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.5,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 12),
                  StreamBuilder<int>(
                    stream: Stream.periodic(
                      const Duration(seconds: 1),
                      (tick) => tick + 1,
                    ),
                    builder: (_, snapshot) => Text(
                      formatClock(snapshot.data ?? 0),
                      style: const TextStyle(
                        fontSize: 30,
                        fontFeatures: [FontFeature.tabularFigures()],
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(height: 40),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: Colors.red.shade900,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 14,
                      ),
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.stop),
                    label: const Text('Stop & Transcribe'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
