import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/history_provider.dart';
import '../providers/player_provider.dart';
import '../theme/app_theme.dart';
import 'common/video_thumbnail.dart';

class ContinueWatchingDialog extends StatefulWidget {
  const ContinueWatchingDialog({super.key});

  @override
  State<ContinueWatchingDialog> createState() => _ContinueWatchingDialogState();
}

class _ContinueWatchingDialogState extends State<ContinueWatchingDialog>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final history = context.watch<HistoryProvider>();
    final player = context.read<PlayerProvider>();

    return AlertDialog(
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.primaryRed.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(Icons.history,
                size: 24, color: AppColors.primaryRed),
          ),
          const SizedBox(width: 12),
          const Text('Watch History'),
          const Spacer(),
          if (history.items.isNotEmpty)
            Text(
              '${history.items.length} video${history.items.length != 1 ? 's' : ''}',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.normal,
                color: AppColors.textMutedC(context),
              ),
            ),
        ],
      ),
      content: SizedBox(
        width: MediaQuery.of(context).size.width > 600
            ? 560
            : MediaQuery.of(context).size.width - 80,
        height: 480,
        child: Column(
          children: [
            // Statistics Summary Bar
            _buildStatsSummary(history),
            const SizedBox(height: 12),

            // Tab Bar
            TabBar(
              controller: _tabController,
              tabs: const [
                Tab(text: 'Recent'),
                Tab(text: 'Most Played'),
                Tab(text: 'Stats'),
              ],
              indicatorSize: TabBarIndicatorSize.tab,
              labelStyle:
                  const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),

            // Tab Views
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  // Recent tab
                  history.items.isEmpty
                      ? _buildEmptyState()
                      : _buildHistoryList(context, history, player),
                  // Most Played tab
                  history.mostPlayedItems.isEmpty
                      ? _buildEmptyState(message: 'No play data yet')
                      : _buildMostPlayedList(context, history, player),
                  // Stats tab
                  _buildStatsTab(history),
                ],
              ),
            ),
          ],
        ),
      ),
      actions: [
        if (history.items.isNotEmpty)
          TextButton.icon(
            onPressed: () => _showClearHistoryDialog(context, history),
            icon: const Icon(Icons.delete_outline, size: 18),
            label: const Text('Clear All'),
            style: TextButton.styleFrom(
                foregroundColor: AppColors.textMutedC(context)),
          ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
      ],
    );
  }

  Widget _buildStatsSummary(HistoryProvider history) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface(context),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _buildStatItem(
            Icons.timer_outlined,
            history.totalWatchTimeFormatted,
            'Watch Time',
          ),
          Container(
            width: 1,
            height: 30,
            color: AppColors.textMutedC(context).withValues(alpha: 0.2),
          ),
          _buildStatItem(
            Icons.play_circle_outline,
            history.totalPlayCount.toString(),
            'Total Plays',
          ),
          Container(
            width: 1,
            height: 30,
            color: AppColors.textMutedC(context).withValues(alpha: 0.2),
          ),
          _buildStatItem(
            Icons.video_library_outlined,
            history.uniqueVideosWatched.toString(),
            'Videos',
          ),
          Container(
            width: 1,
            height: 30,
            color: AppColors.textMutedC(context).withValues(alpha: 0.2),
          ),
          _buildStatItem(
            Icons.today_outlined,
            history.watchedToday.length.toString(),
            'Today',
          ),
        ],
      ),
    );
  }

  Widget _buildStatItem(IconData icon, String value, String label) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 18, color: AppColors.primaryRed),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: AppColors.textPrimaryC(context),
          ),
        ),
        Text(
          label,
          style: TextStyle(
            fontSize: 10,
            color: AppColors.textMutedC(context),
          ),
        ),
      ],
    );
  }

  Widget _buildMostPlayedList(
      BuildContext context, HistoryProvider history, PlayerProvider player) {
    final items = history.mostPlayedItems;
    return ListView.builder(
      itemCount: items.length,
      itemBuilder: (context, index) {
        final item = items[index];
        final playCount = history.getPlayCount(item.path);
        return _MostPlayedListItem(
          item: item,
          playCount: playCount,
          rank: index + 1,
          onPlay: () {
            Navigator.pop(context);
            player.openFile(item.path);
            if (item.position != null && item.position!.inSeconds > 0) {
              Future.delayed(const Duration(milliseconds: 500), () {
                player.seekTo(item.position!);
              });
            }
          },
        );
      },
    );
  }

  Widget _buildStatsTab(HistoryProvider history) {
    return SingleChildScrollView(
      child: Column(
        children: [
          const SizedBox(height: 8),
          _buildDetailedStatRow(
            Icons.timer,
            'Total Watch Time',
            history.totalWatchTimeFormatted,
          ),
          _buildDetailedStatRow(
            Icons.play_arrow,
            'Total Play Sessions',
            history.totalPlayCount.toString(),
          ),
          _buildDetailedStatRow(
            Icons.video_library,
            'Unique Videos Watched',
            history.uniqueVideosWatched.toString(),
          ),
          _buildDetailedStatRow(
            Icons.calendar_today,
            'Watched Today',
            '${history.watchedToday.length} videos',
          ),
          _buildDetailedStatRow(
            Icons.date_range,
            'Watched This Week',
            '${history.recentlyWatched.length} videos',
          ),
          const SizedBox(height: 16),
          const Divider(),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              'Top 5 Most Played',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: AppColors.textMutedC(context),
              ),
            ),
          ),
          const SizedBox(height: 8),
          ...history.mostPlayedEntries.take(5).map((entry) {
            final item =
                history.items.where((i) => i.path == entry.key).firstOrNull;
            final name =
                item?.name ?? entry.key.split('/').last.split('\\').last;
            return _buildDetailedStatRow(
              Icons.music_video,
              name,
              '${entry.value} plays',
              maxWidth: true,
            );
          }),
          const SizedBox(height: 16),
          TextButton.icon(
            onPressed: () => _showResetStatsDialog(history),
            icon: const Icon(Icons.restart_alt, size: 16),
            label: const Text('Reset Statistics'),
            style: TextButton.styleFrom(
                foregroundColor: AppColors.textMutedC(context)),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailedStatRow(
    IconData icon,
    String label,
    String value, {
    bool maxWidth = false,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Icon(icon,
              size: 18, color: AppColors.primaryRed.withValues(alpha: 0.7)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                  fontSize: 13, color: AppColors.textSecondaryC(context)),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimaryC(context),
            ),
          ),
        ],
      ),
    );
  }

  void _showResetStatsDialog(HistoryProvider history) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reset Statistics?'),
        content: const Text(
          'This will reset all playback statistics (watch time, play counts). Your watch history will not be affected.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () {
              history.resetStats();
              Navigator.pop(ctx);
            },
            child: const Text('Reset'),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState({String? message}) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppColors.primaryRed.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.history,
              size: 48,
              color: AppColors.primaryRed.withValues(alpha: 0.5),
            ),
          ),
          const SizedBox(height: 24),
          Text(
            message ?? 'No Watch History',
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Videos you watch will appear here',
            style: TextStyle(
              fontSize: 13,
              color: AppColors.textMutedC(context),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHistoryList(
    BuildContext context,
    HistoryProvider history,
    PlayerProvider player,
  ) {
    return ListView.builder(
      itemCount: history.items.length,
      itemBuilder: (context, index) {
        final item = history.items[index];
        return _HistoryListItem(
          item: item,
          onPlay: () {
            Navigator.pop(context);
            player.openFile(item.path);
            // Seek to saved position
            if (item.position != null && item.position!.inSeconds > 0) {
              Future.delayed(const Duration(milliseconds: 500), () {
                player.seekTo(item.position!);
              });
            }
          },
          onRemove: () => history.removeItem(item.path),
        );
      },
    );
  }

  void _showClearHistoryDialog(BuildContext context, HistoryProvider history) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Clear Watch History? '),
        content: const Text(
          'This will remove all videos from your watch history.  This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () {
              history.clearAll();
              Navigator.pop(ctx);
            },
            child: const Text('Clear All'),
          ),
        ],
      ),
    );
  }
}

class _HistoryListItem extends StatefulWidget {
  final dynamic item;
  final VoidCallback onPlay;
  final VoidCallback onRemove;

  const _HistoryListItem({
    required this.item,
    required this.onPlay,
    required this.onRemove,
  });

  @override
  State<_HistoryListItem> createState() => _HistoryListItemState();
}

class _HistoryListItemState extends State<_HistoryListItem> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final progress = _calculateProgress(item);
    final progressPercent = (progress * 100).toInt();

    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        margin: const EdgeInsets.only(bottom: 8),
        decoration: BoxDecoration(
          color:
              _isHovered ? AppColors.surface(context) : AppColors.card(context),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: _isHovered
                ? AppColors.primaryRed.withValues(alpha: 0.3)
                : Colors.transparent,
          ),
        ),
        child: InkWell(
          onTap: widget.onPlay,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                // Thumbnail
                VideoThumbnail(
                  videoPath: item.path,
                  width: 120,
                  height: 68,
                  seekPosition: item.position,
                  progress: progress,
                  showPlayIcon: _isHovered,
                  borderRadius: BorderRadius.circular(8),
                ),

                const SizedBox(width: 16),

                // Info
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Title
                      Text(
                        item.name ?? 'Unknown',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),

                      const SizedBox(height: 6),

                      // Progress info
                      Row(
                        children: [
                          // Progress percentage
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color:
                                  AppColors.primaryRed.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              '$progressPercent% watched',
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppColors.primaryRed,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),

                          const SizedBox(width: 8),

                          // Time info
                          Text(
                            '${_formatDuration(item.position ?? Duration.zero)} / ${_formatDuration(item.duration ?? Duration.zero)}',
                            style: TextStyle(
                              fontSize: 11,
                              color: AppColors.textMutedC(context),
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 6),

                      // Last watched
                      if (item.lastWatched != null)
                        Text(
                          'Last watched ${_formatTimeAgo(item.lastWatched!)}',
                          style: TextStyle(
                            fontSize: 11,
                            color: AppColors.textMutedC(context),
                          ),
                        ),
                    ],
                  ),
                ),

                // Actions
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Play button
                    _buildActionButton(
                      icon: Icons.play_arrow_rounded,
                      color: AppColors.primaryRed,
                      onTap: widget.onPlay,
                      tooltip: 'Resume',
                    ),

                    const SizedBox(height: 4),

                    // Remove button (visible on hover)
                    AnimatedOpacity(
                      opacity: _isHovered ? 1.0 : 0.0,
                      duration: const Duration(milliseconds: 150),
                      child: _buildActionButton(
                        icon: Icons.close,
                        color: AppColors.textMutedC(context),
                        onTap: widget.onRemove,
                        tooltip: 'Remove',
                        size: 32,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildActionButton({
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
    required String tooltip,
    double size = 40,
  }) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(size / 2),
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.15),
            shape: BoxShape.circle,
          ),
          child: Icon(
            icon,
            color: color,
            size: size * 0.5,
          ),
        ),
      ),
    );
  }

  double _calculateProgress(dynamic item) {
    if (item.position == null || item.duration == null) return 0.0;
    if (item.duration!.inMilliseconds == 0) return 0.0;
    return item.position!.inMilliseconds / item.duration!.inMilliseconds;
  }

  String _formatDuration(Duration duration) {
    final hours = duration.inHours;
    final minutes = duration.inMinutes.remainder(60);
    final seconds = duration.inSeconds.remainder(60);

    if (hours > 0) {
      return '$hours:${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
    }
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  String _formatTimeAgo(DateTime dateTime) {
    final now = DateTime.now();
    final difference = now.difference(dateTime);

    if (difference.inDays > 30) {
      final months = (difference.inDays / 30).floor();
      return '$months month${months != 1 ? 's' : ''} ago';
    } else if (difference.inDays > 0) {
      return '${difference.inDays} day${difference.inDays != 1 ? 's' : ''} ago';
    } else if (difference.inHours > 0) {
      return '${difference.inHours} hour${difference.inHours != 1 ? 's' : ''} ago';
    } else if (difference.inMinutes > 0) {
      return '${difference.inMinutes} minute${difference.inMinutes != 1 ? 's' : ''} ago';
    } else {
      return 'Just now';
    }
  }
}

class _MostPlayedListItem extends StatefulWidget {
  final dynamic item;
  final int playCount;
  final int rank;
  final VoidCallback onPlay;

  const _MostPlayedListItem({
    required this.item,
    required this.playCount,
    required this.rank,
    required this.onPlay,
  });

  @override
  State<_MostPlayedListItem> createState() => _MostPlayedListItemState();
}

class _MostPlayedListItemState extends State<_MostPlayedListItem> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final item = widget.item;

    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        margin: const EdgeInsets.only(bottom: 8),
        decoration: BoxDecoration(
          color:
              _isHovered ? AppColors.surface(context) : AppColors.card(context),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: _isHovered
                ? AppColors.primaryRed.withValues(alpha: 0.3)
                : Colors.transparent,
          ),
        ),
        child: InkWell(
          onTap: widget.onPlay,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                // Rank badge
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: widget.rank <= 3
                        ? AppColors.primaryRed.withValues(alpha: 0.2)
                        : AppColors.surface(context),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Center(
                    child: Text(
                      '#${widget.rank}',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: widget.rank <= 3
                            ? AppColors.primaryRed
                            : AppColors.textMutedC(context),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),

                // Info
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.name ?? 'Unknown',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${widget.playCount} play${widget.playCount != 1 ? 's' : ''}',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.textMutedC(context),
                        ),
                      ),
                    ],
                  ),
                ),

                // Play button
                if (_isHovered)
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: AppColors.primaryRed.withValues(alpha: 0.15),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.play_arrow_rounded,
                      color: AppColors.primaryRed,
                      size: 20,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
