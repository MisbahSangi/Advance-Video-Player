import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/player_provider.dart';
import '../theme/app_theme.dart';

class BurstScreenshotDialog extends StatefulWidget {
  const BurstScreenshotDialog({super.key});

  @override
  State<BurstScreenshotDialog> createState() => _BurstScreenshotDialogState();
}

class _BurstScreenshotDialogState extends State<BurstScreenshotDialog> {
  int _count = 10;
  int _intervalSeconds = 10;
  List<String> _screenshots = [];
  bool _isGenerating = false;
  int _progress = 0;
  String? _screenshotsDir;

  final List<int> _countOptions = [5, 10, 20, 30];
  final List<int> _intervalOptions = [5, 10, 30, 60];

  @override
  Widget build(BuildContext context) {
    final player = context.watch<PlayerProvider>();
    final duration = player.duration;
    final estimatedTime =
        (_count * (_intervalSeconds > 0 ? 1 : 0.5)).toDouble();

    return AlertDialog(
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.primaryRed.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(Icons.burst_mode,
                size: 24, color: AppColors.primaryRed),
          ),
          const SizedBox(width: 12),
          const Text('Burst Screenshots'),
        ],
      ),
      content: SizedBox(
        width: MediaQuery.of(context).size.width > 560
            ? 520
            : MediaQuery.of(context).size.width - 80,
        height: 480,
        child: _isGenerating
            ? _buildProgress()
            : _buildSettings(duration, estimatedTime),
      ),
      actions: [
        if (_isGenerating)
          TextButton(
            onPressed: () {
              context.read<PlayerProvider>().cancelBurstScreenshots();
              setState(() => _isGenerating = false);
            },
            child: const Text('Cancel'),
          ),
        if (!_isGenerating && _screenshots.isNotEmpty)
          TextButton.icon(
            onPressed: _openFolder,
            icon: const Icon(Icons.folder_open, size: 18),
            label: const Text('Open Folder'),
          ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(_screenshots.isNotEmpty ? 'Done' : 'Close'),
        ),
        if (!_isGenerating && _screenshots.isEmpty)
          ElevatedButton.icon(
            onPressed: duration.inSeconds < 5 ? null : () => _generate(),
            icon: const Icon(Icons.camera_alt, size: 18),
            label: const Text('Generate'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryRed,
              foregroundColor: Colors.white,
            ),
          ),
      ],
    );
  }

  Widget _buildSettings(Duration duration, double estimatedTime) {
    // Calculate how many screenshots can actually be taken
    final maxPossible = duration.inSeconds > 0
        ? ((duration.inSeconds - 2) / _intervalSeconds).floor()
        : 0;
    final actualCount = _count.clamp(1, maxPossible > 0 ? maxPossible : 1);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Info banner
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.info.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: AppColors.info.withValues(alpha: 0.2)),
          ),
          child: Row(
            children: [
              const Icon(Icons.info_outline, color: AppColors.info, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Captures screenshots at regular intervals. Video will pause during capture.',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondaryC(context),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),

        // Number of screenshots
        Text(
          'Number of Screenshots',
          style: TextStyle(
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimaryC(context),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: _countOptions.map((count) {
            final isSelected = _count == count;
            return Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: ChoiceChip(
                  label: Text('$count'),
                  selected: isSelected,
                  selectedColor: AppColors.primaryRed.withValues(alpha: 0.2),
                  checkmarkColor: AppColors.primaryRed,
                  onSelected: (_) => setState(() => _count = count),
                ),
              ),
            );
          }).toList(),
        ),

        const SizedBox(height: 20),

        // Interval
        Text(
          'Interval (seconds)',
          style: TextStyle(
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimaryC(context),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: _intervalOptions.map((interval) {
            final isSelected = _intervalSeconds == interval;
            return Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: ChoiceChip(
                  label: Text('${interval}s'),
                  selected: isSelected,
                  selectedColor: AppColors.primaryRed.withValues(alpha: 0.2),
                  checkmarkColor: AppColors.primaryRed,
                  onSelected: (_) =>
                      setState(() => _intervalSeconds = interval),
                ),
              ),
            );
          }).toList(),
        ),

        const SizedBox(height: 24),
        const Divider(),
        const SizedBox(height: 12),

        // Summary
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.surface(context),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Column(
            children: [
              _buildSummaryRow(
                'Screenshots:',
                '$actualCount',
                Icons.camera_alt,
              ),
              const SizedBox(height: 8),
              _buildSummaryRow(
                'Interval:',
                '$_intervalSeconds seconds',
                Icons.timer,
              ),
              const SizedBox(height: 8),
              _buildSummaryRow(
                'Total Span:',
                _formatDuration(
                    Duration(seconds: actualCount * _intervalSeconds)),
                Icons.schedule,
              ),
              const SizedBox(height: 8),
              _buildSummaryRow(
                'Est. Time:',
                '~${(actualCount * 0.6).ceil()} seconds',
                Icons.hourglass_bottom,
              ),
              if (duration.inSeconds > 0) ...[
                const SizedBox(height: 8),
                _buildSummaryRow(
                  'Video Length:',
                  _formatDuration(duration),
                  Icons.movie,
                ),
              ],
            ],
          ),
        ),

        if (duration.inSeconds < 5) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.warning.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Row(
              children: [
                Icon(Icons.warning_amber, color: AppColors.warning, size: 16),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'No video loaded or video is too short for burst screenshots.',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.warning,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildSummaryRow(String label, String value, IconData icon) {
    return Row(
      children: [
        Icon(icon, size: 16, color: AppColors.textMutedC(context)),
        const SizedBox(width: 8),
        Text(
          label,
          style: TextStyle(
            fontSize: 13,
            color: AppColors.textSecondaryC(context),
          ),
        ),
        const Spacer(),
        Text(
          value,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimaryC(context),
          ),
        ),
      ],
    );
  }

  Widget _buildProgress() {
    return Column(
      children: [
        const SizedBox(height: 20),

        // Progress indicator
        SizedBox(
          width: 80,
          height: 80,
          child: Stack(
            alignment: Alignment.center,
            children: [
              CircularProgressIndicator(
                value: _count > 0 ? _progress / _count : null,
                strokeWidth: 6,
                backgroundColor: AppColors.surface(context),
                valueColor: const AlwaysStoppedAnimation(AppColors.primaryRed),
              ),
              Text(
                '$_progress/$_count',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimaryC(context),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Text(
          'Capturing screenshots...',
          style: TextStyle(
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimaryC(context),
          ),
        ),
        Text(
          'Do not switch media during capture',
          style: TextStyle(
            fontSize: 12,
            color: AppColors.textMutedC(context),
          ),
        ),

        const SizedBox(height: 24),
        const Divider(),
        const SizedBox(height: 8),

        // Thumbnail preview grid
        Expanded(
          child: _screenshots.isEmpty
              ? Center(
                  child: Text(
                    'Screenshots will appear here...',
                    style: TextStyle(
                      color: AppColors.textMutedC(context),
                      fontSize: 13,
                    ),
                  ),
                )
              : GridView.builder(
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 4,
                    childAspectRatio: 16 / 9,
                    crossAxisSpacing: 6,
                    mainAxisSpacing: 6,
                  ),
                  itemCount: _screenshots.length,
                  itemBuilder: (context, index) =>
                      _buildThumbnail(_screenshots[index]),
                ),
        ),
      ],
    );
  }

  Widget _buildThumbnail(String path) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: Image.file(
        File(path),
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => Container(
          color: AppColors.surface(context),
          child: Icon(
            Icons.broken_image,
            color: AppColors.textMutedC(context),
            size: 20,
          ),
        ),
      ),
    );
  }

  Future<void> _generate() async {
    setState(() {
      _isGenerating = true;
      _progress = 0;
      _screenshots = [];
    });

    final player = context.read<PlayerProvider>();

    final paths = await player.takeBurstScreenshots(
      count: _count,
      interval: Duration(seconds: _intervalSeconds),
    );

    if (mounted) {
      setState(() {
        _screenshots = paths;
        _progress = paths.length;
        _isGenerating = false;
        if (paths.isNotEmpty) {
          // Extract directory from first path
          _screenshotsDir = File(paths.first).parent.path;
        }
      });

      if (paths.isNotEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${paths.length} screenshots captured!'),
            backgroundColor: AppColors.success,
          ),
        );
      }
    }
  }

  Future<void> _openFolder() async {
    if (_screenshotsDir != null) {
      try {
        // Open the screenshots directory in file explorer
        await Process.run('explorer.exe', [_screenshotsDir!]);
      } catch (e) {
        debugPrint('Error opening folder: $e');
      }
    }
  }

  String _formatDuration(Duration d) {
    final hours = d.inHours;
    final minutes = d.inMinutes.remainder(60);
    final seconds = d.inSeconds.remainder(60);
    if (hours > 0) return '${hours}h ${minutes}m ${seconds}s';
    if (minutes > 0) return '${minutes}m ${seconds}s';
    return '${seconds}s';
  }
}
