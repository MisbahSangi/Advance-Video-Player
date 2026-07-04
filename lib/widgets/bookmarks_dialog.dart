import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/bookmark_provider.dart';
import '../providers/player_provider.dart';
import '../theme/app_theme.dart';

class BookmarksDialog extends StatefulWidget {
  const BookmarksDialog({super.key});

  @override
  State<BookmarksDialog> createState() => _BookmarksDialogState();
}

class _BookmarksDialogState extends State<BookmarksDialog> {
  final TextEditingController _labelController = TextEditingController();

  @override
  void dispose() {
    _labelController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final player = context.watch<PlayerProvider>();
    final bookmarkProvider = context.watch<BookmarkProvider>();
    final currentUri = player.currentMediaUri;
    final currentBookmarks = currentUri != null
        ? bookmarkProvider.bookmarksFor(currentUri)
        : <Bookmark>[];
    final allBookmarks = bookmarkProvider.bookmarks;

    return AlertDialog(
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.primaryRed.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(Icons.bookmark,
                size: 24, color: AppColors.primaryRed),
          ),
          const SizedBox(width: 12),
          const Text('Bookmarks'),
          const Spacer(),
          if (currentUri != null)
            IconButton(
              onPressed: () => _addBookmark(context, player),
              icon: const Icon(Icons.add, size: 22),
              tooltip: 'Add Bookmark',
            ),
        ],
      ),
      content: SizedBox(
        width: MediaQuery.of(context).size.width > 520
            ? 480
            : MediaQuery.of(context).size.width - 80,
        height: 400,
        child: DefaultTabController(
          length: 2,
          child: Column(
            children: [
              const TabBar(
                tabs: [
                  Tab(text: 'Current Media'),
                  Tab(text: 'All Bookmarks'),
                ],
              ),
              const SizedBox(height: 12),
              Expanded(
                child: TabBarView(
                  children: [
                    _buildCurrentMediaBookmarks(currentBookmarks, player),
                    _buildAllBookmarks(allBookmarks, player, bookmarkProvider),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        if (currentBookmarks.isNotEmpty)
          TextButton(
            onPressed: () {
              if (currentUri != null) {
                bookmarkProvider.clearBookmarksFor(currentUri);
              }
            },
            child: const Text('Clear Current',
                style: TextStyle(color: AppColors.error)),
          ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
      ],
    );
  }

  Widget _buildCurrentMediaBookmarks(
      List<Bookmark> bookmarks, PlayerProvider player) {
    if (player.currentMediaUri == null) {
      return _buildEmptyState(
          'No media loaded', 'Open a file to add bookmarks');
    }
    if (bookmarks.isEmpty) {
      return _buildEmptyState(
          'No Bookmarks', 'Tap + to bookmark current position');
    }
    return ListView.builder(
      itemCount: bookmarks.length,
      itemBuilder: (context, index) {
        final bookmark = bookmarks[index];
        return _buildBookmarkTile(bookmark, player, showMedia: false);
      },
    );
  }

  Widget _buildAllBookmarks(List<Bookmark> bookmarks, PlayerProvider player,
      BookmarkProvider provider) {
    if (bookmarks.isEmpty) {
      return _buildEmptyState(
          'No Bookmarks', 'Your bookmarks will appear here');
    }
    final grouped = <String, List<Bookmark>>{};
    for (final b in bookmarks) {
      grouped.putIfAbsent(b.mediaUri, () => []).add(b);
    }
    return ListView(
      children: grouped.entries.map((entry) {
        final mediaName = entry.value.first.mediaName;
        return ExpansionTile(
          leading: const Icon(Icons.movie_outlined, size: 20),
          title: Text(mediaName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style:
                  const TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
          subtitle: Text('${entry.value.length} bookmark(s)',
              style: TextStyle(
                  fontSize: 11, color: AppColors.textMutedC(context))),
          children: entry.value
              .map((b) => _buildBookmarkTile(b, player, showMedia: false))
              .toList(),
        );
      }).toList(),
    );
  }

  Widget _buildBookmarkTile(Bookmark bookmark, PlayerProvider player,
      {bool showMedia = true}) {
    return ListTile(
      leading: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: AppColors.primaryRed.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Text(
          bookmark.formattedPosition,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            fontFamily: 'monospace',
            color: AppColors.primaryRed,
          ),
        ),
      ),
      title: Text(bookmark.label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 13)),
      subtitle: showMedia
          ? Text(bookmark.mediaName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style:
                  TextStyle(fontSize: 11, color: AppColors.textMutedC(context)))
          : null,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            icon: const Icon(Icons.edit, size: 18),
            tooltip: 'Rename',
            onPressed: () => _renameBookmark(context, bookmark),
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline, size: 18),
            tooltip: 'Delete',
            onPressed: () =>
                context.read<BookmarkProvider>().removeBookmark(bookmark),
          ),
        ],
      ),
      onTap: () {
        if (player.currentMediaUri == bookmark.mediaUri) {
          player.seekTo(bookmark.position);
        } else {
          player.openFile(bookmark.mediaUri);
          Future.delayed(const Duration(milliseconds: 500), () {
            player.seekTo(bookmark.position);
          });
        }
        Navigator.pop(context);
      },
    );
  }

  Widget _buildEmptyState(String title, String subtitle) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.bookmark_border,
              size: 48, color: AppColors.textMutedC(context)),
          const SizedBox(height: 16),
          Text(title,
              style:
                  const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          Text(subtitle,
              style: TextStyle(
                  fontSize: 12, color: AppColors.textMutedC(context))),
        ],
      ),
    );
  }

  void _addBookmark(BuildContext context, PlayerProvider player) {
    _labelController.clear();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add Bookmark'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Position: ${_formatDuration(player.position)}',
                style:
                    const TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
            const SizedBox(height: 16),
            TextField(
              controller: _labelController,
              decoration: InputDecoration(
                labelText: 'Label (optional)',
                hintText: 'e.g. "Best scene"',
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
              ),
              autofocus: true,
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () {
              context.read<BookmarkProvider>().addBookmark(
                    mediaUri: player.currentMediaUri!,
                    mediaName: player.currentMediaName ?? 'Unknown',
                    position: player.position,
                    label: _labelController.text.trim().isNotEmpty
                        ? _labelController.text.trim()
                        : null,
                  );
              Navigator.pop(ctx);
            },
            style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryRed,
                foregroundColor: Colors.white),
            child: const Text('Add'),
          ),
        ],
      ),
    );
  }

  void _renameBookmark(BuildContext context, Bookmark bookmark) {
    _labelController.text = bookmark.label;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Rename Bookmark'),
        content: TextField(
          controller: _labelController,
          decoration: InputDecoration(
            labelText: 'New label',
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
          ),
          autofocus: true,
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () {
              if (_labelController.text.trim().isNotEmpty) {
                context
                    .read<BookmarkProvider>()
                    .renameBookmark(bookmark, _labelController.text.trim());
              }
              Navigator.pop(ctx);
            },
            style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryRed,
                foregroundColor: Colors.white),
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  String _formatDuration(Duration duration) {
    final hours = duration.inHours;
    final minutes = duration.inMinutes.remainder(60);
    final seconds = duration.inSeconds.remainder(60);
    if (hours > 0) {
      return '${hours.toString().padLeft(2, '0')}:${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
    }
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }
}
