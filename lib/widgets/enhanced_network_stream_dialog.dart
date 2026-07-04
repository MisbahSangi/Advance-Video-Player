import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../providers/player_provider.dart';
import '../providers/playlist_provider.dart';
import '../providers/stream_history_provider.dart';
import '../services/playlist_service.dart';
import '../theme/app_theme.dart';

class EnhancedNetworkStreamDialog extends StatefulWidget {
  const EnhancedNetworkStreamDialog({super.key});

  @override
  State<EnhancedNetworkStreamDialog> createState() =>
      _EnhancedNetworkStreamDialogState();
}

class _EnhancedNetworkStreamDialogState
    extends State<EnhancedNetworkStreamDialog>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final TextEditingController _urlController = TextEditingController();
  final TextEditingController _titleController = TextEditingController();
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _urlController.dispose();
    _titleController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.primaryRed.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(Icons.language,
                size: 24, color: AppColors.primaryRed),
          ),
          const SizedBox(width: 12),
          const Text('Network Stream'),
          const Spacer(),
          IconButton(
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.close, size: 20),
          ),
        ],
      ),
      content: SizedBox(
        width: MediaQuery.of(context).size.width > 540
            ? 500
            : MediaQuery.of(context).size.width - 80,
        height: 400,
        child: Column(
          children: [
            TabBar(
              controller: _tabController,
              tabs: const [
                Tab(text: 'Open URL'),
                Tab(text: 'Recent'),
              ],
            ),
            const SizedBox(height: 16),
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  _buildOpenUrlTab(),
                  _buildRecentTab(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOpenUrlTab() {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _urlController,
            decoration: InputDecoration(
              labelText: 'Stream URL',
              hintText: 'https://example.com/stream. m3u8',
              prefixIcon: const Icon(Icons.link),
              suffixIcon: IconButton(
                icon: const Icon(Icons.paste, size: 20),
                tooltip: 'Paste from clipboard',
                onPressed: () async {
                  final data = await Clipboard.getData(Clipboard.kTextPlain);
                  if (data?.text != null && data!.text!.isNotEmpty) {
                    _urlController.text = data.text!;
                    _urlController.selection = TextSelection.fromPosition(
                      TextPosition(offset: data.text!.length),
                    );
                  }
                },
              ),
              border:
                  OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            ),
            keyboardType: TextInputType.url,
            autofocus: true,
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _titleController,
            decoration: InputDecoration(
              labelText: 'Title (Optional)',
              hintText: 'My Stream',
              prefixIcon: const Icon(Icons.title),
              border:
                  OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
          const SizedBox(height: 24),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.surface(context),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Supported Formats',
                    style: TextStyle(
                        fontSize: 12, color: AppColors.textMutedC(context))),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _buildFormatChip('HLS (.m3u8)'),
                    _buildFormatChip('IPTV (.m3u)'),
                    _buildFormatChip('DASH (.mpd)'),
                    _buildFormatChip('MP4'),
                    _buildFormatChip('MKV'),
                    _buildFormatChip('WebM'),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _isLoading ? null : _playStream,
              icon: _isLoading
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.play_arrow),
              label: Text(_isLoading ? 'Loading...' : 'Play Stream'),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 16),
                backgroundColor: AppColors.primaryRed,
                foregroundColor: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFormatChip(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.primaryRed.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: AppColors.primaryRed.withValues(alpha: 0.3)),
      ),
      child: Text(label,
          style: const TextStyle(fontSize: 11, color: AppColors.primaryRed)),
    );
  }

  Widget _buildRecentTab() {
    final streamHistory = context.watch<StreamHistoryProvider>();
    final historyItems = streamHistory.items;

    if (historyItems.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.history, size: 48, color: AppColors.textMutedC(context)),
            const SizedBox(height: 16),
            const Text('No Recent Streams'),
            const SizedBox(height: 8),
            Text('Streams you open will appear here',
                style: TextStyle(
                    fontSize: 12, color: AppColors.textMutedC(context))),
          ],
        ),
      );
    }

    return ListView.builder(
      itemCount: historyItems.length,
      itemBuilder: (context, index) {
        final item = historyItems[index];
        return ListTile(
          leading: const Icon(Icons.link),
          title: Text(item.title ?? item.url,
              maxLines: 1, overflow: TextOverflow.ellipsis),
          subtitle: Text(item.url,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  fontSize: 11, color: AppColors.textMutedC(context))),
          trailing: IconButton(
            icon: const Icon(Icons.delete_outline, size: 20),
            onPressed: () => streamHistory.removeItem(item.url),
          ),
          onTap: () {
            _urlController.text = item.url;
            _titleController.text = item.title ?? '';
            _tabController.animateTo(0);
          },
        );
      },
    );
  }

  Future<void> _playStream() async {
    final url = _urlController.text.trim();
    if (url.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Please enter a URL'),
            backgroundColor: AppColors.error),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final playlistService = PlaylistService.instance;
      final title = _titleController.text.trim();

      // Read providers before any async gap to satisfy the lint.
      final player = context.read<PlayerProvider>();
      final streamHistory = context.read<StreamHistoryProvider>();
      final navigator = Navigator.of(context);

      // Check if URL looks like an M3U/M3U8/PLS playlist
      bool isPlaylist = playlistService.isPlaylistUrl(url);

      // If it might be an M3U8, download and check if it's multi-entry
      // (vs a single HLS stream manifest)
      if (isPlaylist) {
        final content = await playlistService.fetchUrlContent(url);
        if (content != null && playlistService.isMultiEntryPlaylist(content)) {
          // It's a multi-channel playlist — parse without re-downloading
          await _handlePlaylistContent(url, content);
          return;
        }
        // else: single HLS stream or failed fetch — play directly
      }

      // Direct stream — play normally
      await player.openNetworkStream(url,
          title: title.isNotEmpty ? title : null);

      if (mounted) {
        streamHistory.addItem(url, title: title.isNotEmpty ? title : null);
        navigator.pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Error: $e'), backgroundColor: AppColors.error),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  /// Handle a URL that turned out to be a multi-channel M3U/M3U8 playlist.
  /// Parses the already-downloaded content in an isolate to avoid freezing.
  Future<void> _handlePlaylistContent(String url, String content) async {
    final playlistService = PlaylistService.instance;
    // Parse the already-downloaded content (no re-download, runs in isolate)
    final items = await playlistService.parseContent(content, url);

    if (!mounted) return;

    if (items == null || items.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No channels found in playlist'),
          backgroundColor: AppColors.error,
        ),
      );
      setState(() => _isLoading = false);
      return;
    }

    final playlist = context.read<PlaylistProvider>();
    final player = context.read<PlayerProvider>();

    // Clear existing playlist and bulk-add all channels (single notify + save)
    playlist.clear();
    playlist.addFilesFromServiceItems(items);

    // Save the playlist URL in stream history
    context.read<StreamHistoryProvider>().addItem(
          url,
          title:
              '${items.length} channels — ${_titleController.text.trim().isNotEmpty ? _titleController.text.trim() : 'IPTV Playlist'}',
        );

    // Play the first channel
    if (items.isNotEmpty) {
      playlist.setCurrentIndex(0);
      await player.openFile(items.first.path);
    }

    if (mounted) {
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Loaded ${items.length} channels from playlist'),
          backgroundColor: AppColors.success,
        ),
      );
    }
  }
}
