import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/player_provider.dart';
import '../providers/settings_provider.dart';
import '../services/subtitle_download_service.dart';
import '../theme/app_theme.dart';

class SubtitleDownloadDialog extends StatefulWidget {
  const SubtitleDownloadDialog({super.key});

  @override
  State<SubtitleDownloadDialog> createState() => _SubtitleDownloadDialogState();
}

class _SubtitleDownloadDialogState extends State<SubtitleDownloadDialog> {
  final _searchController = TextEditingController();
  final _apiKeyController = TextEditingController();
  SubtitleLanguage _selectedLanguage = SubtitleLanguage.supported.first;
  List<SubtitleResult> _results = [];
  bool _isSearching = false;
  bool _isDownloading = false;
  String? _error;
  int? _downloadingFileId;

  @override
  void initState() {
    super.initState();
    // Pre-fill search with current media name
    final player = context.read<PlayerProvider>();
    if (player.currentMediaName != null) {
      // Clean up the filename for searching
      String name = player.currentMediaName!;
      // Remove file extension
      name = name.replaceAll(RegExp(r'\.[^.]+$'), '');
      // Remove common tags like resolution, codec, etc.
      name = name.replaceAll(
          RegExp(
              r'[\.\[\(]?(1080p|720p|480p|2160p|4k|BluRay|WEB-DL|HDRip|BRRip|x264|x265|HEVC|AAC|DTS|10Bit|10bit|WEB|HDTV|DVDRip|REMUX|AVC)[\.\]\)]?',
              caseSensitive: false),
          '');
      // Replace dots and underscores with spaces
      name = name.replaceAll(RegExp(r'[._]'), ' ');
      // Remove year in parentheses but keep it for search
      name = name.replaceAll(RegExp(r'\s+'), ' ').trim();
      _searchController.text = name;
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _apiKeyController.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final query = _searchController.text.trim();
    if (query.isEmpty) return;

    setState(() {
      _isSearching = true;
      _error = null;
      _results = [];
    });

    try {
      final results = await SubtitleDownloadService.searchSubtitles(
        query: query,
        languageCode: _selectedLanguage.code,
      );
      if (mounted) {
        setState(() {
          _results = results;
          _isSearching = false;
        });
      }
    } on SubtitleServiceException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.message;
          _isSearching = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = 'An unexpected error occurred';
          _isSearching = false;
        });
      }
    }
  }

  Future<void> _downloadAndApply(SubtitleResult result) async {
    if (result.fileId == null) {
      setState(() => _error = 'No downloadable file available');
      return;
    }

    setState(() {
      _isDownloading = true;
      _downloadingFileId = result.fileId;
      _error = null;
    });

    try {
      final path = await SubtitleDownloadService.downloadSubtitle(
        fileId: result.fileId!,
        fileName: result.fileName,
      );

      if (mounted) {
        final player = context.read<PlayerProvider>();
        await player.loadExternalSubtitle(path);

        if (mounted) {
          Navigator.pop(context);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Row(
                children: [
                  const Icon(Icons.check_circle, color: Colors.white, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text('Subtitle loaded: ${result.fileName}'),
                  ),
                ],
              ),
              backgroundColor: AppColors.success,
            ),
          );
        }
      }
    } on SubtitleServiceException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.message;
          _isDownloading = false;
          _downloadingFileId = null;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = 'Download failed';
          _isDownloading = false;
          _downloadingFileId = null;
        });
      }
    }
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
            child: const Icon(Icons.download,
                size: 24, color: AppColors.primaryRed),
          ),
          const SizedBox(width: 12),
          const Text('Download Subtitles'),
        ],
      ),
      content: SizedBox(
        width: MediaQuery.of(context).size.width > 560
            ? 520
            : MediaQuery.of(context).size.width - 80,
        height: 480,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // API key notice
            if (!SubtitleDownloadService.isConfigured)
              Container(
                padding: const EdgeInsets.all(12),
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: AppColors.warning.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: AppColors.warning.withValues(alpha: 0.3),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.warning_amber,
                            color: AppColors.warning, size: 20),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'API key required. Get a free key at opensubtitles.com/consumers',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondaryC(context),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: SizedBox(
                            height: 36,
                            child: TextField(
                              controller: _apiKeyController,
                              decoration: InputDecoration(
                                hintText: 'Paste your API key here...',
                                hintStyle: TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textMutedC(context),
                                ),
                                contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 0),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(6),
                                ),
                              ),
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        SizedBox(
                          height: 36,
                          child: ElevatedButton(
                            onPressed: () {
                              final key = _apiKeyController.text.trim();
                              if (key.isNotEmpty) {
                                context
                                    .read<SettingsProvider>()
                                    .setOpenSubtitlesApiKey(key);
                                setState(() {});
                              }
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primaryRed,
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 12),
                            ),
                            child: const Text('Save',
                                style: TextStyle(
                                    fontSize: 12, color: Colors.white)),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

            // Search bar and language selector
            Row(
              children: [
                // Search field
                Expanded(
                  child: SizedBox(
                    height: 44,
                    child: TextField(
                      controller: _searchController,
                      decoration: InputDecoration(
                        hintText: 'Search movie or show name...',
                        hintStyle: TextStyle(
                          color: AppColors.textMutedC(context),
                          fontSize: 14,
                        ),
                        prefixIcon: Icon(Icons.search,
                            color: AppColors.textMutedC(context), size: 20),
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 0),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      textInputAction: TextInputAction.search,
                      onSubmitted: (_) => _search(),
                    ),
                  ),
                ),
                const SizedBox(width: 8),

                // Language dropdown
                Container(
                  height: 44,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color:
                          AppColors.textMutedC(context).withValues(alpha: 0.3),
                    ),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<SubtitleLanguage>(
                      value: _selectedLanguage,
                      isDense: true,
                      items: SubtitleLanguage.supported.map((lang) {
                        return DropdownMenuItem(
                          value: lang,
                          child: Text(lang.name,
                              style: const TextStyle(fontSize: 13)),
                        );
                      }).toList(),
                      onChanged: (lang) {
                        if (lang != null) {
                          setState(() => _selectedLanguage = lang);
                        }
                      },
                    ),
                  ),
                ),
                const SizedBox(width: 8),

                // Search button
                SizedBox(
                  height: 44,
                  child: ElevatedButton(
                    onPressed: _isSearching ? null : _search,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primaryRed,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: _isSearching
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text('Search'),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 12),
            const Divider(),
            const SizedBox(height: 8),

            // Error message
            if (_error != null)
              Container(
                padding: const EdgeInsets.all(12),
                margin: const EdgeInsets.only(bottom: 8),
                decoration: BoxDecoration(
                  color: AppColors.error.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: AppColors.error.withValues(alpha: 0.3),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.error_outline,
                        color: AppColors.error, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _error!,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.error,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

            // Results list
            Expanded(
              child: _buildResultsList(),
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

  Widget _buildResultsList() {
    if (_isSearching) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 16),
            Text('Searching subtitles...'),
          ],
        ),
      );
    }

    if (_results.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.subtitles_off,
              size: 48,
              color: AppColors.textMutedC(context),
            ),
            const SizedBox(height: 12),
            Text(
              _searchController.text.isEmpty
                  ? 'Enter a movie or show name to search'
                  : 'No results found',
              style: TextStyle(
                color: AppColors.textMutedC(context),
                fontSize: 14,
              ),
            ),
            if (_searchController.text.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  'Try a different search term or language',
                  style: TextStyle(
                    color: AppColors.textMutedC(context),
                    fontSize: 12,
                  ),
                ),
              ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Results count
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            '${_results.length} subtitle${_results.length != 1 ? 's' : ''} found',
            style: TextStyle(
              fontSize: 12,
              color: AppColors.textMutedC(context),
            ),
          ),
        ),

        // Results
        Expanded(
          child: ListView.builder(
            itemCount: _results.length,
            itemBuilder: (context, index) => _buildResultItem(_results[index]),
          ),
        ),
      ],
    );
  }

  Widget _buildResultItem(SubtitleResult result) {
    final isDownloadingThis =
        _isDownloading && _downloadingFileId == result.fileId;

    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      decoration: BoxDecoration(
        color: AppColors.surface(context),
        borderRadius: BorderRadius.circular(8),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        leading: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: AppColors.primaryRed.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: const Icon(Icons.subtitles,
              color: AppColors.primaryRed, size: 20),
        ),
        title: Text(
          result.fileName,
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Row(
          children: [
            // Language badge
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: AppColors.info.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                result.language.toUpperCase(),
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: AppColors.info,
                ),
              ),
            ),
            const SizedBox(width: 8),
            // Downloads count
            Icon(Icons.download_outlined,
                size: 12, color: AppColors.textMutedC(context)),
            const SizedBox(width: 2),
            Text(
              _formatCount(result.downloadCount),
              style: TextStyle(
                fontSize: 11,
                color: AppColors.textMutedC(context),
              ),
            ),
            // Rating
            if (result.rating != null && result.rating! > 0) ...[
              const SizedBox(width: 8),
              const Icon(Icons.star, size: 12, color: AppColors.warning),
              const SizedBox(width: 2),
              Text(
                result.rating!.toStringAsFixed(1),
                style: TextStyle(
                  fontSize: 11,
                  color: AppColors.textMutedC(context),
                ),
              ),
            ],
            // Movie name / year
            if (result.movieName != null) ...[
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${result.movieName}${result.year != null ? ' (${result.year})' : ''}',
                  style: TextStyle(
                    fontSize: 11,
                    color: AppColors.textMutedC(context),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ],
        ),
        trailing: SizedBox(
          width: 100,
          child: ElevatedButton.icon(
            onPressed: (isDownloadingThis || result.fileId == null)
                ? null
                : () => _downloadAndApply(result),
            icon: isDownloadingThis
                ? const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.white),
                  )
                : const Icon(Icons.download, size: 14),
            label: Text(
              isDownloadingThis ? '...' : 'Apply',
              style: const TextStyle(fontSize: 12),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryRed,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(6),
              ),
              minimumSize: const Size(0, 32),
            ),
          ),
        ),
      ),
    );
  }

  String _formatCount(int count) {
    if (count >= 1000000) return '${(count / 1000000).toStringAsFixed(1)}M';
    if (count >= 1000) return '${(count / 1000).toStringAsFixed(1)}K';
    return count.toString();
  }
}
