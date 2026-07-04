import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/player_provider.dart';
import '../services/video_clip_service.dart';
import '../theme/app_theme.dart';

class VideoClipDialog extends StatefulWidget {
  const VideoClipDialog({super.key});

  @override
  State<VideoClipDialog> createState() => _VideoClipDialogState();
}

class _VideoClipDialogState extends State<VideoClipDialog> {
  late Duration _startTime;
  late Duration _endTime;
  String _format = 'mp4';
  String _quality = 'fast';
  bool _isExporting = false;
  double _progress = 0.0;
  ClipExportResult? _result;
  bool _serviceInitialized = false;

  final _formats = ['mp4', 'mkv', 'webm'];
  final _qualityOptions = {
    'fast': 'Fast (Copy — no re-encoding)',
    'good': 'Good (Medium quality)',
    'best': 'Best (High quality)',
  };

  @override
  void initState() {
    super.initState();
    final player = context.read<PlayerProvider>();

    // Auto-fill from A-B loop if set, otherwise use current position
    if (player.hasFullLoop) {
      _startTime = player.loopA!;
      _endTime = player.loopB!;
    } else if (player.hasLoopA) {
      _startTime = player.loopA!;
      _endTime = player.duration;
    } else {
      _startTime = player.position;
      _endTime = player.duration;
    }

    _initService();
  }

  Future<void> _initService() async {
    await VideoClipService.instance.initialize();
    if (mounted) {
      setState(() => _serviceInitialized = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final player = context.watch<PlayerProvider>();
    final clipDuration = _endTime - _startTime;

    return AlertDialog(
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.primaryRed.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(Icons.content_cut,
                size: 24, color: AppColors.primaryRed),
          ),
          const SizedBox(width: 12),
          const Text('Export Clip'),
        ],
      ),
      content: SizedBox(
        width: MediaQuery.of(context).size.width > 520
            ? 480
            : MediaQuery.of(context).size.width - 80,
        height: _result != null ? 280 : (_isExporting ? 120 : 440),
        child: _result != null
            ? _buildResult()
            : _isExporting
                ? _buildExportProgress()
                : _buildSettings(player, clipDuration),
      ),
      actions: [
        if (_isExporting)
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
        if (!_isExporting && _result == null) ...[
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
          ElevatedButton.icon(
            onPressed: (!_serviceInitialized ||
                    !VideoClipService.instance.isAvailable ||
                    player.currentMediaUri == null ||
                    _endTime <= _startTime)
                ? null
                : () => _export(player),
            icon: const Icon(Icons.movie_creation, size: 18),
            label: const Text('Export'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryRed,
              foregroundColor: Colors.white,
            ),
          ),
        ],
        if (_result != null) ...[
          if (_result!.success)
            TextButton.icon(
              onPressed: _openOutputFolder,
              icon: const Icon(Icons.folder_open, size: 18),
              label: const Text('Open Folder'),
            ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryRed,
              foregroundColor: Colors.white,
            ),
            child: const Text('Done'),
          ),
        ],
      ],
    );
  }

  Widget _buildSettings(PlayerProvider player, Duration clipDuration) {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // FFmpeg availability check
          if (_serviceInitialized && !VideoClipService.instance.isAvailable)
            Container(
              padding: const EdgeInsets.all(12),
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: AppColors.error.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
                border:
                    Border.all(color: AppColors.error.withValues(alpha: 0.3)),
              ),
              child: const Row(
                children: [
                  Icon(Icons.error_outline, color: AppColors.error, size: 18),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'FFmpeg is required for clip export. Install it and add to PATH.',
                      style: TextStyle(fontSize: 12, color: AppColors.error),
                    ),
                  ),
                ],
              ),
            ),

          // Current video
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.surface(context),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                Icon(Icons.movie,
                    size: 18, color: AppColors.textMutedC(context)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    player.currentMediaName ?? 'No media loaded',
                    style: TextStyle(
                      fontSize: 13,
                      color: AppColors.textPrimaryC(context),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Time range
          Text(
            'Time Range',
            style: TextStyle(
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimaryC(context),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                  child: _buildTimeInput('Start', _startTime, (d) {
                setState(() => _startTime = d);
              })),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Icon(Icons.arrow_forward,
                    color: AppColors.textMutedC(context), size: 20),
              ),
              Expanded(
                  child: _buildTimeInput('End', _endTime, (d) {
                setState(() => _endTime = d);
              })),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              TextButton.icon(
                onPressed: () => setState(() => _startTime = player.position),
                icon: const Icon(Icons.my_location, size: 14),
                label: const Text('Current pos → Start',
                    style: TextStyle(fontSize: 11)),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ),
              const SizedBox(width: 8),
              TextButton.icon(
                onPressed: () => setState(() => _endTime = player.position),
                icon: const Icon(Icons.my_location, size: 14),
                label: const Text('Current pos → End',
                    style: TextStyle(fontSize: 11)),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Output format
          Text(
            'Output Format',
            style: TextStyle(
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimaryC(context),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: _formats.map((fmt) {
              final isSelected = _format == fmt;
              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: ChoiceChip(
                    label: Text(fmt.toUpperCase()),
                    selected: isSelected,
                    selectedColor: AppColors.primaryRed.withValues(alpha: 0.2),
                    checkmarkColor: AppColors.primaryRed,
                    onSelected: (_) => setState(() => _format = fmt),
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 16),

          // Quality
          Text(
            'Quality',
            style: TextStyle(
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimaryC(context),
            ),
          ),
          const SizedBox(height: 8),
          RadioGroup<String>(
            groupValue: _quality,
            onChanged: (v) {
              if (v != null) setState(() => _quality = v);
            },
            child: Column(
              children: _qualityOptions.entries.map((entry) {
                return RadioListTile<String>(
                  value: entry.key,
                  title:
                      Text(entry.value, style: const TextStyle(fontSize: 13)),
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  activeColor: AppColors.primaryRed,
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 12),

          // Summary
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.surface(context),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Column(
              children: [
                _buildSummaryRow(
                    'Duration:', _formatDurationHMS(clipDuration), Icons.timer),
                const SizedBox(height: 6),
                _buildSummaryRow(
                  'Est. Size:',
                  VideoClipService.estimateFileSize(
                    clipDuration: clipDuration,
                    quality: _quality,
                    originalBitrate: player.videoBitrate,
                  ),
                  Icons.storage,
                ),
                const SizedBox(height: 6),
                _buildSummaryRow(
                    'Format:', _format.toUpperCase(), Icons.video_file),
              ],
            ),
          ),

          if (_endTime <= _startTime)
            Container(
              padding: const EdgeInsets.only(top: 8),
              child: const Row(
                children: [
                  Icon(Icons.error_outline, color: AppColors.error, size: 16),
                  SizedBox(width: 6),
                  Text(
                    'End time must be after start time.',
                    style: TextStyle(fontSize: 12, color: AppColors.error),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildTimeInput(
      String label, Duration value, ValueChanged<Duration> onChanged) {
    return InkWell(
      onTap: () => _showTimePickerDialog(label, value, onChanged),
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.surface(context),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: AppColors.textMutedC(context).withValues(alpha: 0.3),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                color: AppColors.textMutedC(context),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              _formatDurationHMS(value),
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimaryC(context),
                fontFamily: 'monospace',
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showTimePickerDialog(
      String label, Duration current, ValueChanged<Duration> onChanged) async {
    final controller = TextEditingController(
      text: _formatDurationHMS(current),
    );

    final result = await showDialog<Duration>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Set $label Time'),
        content: TextField(
          controller: controller,
          decoration: InputDecoration(
            hintText: 'HH:MM:SS',
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
          keyboardType: TextInputType.datetime,
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () {
              final d = _parseDuration(controller.text);
              if (d != null) {
                Navigator.pop(ctx, d);
              }
            },
            child: const Text('Set'),
          ),
        ],
      ),
    );

    if (result != null) {
      onChanged(result);
    }
    controller.dispose();
  }

  Widget _buildExportProgress() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          'Exporting clip...',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimaryC(context),
          ),
        ),
        const SizedBox(height: 16),
        LinearProgressIndicator(
          value: _progress > 0 ? _progress : null,
          backgroundColor: AppColors.surface(context),
          color: AppColors.primaryRed,
          minHeight: 6,
          borderRadius: BorderRadius.circular(3),
        ),
        const SizedBox(height: 8),
        if (_progress > 0)
          Text(
            '${(_progress * 100).toStringAsFixed(1)}%',
            style: TextStyle(
              fontSize: 13,
              color: AppColors.textSecondaryC(context),
            ),
          ),
      ],
    );
  }

  Widget _buildResult() {
    final result = _result!;

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(
          result.success ? Icons.check_circle : Icons.error,
          size: 64,
          color: result.success ? AppColors.success : AppColors.error,
        ),
        const SizedBox(height: 16),
        Text(
          result.success ? 'Export Complete!' : 'Export Failed',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: AppColors.textPrimaryC(context),
          ),
        ),
        const SizedBox(height: 8),
        if (result.success) ...[
          Text(
            result.fileSizeFormatted,
            style: TextStyle(
              fontSize: 14,
              color: AppColors.textSecondaryC(context),
            ),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.surface(context),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              result.outputPath ?? '',
              style: TextStyle(
                fontSize: 11,
                color: AppColors.textMutedC(context),
                fontFamily: 'monospace',
              ),
              textAlign: TextAlign.center,
            ),
          ),
        ],
        if (!result.success)
          Text(
            result.error ?? 'Unknown error',
            style: const TextStyle(fontSize: 13, color: AppColors.error),
            textAlign: TextAlign.center,
          ),
      ],
    );
  }

  Widget _buildSummaryRow(String label, String value, IconData icon) {
    return Row(
      children: [
        Icon(icon, size: 16, color: AppColors.textMutedC(context)),
        const SizedBox(width: 8),
        Text(label,
            style: TextStyle(
                fontSize: 13, color: AppColors.textSecondaryC(context))),
        const Spacer(),
        Text(value,
            style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimaryC(context))),
      ],
    );
  }

  Future<void> _export(PlayerProvider player) async {
    if (player.currentMediaUri == null) return;

    setState(() {
      _isExporting = true;
      _progress = 0.0;
    });

    final outputDir = await VideoClipService.instance.getOutputDir();
    final mediaName =
        (player.currentMediaName ?? 'clip').replaceAll(RegExp(r'\.[^.]+$'), '');
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final outputPath = '$outputDir/${mediaName}_clip_$timestamp.$_format';

    final result = await VideoClipService.instance.exportClip(
      inputPath: player.currentMediaUri!,
      start: _startTime,
      end: _endTime,
      outputPath: outputPath,
      quality: _quality,
      onProgress: (p) {
        if (mounted) setState(() => _progress = p);
      },
    );

    if (mounted) {
      setState(() {
        _isExporting = false;
        _result = result;
      });
    }
  }

  Future<void> _openOutputFolder() async {
    if (_result?.outputPath != null) {
      try {
        final dir = File(_result!.outputPath!).parent.path;
        await Process.run('explorer.exe', [dir]);
      } catch (e) {
        debugPrint('Error opening folder: $e');
      }
    }
  }

  String _formatDurationHMS(Duration d) {
    final hours = d.inHours.toString().padLeft(2, '0');
    final minutes = (d.inMinutes % 60).toString().padLeft(2, '0');
    final seconds = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$hours:$minutes:$seconds';
  }

  Duration? _parseDuration(String input) {
    try {
      final parts = input.split(':');
      if (parts.length == 3) {
        final h = int.parse(parts[0]);
        final m = int.parse(parts[1]);
        final s = int.parse(parts[2].split('.')[0]);
        return Duration(hours: h, minutes: m, seconds: s);
      } else if (parts.length == 2) {
        final m = int.parse(parts[0]);
        final s = int.parse(parts[1].split('.')[0]);
        return Duration(minutes: m, seconds: s);
      }
    } catch (_) {}
    return null;
  }
}
