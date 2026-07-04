import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:file_picker/file_picker.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;

/// Item for playlist import/export operations
class PlaylistServiceItem {
  final String path;
  final String name;
  final Duration? duration;
  final String? logoUrl;
  final String? groupTitle;
  final bool isLive;
  final Map<String, String> attributes;

  PlaylistServiceItem({
    required this.path,
    required this.name,
    this.duration,
    this.logoUrl,
    this.groupTitle,
    this.isLive = false,
    this.attributes = const {},
  });

  bool get isNetworkStream =>
      path.startsWith('http://') ||
      path.startsWith('https://') ||
      path.startsWith('rtsp://') ||
      path.startsWith('rtmp://');
}

class PlaylistService {
  static final PlaylistService instance = PlaylistService._();
  PlaylistService._();

  /// Export playlist to M3U file
  Future<String?> exportToM3U({
    required List<PlaylistServiceItem> items,
    String? suggestedName,
  }) async {
    try {
      final result = await FilePicker.platform.saveFile(
        dialogTitle: 'Export Playlist',
        fileName: suggestedName ?? 'playlist.m3u',
        type: FileType.custom,
        allowedExtensions: ['m3u'],
      );

      if (result == null) return null;

      final buffer = StringBuffer();
      buffer.writeln('#EXTM3U');
      buffer.writeln('# Exported from Advanced Video Player');
      buffer.writeln();

      for (final item in items) {
        final duration = item.duration?.inSeconds ?? -1;

        // Build EXTINF line with attributes
        final extinf = StringBuffer('#EXTINF:$duration');

        if (item.logoUrl != null && item.logoUrl!.isNotEmpty) {
          extinf.write(' tvg-logo="${item.logoUrl}"');
        }
        if (item.groupTitle != null && item.groupTitle!.isNotEmpty) {
          extinf.write(' group-title="${item.groupTitle}"');
        }

        extinf.write(',${item.name}');

        buffer.writeln(extinf.toString());
        buffer.writeln(item.path);
        buffer.writeln();
      }

      final file = File(result);
      await file.writeAsString(buffer.toString());

      debugPrint('Playlist exported to: $result');
      return result;
    } catch (e) {
      debugPrint('Error exporting playlist: $e');
      return null;
    }
  }

  /// Import playlist from M3U/M3U8/PLS file
  Future<List<PlaylistServiceItem>?> importPlaylist() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        dialogTitle: 'Import Playlist',
        type: FileType.custom,
        allowedExtensions: ['m3u', 'm3u8', 'pls'],
      );

      if (result == null || result.files.isEmpty) return null;

      final filePath = result.files.first.path;
      if (filePath == null) return null;

      final file = File(filePath);
      if (!await file.exists()) return null;

      final content = await file.readAsString();
      final baseDir = p.dirname(filePath);
      final extension = p.extension(filePath).toLowerCase();

      if (extension == '.pls') {
        return _parsePLS(content, baseDir);
      } else {
        return _parseM3U(content, baseDir);
      }
    } catch (e) {
      debugPrint('Error importing playlist: $e');
      return null;
    }
  }

  /// Check if a URL points to an M3U/M3U8/PLS playlist
  bool isPlaylistUrl(String url) {
    final lower = url.toLowerCase().split('?').first;
    return lower.endsWith('.m3u') ||
        lower.endsWith('.m3u8') ||
        lower.endsWith('.pls');
  }

  /// Import playlist from a remote URL
  /// Downloads the content, parses it, and returns the list of items
  Future<List<PlaylistServiceItem>?> importFromUrl(String url) async {
    try {
      debugPrint('Downloading playlist from URL: $url');

      final response = await http.get(
        Uri.parse(url),
        headers: {
          'User-Agent': 'AdvancedVideoPlayer/2.0',
          'Accept': '*/*',
        },
      ).timeout(const Duration(seconds: 30));

      if (response.statusCode != 200) {
        debugPrint('Failed to download playlist: HTTP ${response.statusCode}');
        return null;
      }

      final content = response.body;
      return parseContent(content, url);
    } catch (e) {
      debugPrint('Error importing playlist from URL: $e');
      return null;
    }
  }

  /// Parse already-downloaded content (avoids re-downloading)
  Future<List<PlaylistServiceItem>?> parseContent(
      String content, String url) async {
    if (content.trim().isEmpty) {
      debugPrint('Playlist content is empty');
      return null;
    }

    final lower = url.toLowerCase().split('?').first;
    final baseUrl = _getBaseUrl(url);

    if (lower.endsWith('.pls')) {
      return _parsePLS(content, baseUrl);
    } else {
      // Run heavy M3U parsing off the main thread
      return compute(_parseM3UInIsolate, _M3UParseRequest(content, baseUrl));
    }
  }

  /// Detect if content looks like a multi-entry M3U playlist
  /// (vs a single HLS .m3u8 manifest which should be played directly)
  /// Scans only the first portion of the content to avoid blocking on huge files.
  bool isMultiEntryPlaylist(String content) {
    int extinfoCount = 0;
    bool hasHlsTags = false;

    // Only scan up to the first 500 lines — enough to determine type
    int lineStart = 0;
    int linesChecked = 0;
    const maxLines = 500;

    while (lineStart < content.length && linesChecked < maxLines) {
      int lineEnd = content.indexOf('\n', lineStart);
      if (lineEnd == -1) lineEnd = content.length;

      // Trim whitespace without allocating a full substring list
      int start = lineStart;
      int end = lineEnd;
      while (start < end && content.codeUnitAt(start) <= 32) {
        start++;
      }
      while (end > start && content.codeUnitAt(end - 1) <= 32) {
        end--;
      }

      if (start < end) {
        final line = content.substring(start, end);
        if (line.startsWith('#EXTINF:')) {
          extinfoCount++;
          if (extinfoCount > 1 && !hasHlsTags) return true; // early exit
        } else if (line.startsWith('#EXT-X-STREAM-INF') ||
            line.startsWith('#EXT-X-TARGETDURATION') ||
            line.startsWith('#EXT-X-MEDIA-SEQUENCE') ||
            line.startsWith('#EXT-X-VERSION')) {
          hasHlsTags = true;
        }
      }

      lineStart = lineEnd + 1;
      linesChecked++;
    }

    // If it has HLS-specific tags, it's a single stream manifest, not a playlist
    if (hasHlsTags) return false;

    // Multiple EXTINF entries = multi-channel playlist
    return extinfoCount > 1;
  }

  /// Download content from a URL to check if it's a playlist
  Future<String?> fetchUrlContent(String url) async {
    try {
      final response = await http.get(
        Uri.parse(url),
        headers: {
          'User-Agent': 'AdvancedVideoPlayer/2.0',
          'Accept': '*/*',
        },
      ).timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) return response.body;
    } catch (e) {
      debugPrint('Error fetching URL content: $e');
    }
    return null;
  }

  /// Get base URL for resolving relative paths in remote playlists
  String _getBaseUrl(String url) {
    final lastSlash = url.lastIndexOf('/');
    if (lastSlash > 8) {
      return url.substring(0, lastSlash);
    }
    return url;
  }

  List<PlaylistServiceItem> _parseM3U(String content, String baseDir) {
    final items = <PlaylistServiceItem>[];
    final lines = content.split('\n').map((l) => l.trim()).toList();

    String? pendingName;
    Duration? pendingDuration;
    String? pendingLogo;
    String? pendingGroup;
    Map<String, String> pendingAttributes = {};
    bool isLive = false;

    for (int i = 0; i < lines.length; i++) {
      final line = lines[i];

      if (line.isEmpty) continue;
      if (line.startsWith('#EXTM3U')) continue;

      if (line.startsWith('#EXTINF:')) {
        // Parse EXTINF line with all attributes
        final parsed = _parseExtInf(line);
        pendingName = parsed['name'];
        pendingLogo = parsed['tvg-logo'];
        pendingGroup = parsed['group-title'];
        pendingAttributes = parsed;

        // Parse duration
        final durationStr = parsed['duration'];
        if (durationStr != null) {
          final duration = int.tryParse(durationStr);
          if (duration != null && duration > 0) {
            pendingDuration = Duration(seconds: duration);
            isLive = false;
          } else {
            pendingDuration = null;
            isLive = true; // -1 duration means live stream
          }
        }
      } else if (!line.startsWith('#')) {
        // This is a URL or file path
        String filePath = line;

        // Handle relative paths for local files
        if (!_isUrl(filePath) && !p.isAbsolute(filePath)) {
          filePath = p.normalize(p.join(baseDir, filePath));
        }

        // For URLs, always add; for local files, check existence
        if (_isUrl(filePath) || File(filePath).existsSync()) {
          items.add(PlaylistServiceItem(
            path: filePath,
            name: pendingName ?? _extractNameFromPath(filePath),
            duration: pendingDuration,
            logoUrl: pendingLogo,
            groupTitle: pendingGroup,
            isLive: isLive,
            attributes: Map.from(pendingAttributes),
          ));
        }

        // Reset pending values
        pendingName = null;
        pendingDuration = null;
        pendingLogo = null;
        pendingGroup = null;
        pendingAttributes = {};
        isLive = false;
      }
    }

    debugPrint('Parsed ${items.length} items from M3U/M3U8');
    return items;
  }

  /// Parse #EXTINF line and extract all attributes
  Map<String, String> _parseExtInf(String line) {
    final result = <String, String>{};

    // Remove #EXTINF: prefix
    var content = line.substring(8);

    // Find the comma that separates attributes from name
    int commaIndex = -1;
    bool inQuotes = false;

    for (int i = 0; i < content.length; i++) {
      final char = content[i];
      if (char == '"') {
        inQuotes = !inQuotes;
      } else if (char == ',' && !inQuotes) {
        commaIndex = i;
        break;
      }
    }

    if (commaIndex > 0) {
      // Extract name (after the comma)
      result['name'] = content.substring(commaIndex + 1).trim();

      // Parse attributes (before the comma)
      final attrPart = content.substring(0, commaIndex);

      // Extract duration (first number before any space)
      final durationMatch = RegExp(r'^(-?\d+)').firstMatch(attrPart);
      if (durationMatch != null) {
        result['duration'] = durationMatch.group(1)!;
      }

      // Extract quoted attributes like tvg-logo="url" group-title="name"
      final attrRegex = RegExp(r'(\S+?)="([^"]*)"');
      for (final match in attrRegex.allMatches(attrPart)) {
        final key = match.group(1)!.toLowerCase();
        final value = match.group(2)!;
        result[key] = value;
      }
    } else {
      // No comma found, whole content is duration or name
      final durationMatch = RegExp(r'^(-?\d+)').firstMatch(content);
      if (durationMatch != null) {
        result['duration'] = durationMatch.group(1)!;
      }
      result['name'] = content.replaceFirst(RegExp(r'^-?\d+\s*'), '').trim();
    }

    return result;
  }

  bool _isUrl(String path) {
    return path.startsWith('http://') ||
        path.startsWith('https://') ||
        path.startsWith('rtsp://') ||
        path.startsWith('rtmp://') ||
        path.startsWith('mms://');
  }

  /// Static wrapper for _isUrl used in isolates
  static bool _isUrlStatic(String path) {
    return path.startsWith('http://') ||
        path.startsWith('https://') ||
        path.startsWith('rtsp://') ||
        path.startsWith('rtmp://') ||
        path.startsWith('mms://');
  }

  String _extractNameFromPath(String path) {
    if (_isUrl(path)) {
      try {
        final uri = Uri.parse(path);
        if (uri.pathSegments.isNotEmpty) {
          return uri.pathSegments.last;
        }
        return uri.host;
      } catch (_) {
        return 'Stream';
      }
    }
    return p.basename(path);
  }

  List<PlaylistServiceItem> _parsePLS(String content, String baseDir) {
    final items = <PlaylistServiceItem>[];
    final lines = content.split('\n').map((l) => l.trim()).toList();

    final files = <int, String>{};
    final titles = <int, String>{};
    final lengths = <int, int>{};

    for (final line in lines) {
      final lowerLine = line.toLowerCase();

      if (lowerLine.startsWith('file')) {
        final match =
            RegExp(r'file(\d+)=(.+)', caseSensitive: false).firstMatch(line);
        if (match != null) {
          final index = int.parse(match.group(1)!);
          files[index] = match.group(2)!;
        }
      } else if (lowerLine.startsWith('title')) {
        final match =
            RegExp(r'title(\d+)=(.+)', caseSensitive: false).firstMatch(line);
        if (match != null) {
          final index = int.parse(match.group(1)!);
          titles[index] = match.group(2)!;
        }
      } else if (lowerLine.startsWith('length')) {
        final match = RegExp(r'length(\d+)=(-?\d+)', caseSensitive: false)
            .firstMatch(line);
        if (match != null) {
          final index = int.parse(match.group(1)!);
          lengths[index] = int.parse(match.group(2)!);
        }
      }
    }

    for (final entry in files.entries) {
      String filePath = entry.value;

      if (!_isUrl(filePath) && !p.isAbsolute(filePath)) {
        filePath = p.normalize(p.join(baseDir, filePath));
      }

      if (_isUrl(filePath) || File(filePath).existsSync()) {
        final length = lengths[entry.key];
        final isLive = length == null || length < 0;

        items.add(PlaylistServiceItem(
          path: filePath,
          name: titles[entry.key] ?? _extractNameFromPath(filePath),
          duration: !isLive ? Duration(seconds: length) : null,
          isLive: isLive,
        ));
      }
    }

    debugPrint('Parsed ${items.length} items from PLS');
    return items;
  }
}

/// Data class to pass to compute() for isolate-based M3U parsing
class _M3UParseRequest {
  final String content;
  final String baseDir;
  _M3UParseRequest(this.content, this.baseDir);
}

/// Top-level function for running M3U parsing in an isolate via compute().
/// Must be top-level (not a closure or instance method) for compute() to work.
List<PlaylistServiceItem> _parseM3UInIsolate(_M3UParseRequest request) {
  final items = <PlaylistServiceItem>[];
  final lines = request.content.split('\n');
  final baseDir = request.baseDir;

  String? pendingName;
  Duration? pendingDuration;
  String? pendingLogo;
  String? pendingGroup;
  Map<String, String> pendingAttributes = {};
  bool isLive = false;

  for (int i = 0; i < lines.length; i++) {
    final line = lines[i].trim();

    if (line.isEmpty) continue;
    if (line.startsWith('#EXTM3U')) continue;

    if (line.startsWith('#EXTINF:')) {
      final parsed = _parseExtInfStatic(line);
      pendingName = parsed['name'];
      pendingLogo = parsed['tvg-logo'];
      pendingGroup = parsed['group-title'];
      pendingAttributes = parsed;

      final durationStr = parsed['duration'];
      if (durationStr != null) {
        final duration = int.tryParse(durationStr);
        if (duration != null && duration > 0) {
          pendingDuration = Duration(seconds: duration);
          isLive = false;
        } else {
          pendingDuration = null;
          isLive = true;
        }
      }
    } else if (!line.startsWith('#')) {
      String filePath = line;

      // Handle relative paths — for URLs just resolve relative URLs
      if (!PlaylistService._isUrlStatic(filePath) && !p.isAbsolute(filePath)) {
        if (PlaylistService._isUrlStatic(baseDir)) {
          filePath = '$baseDir/$filePath';
        } else {
          filePath = p.normalize(p.join(baseDir, filePath));
        }
      }

      // For network playlists we always add URL entries (skip File.existsSync in isolate)
      if (PlaylistService._isUrlStatic(filePath) || filePath.isNotEmpty) {
        items.add(PlaylistServiceItem(
          path: filePath,
          name: pendingName ?? _extractNameFromPathStatic(filePath),
          duration: pendingDuration,
          logoUrl: pendingLogo,
          groupTitle: pendingGroup,
          isLive: isLive,
          attributes: Map.from(pendingAttributes),
        ));
      }

      // Reset
      pendingName = null;
      pendingDuration = null;
      pendingLogo = null;
      pendingGroup = null;
      pendingAttributes = {};
      isLive = false;
    }
  }

  return items;
}

/// Static EXTINF parser for use in isolate (cannot access instance methods)
Map<String, String> _parseExtInfStatic(String line) {
  final result = <String, String>{};
  var content = line.substring(8);

  int commaIndex = -1;
  bool inQuotes = false;

  for (int i = 0; i < content.length; i++) {
    final char = content[i];
    if (char == '"') {
      inQuotes = !inQuotes;
    } else if (char == ',' && !inQuotes) {
      commaIndex = i;
      break;
    }
  }

  if (commaIndex > 0) {
    result['name'] = content.substring(commaIndex + 1).trim();
    final attrPart = content.substring(0, commaIndex);
    final durationMatch = RegExp(r'^(-?\d+)').firstMatch(attrPart);
    if (durationMatch != null) {
      result['duration'] = durationMatch.group(1)!;
    }
    final attrRegex = RegExp(r'(\S+?)="([^"]*)"');
    for (final match in attrRegex.allMatches(attrPart)) {
      result[match.group(1)!.toLowerCase()] = match.group(2)!;
    }
  } else {
    final durationMatch = RegExp(r'^(-?\d+)').firstMatch(content);
    if (durationMatch != null) {
      result['duration'] = durationMatch.group(1)!;
    }
    result['name'] = content.replaceFirst(RegExp(r'^-?\d+\s*'), '').trim();
  }

  return result;
}

/// Static name extractor for use in isolate
String _extractNameFromPathStatic(String path) {
  if (PlaylistService._isUrlStatic(path)) {
    try {
      final uri = Uri.parse(path);
      if (uri.pathSegments.isNotEmpty) return uri.pathSegments.last;
      return uri.host;
    } catch (_) {
      return 'Stream';
    }
  }
  return p.basename(path);
}
