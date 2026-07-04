import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:crypto/crypto.dart';
import 'dart:convert';

/// Service to generate and cache video thumbnails
class ThumbnailService {
  static ThumbnailService? _instance;
  static ThumbnailService get instance => _instance ??= ThumbnailService._();

  ThumbnailService._();

  String? _cacheDir;
  String? _seekbarCacheDir;
  final Map<String, String> _memoryCache = {};
  final Map<String, String> _seekbarMemoryCache = {};
  String? _ffmpegPath;

  /// Initialize the thumbnail cache directory
  Future<void> initialize() async {
    try {
      final appDir = await getApplicationSupportDirectory();
      _cacheDir = '${appDir.path}${Platform.pathSeparator}thumbnails';
      _seekbarCacheDir =
          '${appDir.path}${Platform.pathSeparator}seekbar_thumbnails';

      final cacheDirectory = Directory(_cacheDir!);
      if (!await cacheDirectory.exists()) {
        await cacheDirectory.create(recursive: true);
      }

      final seekbarDir = Directory(_seekbarCacheDir!);
      if (!await seekbarDir.exists()) {
        await seekbarDir.create(recursive: true);
      }

      // Pre-detect ffmpeg location
      _ffmpegPath = await _findFFmpeg();
    } catch (e) {
      debugPrint('Error initializing thumbnail cache:  $e');
    }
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

  /// Whether FFmpeg is available for thumbnail generation
  bool get isFFmpegAvailable => _ffmpegPath != null;

  /// Generate a unique hash for a video path
  String _generateHash(String videoPath) {
    final bytes = utf8.encode(videoPath);
    final digest = md5.convert(bytes);
    return digest.toString();
  }

  /// Get cached thumbnail path for a video
  String? getCachedThumbnailPath(String videoPath) {
    // Check memory cache first
    if (_memoryCache.containsKey(videoPath)) {
      final cachedPath = _memoryCache[videoPath]!;
      if (File(cachedPath).existsSync()) {
        return cachedPath;
      }
    }

    // Check disk cache
    if (_cacheDir != null) {
      final hash = _generateHash(videoPath);
      final thumbnailPath = '$_cacheDir${Platform.pathSeparator}$hash.jpg';
      if (File(thumbnailPath).existsSync()) {
        _memoryCache[videoPath] = thumbnailPath;
        return thumbnailPath;
      }
    }

    return null;
  }

  /// Generate thumbnail for a video file using FFmpeg (if available)
  /// Returns the path to the generated thumbnail or null if failed
  Future<String?> generateThumbnail(String videoPath,
      {Duration? position}) async {
    if (_cacheDir == null) await initialize();
    if (_cacheDir == null) return null;

    // Check if already cached
    final cached = getCachedThumbnailPath(videoPath);
    if (cached != null) return cached;

    final hash = _generateHash(videoPath);
    final thumbnailPath = '$_cacheDir${Platform.pathSeparator}$hash.jpg';

    try {
      // Try using FFmpeg to generate thumbnail
      final result =
          await _generateWithFFmpeg(videoPath, thumbnailPath, position);
      if (result) {
        _memoryCache[videoPath] = thumbnailPath;
        return thumbnailPath;
      }
    } catch (e) {
      debugPrint('Error generating thumbnail:  $e');
    }

    return null;
  }

  /// Generate thumbnail using FFmpeg command line
  Future<bool> _generateWithFFmpeg(
      String videoPath, String outputPath, Duration? position) async {
    if (_ffmpegPath == null) return false;

    try {
      final seekPosition = position ?? const Duration(seconds: 5);
      final seekString = _formatDuration(seekPosition);

      final result = await Process.run(
        _ffmpegPath!,
        [
          '-ss',
          seekString,
          '-i',
          videoPath,
          '-vframes',
          '1',
          '-q:v',
          '2',
          '-vf',
          'scale=320:-1',
          '-y',
          outputPath,
        ],
        runInShell: Platform.isWindows,
      );

      if (result.exitCode == 0 && File(outputPath).existsSync()) {
        return true;
      }
    } catch (e) {
      debugPrint('FFmpeg error: $e');
    }

    return false;
  }

  /// Generate a seekbar preview thumbnail at a specific position
  /// Uses a smaller resolution for fast rendering
  Future<String?> generateSeekbarThumbnail(
      String videoPath, Duration position) async {
    if (_ffmpegPath == null) return null;
    if (_seekbarCacheDir == null) await initialize();
    if (_seekbarCacheDir == null) return null;

    final hash = _generateHash(videoPath);
    final posKey = '${hash}_${position.inSeconds}';

    // Check memory cache
    if (_seekbarMemoryCache.containsKey(posKey)) {
      final cached = _seekbarMemoryCache[posKey]!;
      if (File(cached).existsSync()) return cached;
    }

    // Check disk cache
    final thumbnailPath =
        '$_seekbarCacheDir${Platform.pathSeparator}$posKey.jpg';
    if (File(thumbnailPath).existsSync()) {
      _seekbarMemoryCache[posKey] = thumbnailPath;
      return thumbnailPath;
    }

    // Generate
    try {
      final seekString = _formatDuration(position);
      final result = await Process.run(
        _ffmpegPath!,
        [
          '-ss',
          seekString,
          '-i',
          videoPath,
          '-vframes',
          '1',
          '-q:v',
          '4',
          '-vf',
          'scale=200:-1',
          '-y',
          thumbnailPath,
        ],
        runInShell: Platform.isWindows,
      );

      if (result.exitCode == 0 && File(thumbnailPath).existsSync()) {
        _seekbarMemoryCache[posKey] = thumbnailPath;
        return thumbnailPath;
      }
    } catch (e) {
      debugPrint('Seekbar thumbnail error: $e');
    }

    return null;
  }

  /// Pre-generate thumbnails at regular intervals for a video
  Future<void> preGenerateSeekbarThumbnails(
      String videoPath, Duration totalDuration) async {
    if (_ffmpegPath == null || totalDuration.inSeconds < 10) return;

    // Generate a thumbnail every 10 seconds
    final interval = (totalDuration.inSeconds / 30).ceil().clamp(5, 60);
    for (int sec = 0; sec < totalDuration.inSeconds; sec += interval) {
      await generateSeekbarThumbnail(videoPath, Duration(seconds: sec));
    }
  }

  String _formatDuration(Duration duration) {
    final hours = duration.inHours.toString().padLeft(2, '0');
    final minutes = duration.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$hours:$minutes:$seconds';
  }

  /// Generate thumbnails for multiple videos in background
  Future<Map<String, String?>> generateThumbnailsBatch(
      List<String> videoPaths) async {
    final results = <String, String?>{};

    for (final path in videoPaths) {
      results[path] = await generateThumbnail(path);
    }

    return results;
  }

  /// Clear thumbnail cache
  Future<void> clearCache() async {
    _memoryCache.clear();

    if (_cacheDir != null) {
      try {
        final cacheDirectory = Directory(_cacheDir!);
        if (await cacheDirectory.exists()) {
          await cacheDirectory.delete(recursive: true);
          await cacheDirectory.create(recursive: true);
        }
      } catch (e) {
        debugPrint('Error clearing thumbnail cache: $e');
      }
    }
  }

  /// Get cache size in bytes
  Future<int> getCacheSize() async {
    if (_cacheDir == null) return 0;

    try {
      final cacheDirectory = Directory(_cacheDir!);
      if (!await cacheDirectory.exists()) return 0;

      int totalSize = 0;
      await for (final entity in cacheDirectory.list(recursive: true)) {
        if (entity is File) {
          totalSize += await entity.length();
        }
      }
      return totalSize;
    } catch (e) {
      return 0;
    }
  }
}
