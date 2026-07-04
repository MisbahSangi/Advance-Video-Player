import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// Result model for subtitle search
class SubtitleResult {
  final String id;
  final String fileName;
  final String language;
  final String languageCode;
  final int downloadCount;
  final double? rating;
  final String? releaseInfo;
  final int? fileId;
  final String? movieName;
  final int? year;

  SubtitleResult({
    required this.id,
    required this.fileName,
    required this.language,
    required this.languageCode,
    required this.downloadCount,
    this.rating,
    this.releaseInfo,
    this.fileId,
    this.movieName,
    this.year,
  });
}

/// Supported languages for subtitle search
class SubtitleLanguage {
  final String name;
  final String code;

  const SubtitleLanguage(this.name, this.code);

  static const List<SubtitleLanguage> supported = [
    SubtitleLanguage('English', 'en'),
    SubtitleLanguage('Spanish', 'es'),
    SubtitleLanguage('French', 'fr'),
    SubtitleLanguage('German', 'de'),
    SubtitleLanguage('Arabic', 'ar'),
    SubtitleLanguage('Hindi', 'hi'),
    SubtitleLanguage('Portuguese', 'pt-br'),
    SubtitleLanguage('Italian', 'it'),
    SubtitleLanguage('Dutch', 'nl'),
    SubtitleLanguage('Russian', 'ru'),
    SubtitleLanguage('Japanese', 'ja'),
    SubtitleLanguage('Korean', 'ko'),
    SubtitleLanguage('Chinese', 'zh-cn'),
    SubtitleLanguage('Turkish', 'tr'),
    SubtitleLanguage('Polish', 'pl'),
    SubtitleLanguage('Swedish', 'sv'),
    SubtitleLanguage('Indonesian', 'id'),
    SubtitleLanguage('Thai', 'th'),
    SubtitleLanguage('Vietnamese', 'vi'),
    SubtitleLanguage('Urdu', 'ur'),
  ];
}

class SubtitleDownloadService {
  static const String _baseUrl = 'https://api.opensubtitles.com/api/v1';

  /// Users can get a free API key at: https://www.opensubtitles.com/consumers
  static String _apiKey = 'WwVCAP1OOPfWmAoPmnUH1DGir9DjpSU9';

  /// Get the current API key
  static String get apiKey => _apiKey;

  /// Set the API key (call from settings)
  static void setApiKey(String key) {
    _apiKey = key.trim();
  }

  static const String _userAgent = 'AdvancedVideoPlayer v2.0.0';

  /// Search for subtitles by query string
  static Future<List<SubtitleResult>> searchSubtitles({
    required String query,
    String languageCode = 'en',
    int page = 1,
  }) async {
    try {
      final uri = Uri.https('api.opensubtitles.com', '/api/v1/subtitles', {
        'query': query,
        'languages': languageCode,
        'page': page.toString(),
        'order_by': 'download_count',
        'order_direction': 'desc',
      });

      debugPrint('=== SUBTITLE SEARCH ===');
      debugPrint(
          'API Key: ${apiKey.substring(0, 4)}...${apiKey.substring(apiKey.length - 4)}');
      debugPrint('URL: $uri');

      // MUST use dart:io HttpClient with userAgent property set on the client
      // object — NOT via headers map. OpenSubtitles rejects requests where
      // User-Agent is set via request.headers.set() or http package headers.
      final client = HttpClient();
      client.userAgent = _userAgent;
      final request = await client.getUrl(uri);
      request.headers.set('Api-Key', apiKey);

      final ioResponse =
          await request.close().timeout(const Duration(seconds: 15));
      final responseBody = await ioResponse.transform(utf8.decoder).join();
      client.close();

      debugPrint('Response status: ${ioResponse.statusCode}');
      if (ioResponse.statusCode != 200) {
        debugPrint('Response body: $responseBody');
      }

      if (ioResponse.statusCode == 200) {
        final data = json.decode(responseBody);
        final List<dynamic> results = data['data'] ?? [];

        return results.map<SubtitleResult>((item) {
          final attributes = item['attributes'] ?? {};
          final featureDetails = attributes['feature_details'] ?? {};
          final files = attributes['files'] as List<dynamic>?;
          final firstFile = files != null && files.isNotEmpty ? files[0] : null;

          return SubtitleResult(
            id: item['id']?.toString() ?? '',
            fileName: attributes['release'] ?? attributes['slug'] ?? 'Unknown',
            language: attributes['language'] ?? languageCode,
            languageCode: languageCode,
            downloadCount: attributes['download_count'] ?? 0,
            rating: (attributes['ratings'] as num?)?.toDouble(),
            releaseInfo: attributes['release'],
            fileId: firstFile?['file_id'],
            movieName: featureDetails['movie_name'] ??
                featureDetails['title'] ??
                featureDetails['parent_title'],
            year: featureDetails['year'],
          );
        }).toList();
      } else if (ioResponse.statusCode == 401) {
        throw SubtitleServiceException(
          'Invalid API key. Get a free key at opensubtitles.com/consumers',
        );
      } else if (ioResponse.statusCode == 429) {
        throw SubtitleServiceException(
          'Rate limit exceeded. Please wait a moment and try again.',
        );
      } else {
        throw SubtitleServiceException(
          'Search failed (HTTP ${ioResponse.statusCode})',
        );
      }
    } on SocketException {
      throw SubtitleServiceException(
        'No internet connection. Check your network.',
      );
    } on SubtitleServiceException {
      rethrow;
    } catch (e) {
      debugPrint('Subtitle search error: $e');
      throw SubtitleServiceException('Search failed: $e');
    }
  }

  /// Download a subtitle file and return its local path
  static Future<String> downloadSubtitle({
    required int fileId,
    required String fileName,
  }) async {
    try {
      // Step 1: Request download link using dart:io HttpClient
      // (must set userAgent on the client object, not via headers)
      final downloadUri = Uri.parse('$_baseUrl/download');
      final client = HttpClient();
      client.userAgent = _userAgent;
      final request = await client.postUrl(downloadUri);
      request.headers.set('Api-Key', apiKey);
      request.headers.contentType =
          ContentType('application', 'json', charset: 'utf-8');
      request.headers.set('Accept', 'application/json');
      request.write(json.encode({'file_id': fileId}));

      final downloadResponse =
          await request.close().timeout(const Duration(seconds: 15));
      final downloadBody =
          await downloadResponse.transform(utf8.decoder).join();
      client.close();

      if (downloadResponse.statusCode != 200) {
        throw SubtitleServiceException(
          'Download request failed (HTTP ${downloadResponse.statusCode})',
        );
      }

      final downloadData = json.decode(downloadBody);
      final downloadLink = downloadData['link'] as String?;

      if (downloadLink == null || downloadLink.isEmpty) {
        throw SubtitleServiceException('No download link available');
      }

      // Step 2: Download the actual file
      final fileClient = HttpClient();
      final fileRequest = await fileClient.getUrl(Uri.parse(downloadLink));
      final fileResponse =
          await fileRequest.close().timeout(const Duration(seconds: 30));

      if (fileResponse.statusCode != 200) {
        fileClient.close();
        throw SubtitleServiceException('File download failed');
      }

      // Step 3: Save to local cache directory
      final cacheDir = await _getSubtitleCacheDir();
      final sanitizedName = fileName
          .replaceAll(RegExp(r'[<>:"/\\|?*]'), '_')
          .replaceAll(RegExp(r'\s+'), '_');
      final localPath =
          '${cacheDir.path}/${sanitizedName}_${DateTime.now().millisecondsSinceEpoch}.srt';

      final file = File(localPath);
      final sink = file.openWrite();
      await fileResponse.pipe(sink);
      fileClient.close();

      debugPrint('Subtitle downloaded to: $localPath');
      return localPath;
    } on SubtitleServiceException {
      rethrow;
    } catch (e) {
      debugPrint('Subtitle download error: $e');
      throw SubtitleServiceException('Download failed: $e');
    }
  }

  /// Get/create a local cache directory for downloaded subtitles
  static Future<Directory> _getSubtitleCacheDir() async {
    final appDir = await getApplicationDocumentsDirectory();
    final subDir = Directory('${appDir.path}/subtitles');
    if (!await subDir.exists()) {
      await subDir.create(recursive: true);
    }
    return subDir;
  }

  /// Clear the subtitle cache
  static Future<void> clearCache() async {
    try {
      final dir = await _getSubtitleCacheDir();
      if (await dir.exists()) {
        await dir.delete(recursive: true);
        await dir.create(recursive: true);
      }
    } catch (e) {
      debugPrint('Error clearing subtitle cache: $e');
    }
  }

  /// Check if the API key has been configured
  static bool get isConfigured =>
      _apiKey != 'YOUR_OPENSUBTITLES_API_KEY' && _apiKey.isNotEmpty;
}

class SubtitleServiceException implements Exception {
  final String message;
  SubtitleServiceException(this.message);

  @override
  String toString() => message;
}
