import 'package:flutter/material.dart';

import '../../../../data/repositories/transcription_repository.dart';
import '../../../../domain/models/transcript_session.dart';
import '../../transcript/view_models/transcript_view_model.dart';
import '../../transcript/views/transcript_screen.dart';
import '../view_models/home_view_model.dart';
import 'recording_beacon_screen.dart';

enum _SessionMenuAction { rename, delete }

/// Main application screen for downloading models, recording/importing audio,
/// and browsing transcription sessions.
class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.viewModel,
    required this.repository,
  });

  final HomeViewModel viewModel;
  final TranscriptionRepository repository;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String? _lastShownError;

  @override
  void initState() {
    super.initState();
    widget.viewModel.addListener(_handleViewModelUpdate);
    widget.viewModel.refresh();
  }

  @override
  void dispose() {
    widget.viewModel.removeListener(_handleViewModelUpdate);
    super.dispose();
  }

  void _handleViewModelUpdate() {
    final err = widget.viewModel.errorMessage;
    if (err != null && err != _lastShownError && mounted) {
      _lastShownError = err;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(err)),
      );
      widget.viewModel.clearError();
    } else if (err == null) {
      _lastShownError = null;
    }
  }

  Future<void> _confirmAndRecord() async {
    var agreed = false;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: const Text(
            'ഈ ചർച്ച റെക്കോർഡ് ചെയ്യുന്നുണ്ട്. എല്ലാവരുടെയും സമ്മതത്തോടെ തുടങ്ങാം.',
          ),
          content: CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: agreed,
            onChanged: (value) => setDialogState(() => agreed = value ?? false),
            title: const Text(
              'Everyone present can see this phone and agrees to be recorded.',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: agreed
                  ? () => Navigator.of(dialogContext).pop(true)
                  : null,
              child: const Text('Start'),
            ),
          ],
        ),
      ),
    );

    if (confirmed != true || !mounted) return;

    await widget.viewModel.recordDiscussion(() async {
      if (!mounted) return;
      await Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => const RecordingBeaconScreen(),
        ),
      );
    });
  }

  Future<void> _renameSession(TranscriptSession session) async {
    final controller = TextEditingController(text: session.title);
    final updatedTitle = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Rename session'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Title',
            border: OutlineInputBorder(),
          ),
          onSubmitted: (value) => Navigator.of(dialogContext).pop(value),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(controller.text),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();

    if (updatedTitle != null && updatedTitle.trim().isNotEmpty) {
      await widget.viewModel.renameSession(session.id, updatedTitle);
    }
  }

  Future<void> _deleteSession(TranscriptSession session) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete session?'),
        content: Text(
          'Delete "${session.title}" and its saved audio and transcript?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await widget.viewModel.deleteSession(session);
    }
  }

  void _openTranscript(TranscriptSession session) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => TranscriptScreen(
          viewModel: TranscriptViewModel(
            session: session,
            repository: widget.repository,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.viewModel,
      builder: (context, _) {
        final vm = widget.viewModel;
        return Scaffold(
          appBar: AppBar(
            title: const Text('Malayalam Transcriber'),
          ),
          body: Column(
            children: [
              if (vm.isBusy) ...[
                LinearProgressIndicator(value: vm.busyProgress),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          vm.busyMessage ?? '',
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              Padding(
                padding: const EdgeInsets.all(12),
                child: vm.modelsReady
                    ? Wrap(
                        spacing: 12,
                        runSpacing: 8,
                        children: [
                          FilledButton.icon(
                            onPressed: vm.isBusy ? null : _confirmAndRecord,
                            icon: const Icon(Icons.mic),
                            label: const Text('Record Discussion'),
                          ),
                          OutlinedButton.icon(
                            onPressed: vm.isBusy ? null : vm.importAudio,
                            icon: const Icon(Icons.upload_file),
                            label: const Text('Import Audio'),
                          ),
                        ],
                      )
                    : Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Offline Speech Model Required',
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              const SizedBox(height: 6),
                              const Text(
                                'Download the Malayalam IndicConformer model and Silero VAD (~200 MB) to transcribe audio completely offline.',
                              ),
                              const SizedBox(height: 12),
                              FilledButton.icon(
                                onPressed: vm.isBusy ? null : vm.downloadModels,
                                icon: const Icon(Icons.download),
                                label: const Text(
                                  'Download Malayalam model (~200 MB)',
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
              ),
              Expanded(
                child: vm.sessions.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            vm.modelsReady
                                ? 'No sessions yet. Tap "Record Discussion" or "Import Audio" to begin.'
                                : 'Download the speech model above to start transcribing.',
                            textAlign: TextAlign.center,
                            style: Theme.of(context)
                                .textTheme
                                .bodyLarge
                                ?.copyWith(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurfaceVariant,
                                ),
                          ),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
                        itemCount: vm.sessions.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (context, index) {
                          final session = vm.sessions[index];
                          final progress = session.progress;
                          return Card(
                            child: ListTile(
                              title: Text(
                                session.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              subtitle: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const SizedBox(height: 4),
                                  Text(
                                    '${session.status} · ${formatClock(session.totalSeconds)}',
                                  ),
                                  if (!session.isCompleted &&
                                      progress != null) ...[
                                    const SizedBox(height: 6),
                                    LinearProgressIndicator(value: progress),
                                  ],
                                ],
                              ),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (!session.isCompleted)
                                    IconButton(
                                      tooltip: 'Resume transcription',
                                      icon: const Icon(Icons.play_arrow),
                                      onPressed: vm.isBusy || !vm.modelsReady
                                          ? null
                                          : () =>
                                              vm.transcribeSession(session.id),
                                    ),
                                  PopupMenuButton<_SessionMenuAction>(
                                    enabled: !vm.isBusy,
                                    onSelected: (action) {
                                      switch (action) {
                                        case _SessionMenuAction.rename:
                                          _renameSession(session);
                                        case _SessionMenuAction.delete:
                                          _deleteSession(session);
                                      }
                                    },
                                    itemBuilder: (_) => const [
                                      PopupMenuItem(
                                        value: _SessionMenuAction.rename,
                                        child: Text('Rename'),
                                      ),
                                      PopupMenuItem(
                                        value: _SessionMenuAction.delete,
                                        child: Text('Delete'),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                              onTap: () => _openTranscript(session),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }
}
