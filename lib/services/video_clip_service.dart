import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// Service to export video clips using FFmpeg
class VideoClipService {
  static VideoClipService? _instance;
  static VideoClipService get instance => _instance ??= VideoClipService._();

  VideoClipService._();

  String? _ffmpegPath;
  bool _initialized = false;

  /// Initialize — find FFmpeg
  Future<void> initialize() async {
    if (_initialized) return;
    _ffmpegPath = await _findFFmpeg();
    _initialized = true;
  }

  /// Find ffmpeg executable path
  Future<String?> _findFFmpeg() async {
    final ffmpegPaths = Platform.isWindows
        ? ['ffmpeg.exe', 'C:\\ffmpeg\\bin\\ffmpeg.exe', 'ffmpeg']
        : ['ffmpeg', '/usr/bin/ffmpeg', '/usr/local/bin/ffmpeg'];

    for (final path in ffmpegPaths) {
      try {
        final result = await Process.run(path, ['-version'],
            runInShell: Platform.isWindows);
        if (result.exitCode == 0) return path;
      } catch (_) {
        continue;
      }
    }
    return null;
  }

  /// Whether FFmpeg is available
  bool get isAvailable => _ffmpegPath != null;

  /// Get the default output directory
  Future<String> getOutputDir() async {
    final appDir = await getApplicationDocumentsDirectory();
    final dir = Directory('${appDir.path}/video_clips');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir.path;
  }

  /// Export a video clip
  ///
  /// [inputPath] — source video file
  /// [start] — start time
  /// [end] — end time
  /// [outputPath] — where to save the clip
  /// [quality] — 'fast' (copy), 'good' (medium re-encode), 'best' (high re-encode)
  /// [onProgress] — progress callback (0.0 - 1.0), approximate
  Future<ClipExportResult> exportClip({
    required String inputPath,
    required Duration start,
    required Duration end,
    required String outputPath,
    String quality = 'fast',
    void Function(double progress)? onProgress,
  }) async {
    if (_ffmpegPath == null) {
      return ClipExportResult(
        success: false,
        error: 'FFmpeg not found. Please install FFmpeg.',
      );
    }

    if (end <= start) {
      return ClipExportResult(
        success: false,
        error: 'End time must be after start time.',
      );
    }

    try {
      final startStr = _formatDuration(start);
      final durationMs = end.inMilliseconds - start.inMilliseconds;
      final durationStr = _formatDuration(Duration(milliseconds: durationMs));

      final args = <String>[
        '-y', // Overwrite
        '-ss', startStr, // Seek to start
        '-i', inputPath, // Input
        '-t', durationStr, // Duration
      ];

      // Quality-specific encoding args
      switch (quality) {
        case 'fast':
          // Stream copy — no re-encoding, fastest
          args.addAll(['-c', 'copy']);
          break;
        case 'good':
          // Medium quality re-encode
          args.addAll([
            '-c:v',
            'libx264',
            '-preset',
            'medium',
            '-crf',
            '23',
            '-c:a',
            'aac',
            '-b:a',
            '192k',
          ]);
          break;
        case 'best':
          // High quality re-encode
          args.addAll([
            '-c:v',
            'libx264',
            '-preset',
            'slow',
            '-crf',
            '18',
            '-c:a',
            'aac',
            '-b:a',
            '320k',
          ]);
          break;
      }

      // Add progress output
      args.addAll([
        '-progress',
        'pipe:1',
        '-nostats',
        outputPath,
      ]);

      debugPrint('FFmpeg command: $_ffmpegPath ${args.join(' ')}');

      final process = await Process.start(
        _ffmpegPath!,
        args,
        runInShell: Platform.isWindows,
      );

      // Parse progress from stdout
      final totalDurationMs = durationMs.toDouble();
      process.stdout.transform(const SystemEncoding().decoder).listen((data) {
        // FFmpeg progress output contains "out_time_us=<microseconds>"
        final match = RegExp(r'out_time_us=(\d+)').firstMatch(data);
        if (match != null && onProgress != null) {
          final us = int.tryParse(match.group(1)!) ?? 0;
          final progressMs = us / 1000.0;
          final fraction = (progressMs / totalDurationMs).clamp(0.0, 1.0);
          onProgress(fraction);
        }
      });

      // Collect stderr for error reporting
      final stderrBuffer = StringBuffer();
      process.stderr.transform(const SystemEncoding().decoder).listen((data) {
        stderrBuffer.write(data);
      });

      final exitCode = await process.exitCode;

      if (exitCode == 0) {
        final file = File(outputPath);
        final fileSize = await file.length();
        return ClipExportResult(
          success: true,
          outputPath: outputPath,
          fileSize: fileSize,
        );
      } else {
        final errorMsg = stderrBuffer.toString();
        debugPrint('FFmpeg error: $errorMsg');
        return ClipExportResult(
          success: false,
          error: 'Export failed (exit code $exitCode)',
        );
      }
    } catch (e) {
      debugPrint('Export error: $e');
      return ClipExportResult(
        success: false,
        error: 'Export error: $e',
      );
    }
  }

  /// Format a Duration as HH:MM:SS.mmm for FFmpeg
  String _formatDuration(Duration d) {
    final hours = d.inHours.toString().padLeft(2, '0');
    final minutes = (d.inMinutes % 60).toString().padLeft(2, '0');
    final seconds = (d.inSeconds % 60).toString().padLeft(2, '0');
    final millis = (d.inMilliseconds % 1000).toString().padLeft(3, '0');
    return '$hours:$minutes:$seconds.$millis';
  }

  /// Estimate output file size based on duration and quality
  static String estimateFileSize({
    required Duration clipDuration,
    required String quality,
    int? originalBitrate,
  }) {
    // Rough estimates in bits per second
    double bps;
    switch (quality) {
      case 'fast':
        bps = (originalBitrate ?? 8000000).toDouble(); // Use original bitrate
        break;
      case 'good':
        bps = 4000000; // ~4 Mbps
        break;
      case 'best':
        bps = 10000000; // ~10 Mbps
        break;
      default:
        bps = 5000000;
    }

    final bytes = (bps / 8) * clipDuration.inSeconds;
    return _formatFileSize(bytes.toInt());
  }

  static String _formatFileSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }
}

/// Result of a clip export operation
class ClipExportResult {
  final bool success;
  final String? outputPath;
  final String? error;
  final int? fileSize;

  ClipExportResult({
    required this.success,
    this.outputPath,
    this.error,
    this.fileSize,
  });

  String get fileSizeFormatted {
    if (fileSize == null) return 'Unknown';
    return VideoClipService._formatFileSize(fileSize!);
  }
}
