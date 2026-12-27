import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../view_models/transcript_view_model.dart';

/// Displays a session's transcript in timestamped and continuous views with
/// search, copy, and file export/share actions.
class TranscriptScreen extends StatefulWidget {
  const TranscriptScreen({super.key, required this.viewModel});

  final TranscriptViewModel viewModel;

  @override
  State<TranscriptScreen> createState() => _TranscriptScreenState();
}

class _TranscriptScreenState extends State<TranscriptScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final TextEditingController _searchController = TextEditingController();
  bool _searching = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    widget.viewModel.load();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _copyTranscript() async {
    final text = _tabController.index == 0
        ? widget.viewModel.timestampedText
        : widget.viewModel.continuousText;
    if (text.isEmpty) return;

    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Transcript copied to clipboard')),
    );
  }

  Future<void> _shareTranscript() async {
    final text = widget.viewModel.timestampedText;
    if (text.isEmpty) return;

    final box = context.findRenderObject() as RenderBox?;
    final origin = box != null ? (box.localToGlobal(Offset.zero) & box.size) : null;
    final file = await widget.viewModel.exportTimestampedFile();
    await Share.shareXFiles(
      [XFile(file.path)],
      subject: widget.viewModel.session.title,
      sharePositionOrigin: origin,
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.viewModel,
      builder: (context, _) {
        final vm = widget.viewModel;
        final hasContent = vm.filteredSegments.isNotEmpty;
        return Scaffold(
          appBar: AppBar(
            title: _searching
                ? TextField(
                    controller: _searchController,
                    autofocus: true,
                    decoration: const InputDecoration(
                      hintText: 'Search transcript…',
                      border: InputBorder.none,
                    ),
                    onChanged: vm.setSearchQuery,
                  )
                : Text(
                    vm.session.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
            actions: [
              IconButton(
                tooltip: _searching ? 'Close search' : 'Search',
                icon: Icon(_searching ? Icons.close : Icons.search),
                onPressed: () {
                  setState(() {
                    _searching = !_searching;
                    if (!_searching) {
                      _searchController.clear();
                      vm.setSearchQuery('');
                    }
                  });
                },
              ),
              IconButton(
                tooltip: 'Copy',
                icon: const Icon(Icons.copy),
                onPressed: hasContent ? _copyTranscript : null,
              ),
              IconButton(
                tooltip: 'Share',
                icon: const Icon(Icons.share),
                onPressed: hasContent ? _shareTranscript : null,
              ),
            ],
            bottom: TabBar(
              controller: _tabController,
              tabs: const [
                Tab(text: 'Timestamped'),
                Tab(text: 'Continuous'),
              ],
            ),
          ),
          body: vm.isLoading
              ? const Center(child: CircularProgressIndicator())
              : !hasContent
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          vm.searchQuery.isNotEmpty
                              ? 'No matching transcript segments found.'
                              : 'No speech segments transcribed for this session yet.',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    )
                  : TabBarView(
                      controller: _tabController,
                      children: [
                        for (final content in [
                          vm.timestampedText,
                          vm.continuousText,
                        ])
                          SingleChildScrollView(
                            padding: const EdgeInsets.all(16),
                            child: SelectableText(
                              content,
                              style: Theme.of(context)
                                  .textTheme
                                  .bodyLarge
                                  ?.copyWith(height: 1.5),
                            ),
                          ),
                      ],
                    ),
        );
      },
    );
  }
}
