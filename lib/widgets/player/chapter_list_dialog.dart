import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/player_provider.dart';
import '../../theme/app_theme.dart';

class ChapterListDialog extends StatelessWidget {
  const ChapterListDialog({super.key});

  @override
  Widget build(BuildContext context) {
    final player = context.watch<PlayerProvider>();
    final chapters = player.chapters;
    final currentChapter = player.currentChapter;

    return AlertDialog(
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.primaryRed.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(Icons.list_alt,
                size: 24, color: AppColors.primaryRed),
          ),
          const SizedBox(width: 12),
          const Text('Chapters'),
          const Spacer(),
          if (chapters.isNotEmpty)
            Text(
              '${chapters.length} chapters',
              style: TextStyle(
                fontSize: 12,
                color: AppColors.textMutedC(context),
                fontWeight: FontWeight.normal,
              ),
            ),
        ],
      ),
      content: SizedBox(
        width: MediaQuery.of(context).size.width > 490
            ? 450
            : MediaQuery.of(context).size.width - 80,
        height: 400,
        child: chapters.isEmpty
            ? Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.list_alt,
                        size: 48, color: AppColors.textMutedC(context)),
                    const SizedBox(height: 12),
                    Text(
                      'No chapters found',
                      style: TextStyle(
                        color: AppColors.textMutedC(context),
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'This media does not contain chapter information',
                      style: TextStyle(
                        color: AppColors.textMutedC(context),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              )
            : Column(
                children: [
                  // Navigation buttons
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed:
                              currentChapter != null && currentChapter.index > 0
                                  ? () => player.previousChapter()
                                  : null,
                          icon: const Icon(Icons.skip_previous, size: 18),
                          label: const Text('Previous'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.primaryRed,
                            side: BorderSide(
                              color:
                                  AppColors.primaryRed.withValues(alpha: 0.5),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: currentChapter != null &&
                                  currentChapter.index < chapters.length - 1
                              ? () => player.nextChapter()
                              : null,
                          icon: const Icon(Icons.skip_next, size: 18),
                          label: const Text('Next'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.primaryRed,
                            side: BorderSide(
                              color:
                                  AppColors.primaryRed.withValues(alpha: 0.5),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Chapter list
                  Expanded(
                    child: ListView.builder(
                      itemCount: chapters.length,
                      itemBuilder: (context, index) {
                        final chapter = chapters[index];
                        final isCurrent =
                            currentChapter?.index == chapter.index;

                        return Card(
                          margin: const EdgeInsets.only(bottom: 4),
                          color: isCurrent
                              ? AppColors.primaryRed.withValues(alpha: 0.1)
                              : AppColors.surface(context),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                            side: isCurrent
                                ? const BorderSide(
                                    color: AppColors.primaryRed, width: 1)
                                : BorderSide.none,
                          ),
                          child: ListTile(
                            dense: true,
                            leading: Container(
                              width: 32,
                              height: 32,
                              decoration: BoxDecoration(
                                color: isCurrent
                                    ? AppColors.primaryRed
                                    : AppColors.surface(context),
                                borderRadius: BorderRadius.circular(6),
                                border: isCurrent
                                    ? null
                                    : Border.all(
                                        color: AppColors.textMutedC(context)
                                            .withValues(alpha: 0.3),
                                      ),
                              ),
                              child: Center(
                                child: isCurrent
                                    ? const Icon(Icons.play_arrow,
                                        size: 16, color: Colors.white)
                                    : Text(
                                        '${chapter.index + 1}',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color:
                                              AppColors.textSecondaryC(context),
                                        ),
                                      ),
                              ),
                            ),
                            title: Text(
                              chapter.title,
                              style: TextStyle(
                                fontWeight: isCurrent
                                    ? FontWeight.w600
                                    : FontWeight.normal,
                                color: isCurrent ? AppColors.primaryRed : null,
                                fontSize: 13,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                            subtitle: Row(
                              children: [
                                Text(
                                  chapter.formattedStart,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontFamily: 'monospace',
                                    color: isCurrent
                                        ? AppColors.primaryRed
                                            .withValues(alpha: 0.7)
                                        : AppColors.textMutedC(context),
                                  ),
                                ),
                                if (chapter.chapterDuration != null) ...[
                                  Text(
                                    '  •  ',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: AppColors.textMutedC(context),
                                    ),
                                  ),
                                  Text(
                                    _formatDuration(chapter.chapterDuration!),
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: AppColors.textMutedC(context),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            trailing: isCurrent
                                ? const Icon(Icons.graphic_eq,
                                    size: 18, color: AppColors.primaryRed)
                                : null,
                            onTap: () {
                              player.seekToChapter(chapter.index);
                            },
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
      ],
    );
  }

  String _formatDuration(Duration d) {
    final hours = d.inHours;
    final minutes = d.inMinutes.remainder(60);
    final seconds = d.inSeconds.remainder(60);

    if (hours > 0) {
      return '${hours}h ${minutes}m';
    }
    if (minutes > 0) {
      return '${minutes}m ${seconds}s';
    }
    return '${seconds}s';
  }
}
