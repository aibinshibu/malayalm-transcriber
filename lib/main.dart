import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

import 'data/repositories/transcription_repository.dart';
import 'data/services/audio_service.dart';
import 'data/services/database_service.dart';
import 'data/services/foreground_task_service.dart';
import 'data/services/model_download_service.dart';
import 'ui/core/theme.dart';
import 'ui/features/home/view_models/home_view_model.dart';
import 'ui/features/home/views/home_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final rootDir = (await getApplicationDocumentsDirectory()).path;
  final databaseService = await DatabaseService.open(rootDir);
  final foregroundTaskService = ForegroundTaskService()..initialize();

  final repository = TranscriptionRepository(
    rootDir: rootDir,
    databaseService: databaseService,
    modelDownloadService: ModelDownloadService(),
    audioService: AudioService(),
    foregroundTaskService: foregroundTaskService,
  );

  final homeViewModel = HomeViewModel(repository: repository);

  runApp(
    MalayalamTranscriberApp(
      homeViewModel: homeViewModel,
      repository: repository,
    ),
  );
}

class MalayalamTranscriberApp extends StatelessWidget {
  const MalayalamTranscriberApp({
    super.key,
    required this.homeViewModel,
    required this.repository,
  });

  final HomeViewModel homeViewModel;
  final TranscriptionRepository repository;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Malayalam Transcriber',
      theme: buildAppTheme(),
      home: HomeScreen(
        viewModel: homeViewModel,
        repository: repository,
      ),
    );
  }
}
