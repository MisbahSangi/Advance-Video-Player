import 'dart:io';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:file_picker/file_picker.dart';
import '../providers/player_provider.dart';
import '../providers/playlist_provider.dart';
import '../providers/history_provider.dart';
import '../theme/app_theme.dart';

class PlaylistPanel extends StatefulWidget {
  const PlaylistPanel({super.key});

  @override
  State<PlaylistPanel> createState() => _PlaylistPanelState();
}

class _PlaylistPanelState extends State<PlaylistPanel> {
  bool _isLoading = false;
  String? _loadingMessage;
  String? _selectedGroup;
  String _searchQuery = '';
  final TextEditingController _searchController = TextEditingController();
  SmartPlaylistType? _activeSmartPlaylist;

  static const List<String> _videoExtensions = [
    '.mp4',
    '.mkv',
    '.avi',
    '.mov',
    '.wmv',
    '.flv',
    '.webm',
    '.m4v',
    '.mpg',
    '.mpeg',
    '.3gp',
    '.3g2',
    '.ts',
    '.mts',
    '.m2ts',
    '.vob',
    '.ogv',
    '.divx',
    '.xvid',
    '.asf',
    '.rm',
    '.rmvb',
    '.f4v',
    '.dat',
    '.mxf',
  ];

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  /// Filter items by group, search, and smart playlist
  List<PlaylistItem> _getFilteredItems(
      PlaylistProvider playlist, HistoryProvider history) {
    // If a smart playlist is active, use that as the base
    List<PlaylistItem> items;
    if (_activeSmartPlaylist != null) {
      items = playlist.getSmartPlaylist(
        _activeSmartPlaylist!,
        playCountMap: history.playCountMap,
      );
    } else {
      items = playlist.items;
    }

    // Filter by group
    if (_selectedGroup != null && _selectedGroup!.isNotEmpty) {
      items = items.where((item) => item.groupTitle == _selectedGroup).toList();
    }

    // Filter by search
    if (_searchQuery.isNotEmpty) {
      items = items
          .where((item) =>
              item.name.toLowerCase().contains(_searchQuery.toLowerCase()))
          .toList();
    }

    return items;
  }

  @override
  Widget build(BuildContext context) {
    final playlist = context.watch<PlaylistProvider>();
    final player = context.watch<PlayerProvider>();
    final history = context.watch<HistoryProvider>();
    final filteredItems = _getFilteredItems(playlist, history);

    return Column(
      children: [
        // Header
        _buildHeader(playlist),

        // Smart Playlists
        if (playlist.items.isNotEmpty)
          _buildSmartPlaylistChips(playlist, history),

        // Search Bar
        if (playlist.items.length > 5) _buildSearchBar(),

        // Group Filter
        if (playlist.groupTitles.isNotEmpty) _buildGroupFilter(playlist),

        // Import/Export Row
        _buildImportExportRow(playlist),

        // Divider
        Divider(
            color: AppColors.textMutedC(context).withValues(alpha: 0.3),
            height: 1),

        // Content
        Expanded(
          child: _isLoading
              ? _buildLoadingState()
              : filteredItems.isEmpty
                  ? _buildEmptyState(playlist)
                  : _buildPlaylistItems(filteredItems, playlist, player),
        ),

        // Bottom Actions
        if (playlist.items.isNotEmpty) _buildBottomActions(playlist),
      ],
    );
  }

  Widget _buildHeader(PlaylistProvider playlist) {
    final liveCount = playlist.items.where((i) => i.isLive).length;

    return Container(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          // Icon
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.primaryRed.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.playlist_play,
              color: AppColors.primaryRed,
              size: 24,
            ),
          ),

          const SizedBox(width: 12),

          // Title & Count
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Playlist',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Row(
                  children: [
                    Text(
                      '${playlist.items.length} item${playlist.items.length != 1 ? 's' : ''}',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textMutedC(context),
                      ),
                    ),
                    if (liveCount > 0) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 1),
                        decoration: BoxDecoration(
                          color: Colors.red.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          '$liveCount LIVE',
                          style: const TextStyle(
                            fontSize: 9,
                            color: Colors.red,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),

          // Add Menu Button
          PopupMenuButton<String>(
            icon: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppColors.surface(context),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.add, size: 20),
            ),
            tooltip: 'Add Files',
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            color: AppColors.dialog(context),
            onSelected: _handleAddMenuSelection,
            itemBuilder: (context) => [
              _buildPopupMenuItem(
                value: 'files',
                icon: Icons.video_file,
                label: 'Add Media Files',
                subtitle: 'Select video or audio files',
              ),
              _buildPopupMenuItem(
                value: 'folder',
                icon: Icons.folder,
                label: 'Add Folder',
                subtitle: 'Add all media from a folder',
              ),
              _buildPopupMenuItem(
                value: 'folder_recursive',
                icon: Icons.folder_copy,
                label: 'Add Folder (Include Subfolders)',
                subtitle: 'Add media from folder and subfolders',
              ),
              const PopupMenuDivider(),
              _buildPopupMenuItem(
                value: 'url',
                icon: Icons.link,
                label: 'Add URL',
                subtitle: 'Add network stream or URL',
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSearchBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: TextField(
        controller: _searchController,
        onChanged: (value) {
          setState(() => _searchQuery = value);
        },
        style: const TextStyle(fontSize: 13),
        decoration: InputDecoration(
          hintText: 'Search playlist...',
          hintStyle: TextStyle(color: Colors.grey[600], fontSize: 13),
          prefixIcon: Icon(Icons.search, size: 20, color: Colors.grey[500]),
          suffixIcon: _searchQuery.isNotEmpty
              ? IconButton(
                  icon: const Icon(Icons.close, size: 18),
                  onPressed: () {
                    _searchController.clear();
                    setState(() => _searchQuery = '');
                  },
                )
              : null,
          filled: true,
          fillColor: AppColors.surface(context),
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide.none,
          ),
          isDense: true,
        ),
      ),
    );
  }

  /// Group filter chips
  Widget _buildGroupFilter(PlaylistProvider playlist) {
    final groups = playlist.groupTitles;

    return SizedBox(
      height: 44,
      child: ScrollConfiguration(
        behavior: ScrollConfiguration.of(context).copyWith(
          dragDevices: {
            PointerDeviceKind.touch,
            PointerDeviceKind.mouse,
            PointerDeviceKind.stylus,
            PointerDeviceKind.trackpad,
          },
        ),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Row(
            children: [
              // "All" chip
              _buildGroupChip(
                label: 'All (${playlist.items.length})',
                isSelected: _selectedGroup == null,
                onTap: () => setState(() => _selectedGroup = null),
              ),
              const SizedBox(width: 8),

              // Group chips
              ...groups.map((group) {
                final count = playlist.getItemsByGroup(group).length;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: _buildGroupChip(
                    label: '$group ($count)',
                    isSelected: _selectedGroup == group,
                    onTap: () => setState(() {
                      _selectedGroup = _selectedGroup == group ? null : group;
                    }),
                  ),
                );
              }),
              const SizedBox(width: 12),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildGroupChip({
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        decoration: BoxDecoration(
          color: isSelected
              ? AppColors.primaryRed.withValues(alpha: 0.2)
              : AppColors.surface(context),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected
                ? AppColors.primaryRed
                : AppColors.textMutedC(context).withValues(alpha: 0.3),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
            color: isSelected
                ? AppColors.primaryRed
                : AppColors.textSecondaryC(context),
          ),
        ),
      ),
    );
  }

  /// Smart playlist filter chips
  Widget _buildSmartPlaylistChips(
      PlaylistProvider playlist, HistoryProvider history) {
    final smartTypes = <SmartPlaylistType, _SmartPlaylistInfo>{
      SmartPlaylistType.recentlyAdded: _SmartPlaylistInfo(
        label: 'Recent',
        icon: Icons.schedule,
        count:
            playlist.getSmartPlaylist(SmartPlaylistType.recentlyAdded).length,
      ),
      SmartPlaylistType.mostPlayed: _SmartPlaylistInfo(
        label: 'Most Played',
        icon: Icons.trending_up,
        count: playlist
            .getSmartPlaylist(SmartPlaylistType.mostPlayed,
                playCountMap: history.playCountMap)
            .length,
      ),
      SmartPlaylistType.longVideos: _SmartPlaylistInfo(
        label: 'Long (30m+)',
        icon: Icons.movie,
        count: playlist.getSmartPlaylist(SmartPlaylistType.longVideos).length,
      ),
      SmartPlaylistType.shortClips: _SmartPlaylistInfo(
        label: 'Short (<5m)',
        icon: Icons.short_text,
        count: playlist.getSmartPlaylist(SmartPlaylistType.shortClips).length,
      ),
      SmartPlaylistType.audioOnly: _SmartPlaylistInfo(
        label: 'Audio',
        icon: Icons.audiotrack,
        count: playlist.getSmartPlaylist(SmartPlaylistType.audioOnly).length,
      ),
      SmartPlaylistType.networkStreams: _SmartPlaylistInfo(
        label: 'Streams',
        icon: Icons.wifi,
        count:
            playlist.getSmartPlaylist(SmartPlaylistType.networkStreams).length,
      ),
    };

    // Only show chips that have items (or the currently active one)
    final visibleTypes = smartTypes.entries
        .where((e) => e.value.count > 0 || _activeSmartPlaylist == e.key)
        .toList();

    if (visibleTypes.isEmpty) return const SizedBox.shrink();

    return SizedBox(
      height: 44,
      child: ScrollConfiguration(
        behavior: ScrollConfiguration.of(context).copyWith(
          dragDevices: {
            PointerDeviceKind.touch,
            PointerDeviceKind.mouse,
            PointerDeviceKind.stylus,
            PointerDeviceKind.trackpad,
          },
        ),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Row(
            children: visibleTypes.map((entry) {
              final type = entry.key;
              final info = entry.value;
              final isActive = _activeSmartPlaylist == type;

              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: GestureDetector(
                  onTap: () {
                    setState(() {
                      _activeSmartPlaylist =
                          _activeSmartPlaylist == type ? null : type;
                    });
                  },
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: isActive
                          ? AppColors.primaryRed.withValues(alpha: 0.15)
                          : AppColors.surface(context),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: isActive
                            ? AppColors.primaryRed
                            : AppColors.textMutedC(context)
                                .withValues(alpha: 0.3),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          info.icon,
                          size: 14,
                          color: isActive
                              ? AppColors.primaryRed
                              : AppColors.textSecondaryC(context),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '${info.label} (${info.count})',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight:
                                isActive ? FontWeight.bold : FontWeight.normal,
                            color: isActive
                                ? AppColors.primaryRed
                                : AppColors.textSecondaryC(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ),
      ),
    );
  }

  Widget _buildImportExportRow(PlaylistProvider playlist) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: _buildImportExportButton(
              icon: Icons.file_download_outlined,
              label: 'Import',
              onTap: () => _importPlaylist(playlist),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _buildImportExportButton(
              icon: Icons.file_upload_outlined,
              label: 'Export',
              enabled: playlist.items.isNotEmpty,
              onTap: () => _exportPlaylist(playlist),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildImportExportButton({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    bool enabled = true,
  }) {
    return InkWell(
      onTap: enabled ? onTap : null,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: enabled
              ? AppColors.surface(context)
              : AppColors.surface(context).withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
              color: AppColors.textMutedC(context).withValues(alpha: 0.3)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon,
                size: 18,
                color: enabled
                    ? AppColors.primaryRed
                    : AppColors.textMutedC(context)),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: enabled
                    ? AppColors.textPrimaryC(context)
                    : AppColors.textMutedC(context),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _importPlaylist(PlaylistProvider playlist) async {
    setState(() {
      _isLoading = true;
      _loadingMessage = 'Importing playlist...';
    });

    try {
      final count = await playlist.importFromFile();

      if (!mounted) return;

      if (count > 0) {
        _showSnackBar(
            'Imported $count item${count != 1 ? 's' : ''} to playlist');
      } else {
        _showSnackBar('No valid items found in playlist file', isError: true);
      }
    } catch (e) {
      if (mounted) {
        _showSnackBar('Error importing playlist: $e', isError: true);
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _loadingMessage = null;
        });
      }
    }
  }

  Future<void> _exportPlaylist(PlaylistProvider playlist) async {
    if (playlist.items.isEmpty) {
      _showSnackBar('Playlist is empty', isError: true);
      return;
    }

    setState(() {
      _isLoading = true;
      _loadingMessage = 'Exporting playlist...';
    });

    try {
      final result = await playlist.exportToFile();

      if (!mounted) return;

      if (result != null) {
        _showSnackBar('Playlist exported successfully');
      }
    } catch (e) {
      if (mounted) {
        _showSnackBar('Error exporting playlist: $e', isError: true);
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _loadingMessage = null;
        });
      }
    }
  }

  PopupMenuItem<String> _buildPopupMenuItem({
    required String value,
    required IconData icon,
    required String label,
    String? subtitle,
  }) {
    return PopupMenuItem<String>(
      value: value,
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.surface(context),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, size: 20, color: AppColors.primaryRed),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    style: const TextStyle(fontWeight: FontWeight.w500)),
                if (subtitle != null)
                  Text(
                    subtitle,
                    style: TextStyle(
                        fontSize: 11, color: AppColors.textMutedC(context)),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _handleAddMenuSelection(String value) {
    switch (value) {
      case 'files':
        _addVideoFiles();
        break;
      case 'folder':
        _addFolder(recursive: false);
        break;
      case 'folder_recursive':
        _addFolder(recursive: true);
        break;
      case 'url':
        _showAddUrlDialog();
        break;
    }
  }

  Future<void> _addVideoFiles() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: [
        'mp4',
        'mkv',
        'avi',
        'mov',
        'wmv',
        'flv',
        'webm',
        'm4v',
        'mpg',
        'mpeg',
        '3gp',
        'ts',
        'mts',
        'm2ts',
        'vob',
        'ogv',
        'mp3',
        'flac',
        'wav',
        'aac',
        'ogg',
        'm4a',
        'wma',
        'opus',
      ],
      allowMultiple: true,
    );

    if (result != null && result.files.isNotEmpty && mounted) {
      final playlist = context.read<PlaylistProvider>();
      int addedCount = 0;

      for (final file in result.files) {
        if (file.path != null) {
          playlist.addFile(file.path!, file.name);
          addedCount++;
        }
      }

      _showSnackBar(
          'Added $addedCount file${addedCount != 1 ? 's' : ''} to playlist');
    }
  }

  Future<void> _addFolder({required bool recursive}) async {
    final folderPath = await FilePicker.platform.getDirectoryPath(
      dialogTitle: 'Select Folder',
    );

    if (folderPath == null || !mounted) return;

    setState(() {
      _isLoading = true;
      _loadingMessage = 'Scanning folder...';
    });

    try {
      final playlist = context.read<PlaylistProvider>();
      final directory = Directory(folderPath);
      final videoFiles = <File>[];

      await _scanDirectory(directory, videoFiles, recursive);

      if (!mounted) return;

      if (videoFiles.isEmpty) {
        _showSnackBar('No media files found in the selected folder',
            isError: true);
      } else {
        videoFiles.sort(
            (a, b) => a.path.toLowerCase().compareTo(b.path.toLowerCase()));

        setState(
            () => _loadingMessage = 'Adding ${videoFiles.length} files...');

        for (final file in videoFiles) {
          final name = file.path.split(Platform.pathSeparator).last;
          playlist.addFile(file.path, name);
        }

        _showSnackBar(
            'Added ${videoFiles.length} file${videoFiles.length != 1 ? 's' : ''} to playlist');
      }
    } catch (e) {
      if (mounted) {
        _showSnackBar('Error scanning folder: $e', isError: true);
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _loadingMessage = null;
        });
      }
    }
  }

  Future<void> _scanDirectory(
      Directory directory, List<File> videoFiles, bool recursive) async {
    try {
      final entities = directory.listSync(followLinks: false);

      for (final entity in entities) {
        if (entity is File) {
          final extension = entity.path.toLowerCase().split('.').last;
          if (_videoExtensions.contains('.$extension')) {
            videoFiles.add(entity);
          }
        } else if (entity is Directory && recursive) {
          await _scanDirectory(entity, videoFiles, recursive);
        }
      }
    } catch (e) {
      debugPrint('Error scanning directory: $e');
    }
  }

  void _showAddUrlDialog() {
    final urlController = TextEditingController();
    final titleController = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppColors.primaryRed.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.link, color: AppColors.primaryRed),
            ),
            const SizedBox(width: 12),
            const Text('Add URL'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: urlController,
              decoration: const InputDecoration(
                labelText: 'Stream URL',
                hintText: 'https://example.com/video.mp4',
                prefixIcon: Icon(Icons.link),
              ),
              autofocus: true,
            ),
            const SizedBox(height: 16),
            TextField(
              controller: titleController,
              decoration: const InputDecoration(
                labelText: 'Title (Optional)',
                hintText: 'My Video',
                prefixIcon: Icon(Icons.title),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              final url = urlController.text.trim();
              if (url.isNotEmpty) {
                final title = titleController.text.trim();
                context.read<PlaylistProvider>().addFile(
                      url,
                      title.isNotEmpty ? title : _extractTitleFromUrl(url),
                    );
                Navigator.pop(ctx);
                _showSnackBar('Added URL to playlist');
              }
            },
            child: const Text('Add'),
          ),
        ],
      ),
    );
  }

  String _extractTitleFromUrl(String url) {
    try {
      final uri = Uri.parse(url);
      if (uri.pathSegments.isNotEmpty) return uri.pathSegments.last;
    } catch (_) {}
    return 'Network Stream';
  }

  Widget _buildLoadingState() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const CircularProgressIndicator(color: AppColors.primaryRed),
          const SizedBox(height: 16),
          Text(
            _loadingMessage ?? 'Loading...',
            style: TextStyle(color: AppColors.textMutedC(context)),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(PlaylistProvider playlist) {
    // Check if items exist but filtered out
    if (playlist.items.isNotEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.search_off,
                size: 48, color: AppColors.textMutedC(context)),
            const SizedBox(height: 16),
            Text(
              'No matches found',
              style: TextStyle(
                  fontSize: 16, color: AppColors.textSecondaryC(context)),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () {
                setState(() {
                  _selectedGroup = null;
                  _searchQuery = '';
                  _searchController.clear();
                });
              },
              child: const Text('Clear Filters'),
            ),
          ],
        ),
      );
    }

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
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
                Icons.playlist_add,
                size: 48,
                color: AppColors.primaryRed.withValues(alpha: 0.7),
              ),
            ),
            const SizedBox(height: 24),
            const Text(
              'No Videos Yet',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              'Add videos to your playlist to get started',
              style:
                  TextStyle(fontSize: 13, color: AppColors.textMutedC(context)),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                _buildQuickActionButton(
                  icon: Icons.video_file,
                  label: 'Add Files',
                  onTap: _addVideoFiles,
                ),
                _buildQuickActionButton(
                  icon: Icons.folder,
                  label: 'Add Folder',
                  onTap: () => _addFolder(recursive: false),
                ),
                _buildQuickActionButton(
                  icon: Icons.file_download_outlined,
                  label: 'Import M3U',
                  onTap: () =>
                      _importPlaylist(context.read<PlaylistProvider>()),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickActionButton({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return OutlinedButton.icon(
      onPressed: onTap,
      icon: Icon(icon, size: 18),
      label: Text(label),
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.primaryRed,
        side: BorderSide(color: AppColors.primaryRed.withValues(alpha: 0.5)),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      ),
    );
  }

  Widget _buildPlaylistItems(
    List<PlaylistItem> filteredItems,
    PlaylistProvider playlist,
    PlayerProvider player,
  ) {
    // Use ReorderableListView only when not filtering
    if (_searchQuery.isEmpty && _selectedGroup == null) {
      return ReorderableListView.builder(
        padding: const EdgeInsets.symmetric(vertical: 8),
        itemCount: filteredItems.length,
        onReorder: (oldIndex, newIndex) {
          if (newIndex > oldIndex) newIndex--;
          playlist.reorder(oldIndex, newIndex);
        },
        proxyDecorator: (child, index, animation) {
          return AnimatedBuilder(
            animation: animation,
            builder: (context, child) {
              final scale = 1.0 + 0.02 * animation.value;
              return Transform.scale(
                scale: scale,
                child: Material(
                  elevation: 6 * animation.value,
                  color: Colors.transparent,
                  shadowColor: AppColors.primaryRed.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(12),
                  child: child,
                ),
              );
            },
            child: child,
          );
        },
        itemBuilder: (context, index) {
          final item = filteredItems[index];
          final actualIndex = playlist.items.indexOf(item);
          final isPlaying = playlist.currentIndex == actualIndex;

          return _PlaylistItemWidget(
            key: ValueKey(item.id),
            item: item,
            index: actualIndex,
            displayIndex: index,
            isPlaying: isPlaying,
            onTap: () {
              playlist.setCurrentIndex(actualIndex);
              if (item.isNetworkStream) {
                player.openUrl(item.path, title: item.name);
              } else {
                player.openFile(item.path);
              }
            },
            onRemove: () {
              playlist.removeAt(actualIndex);
              _showSnackBar('Removed from playlist');
            },
          );
        },
      );
    }

    // Fallback to regular ListView when filtering
    return ListView.builder(
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: filteredItems.length,
      itemBuilder: (context, index) {
        final item = filteredItems[index];
        final actualIndex = playlist.items.indexOf(item);
        final isPlaying = playlist.currentIndex == actualIndex;

        return _PlaylistItemWidget(
          key: ValueKey(item.id),
          item: item,
          index: actualIndex,
          displayIndex: index,
          isPlaying: isPlaying,
          onTap: () {
            playlist.setCurrentIndex(actualIndex);
            if (item.isNetworkStream) {
              player.openUrl(item.path, title: item.name);
            } else {
              player.openFile(item.path);
            }
          },
          onRemove: () {
            playlist.removeAt(actualIndex);
            _showSnackBar('Removed from playlist');
          },
        );
      },
    );
  }

  Widget _buildBottomActions(PlaylistProvider playlist) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.card(context),
        border: Border(
          top: BorderSide(
              color: AppColors.textMutedC(context).withValues(alpha: 0.3)),
        ),
      ),
      child: Row(
        children: [
          _buildActionButton(
            icon: Icons.shuffle,
            label: 'Shuffle',
            isActive: playlist.isShuffled,
            onTap: () => playlist.toggleShuffle(),
          ),
          const SizedBox(width: 8),
          _buildActionButton(
            icon: _getRepeatIcon(playlist.repeatMode),
            label: _getRepeatLabel(playlist.repeatMode),
            isActive: playlist.repeatMode != RepeatMode.none,
            onTap: () => playlist.cycleRepeatMode(),
          ),
          const Spacer(),
          TextButton.icon(
            onPressed: () => _showClearPlaylistDialog(playlist),
            icon: const Icon(Icons.delete_outline, size: 18),
            label: const Text('Clear'),
            style: TextButton.styleFrom(
                foregroundColor: AppColors.textMutedC(context)),
          ),
        ],
      ),
    );
  }

  Widget _buildActionButton({
    required IconData icon,
    required String label,
    required bool isActive,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: isActive
              ? AppColors.primaryRed.withValues(alpha: 0.15)
              : AppColors.surface(context),
          borderRadius: BorderRadius.circular(8),
          border: isActive
              ? Border.all(color: AppColors.primaryRed.withValues(alpha: 0.5))
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon,
                size: 18,
                color: isActive
                    ? AppColors.primaryRed
                    : AppColors.textMutedC(context)),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                color: isActive
                    ? AppColors.primaryRed
                    : AppColors.textMutedC(context),
                fontWeight: isActive ? FontWeight.w600 : FontWeight.normal,
              ),
            ),
          ],
        ),
      ),
    );
  }

  IconData _getRepeatIcon(RepeatMode mode) {
    switch (mode) {
      case RepeatMode.none:
        return Icons.repeat;
      case RepeatMode.all:
        return Icons.repeat;
      case RepeatMode.one:
        return Icons.repeat_one;
    }
  }

  String _getRepeatLabel(RepeatMode mode) {
    switch (mode) {
      case RepeatMode.none:
        return 'Repeat';
      case RepeatMode.all:
        return 'Repeat All';
      case RepeatMode.one:
        return 'Repeat One';
    }
  }

  void _showClearPlaylistDialog(PlaylistProvider playlist) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Clear Playlist?'),
        content: Text(
            'This will remove all ${playlist.items.length} items from the playlist.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () {
              playlist.clear();
              setState(() {
                _selectedGroup = null;
                _searchQuery = '';
                _searchController.clear();
              });
              Navigator.pop(ctx);
              _showSnackBar('Playlist cleared');
            },
            child: const Text('Clear All'),
          ),
        ],
      ),
    );
  }

  void _showSnackBar(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? AppColors.error : AppColors.success,
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.all(16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    );
  }
}

// ==================== PLAYLIST ITEM WIDGET ====================

class _PlaylistItemWidget extends StatefulWidget {
  final PlaylistItem item;
  final int index;
  final int displayIndex;
  final bool isPlaying;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  const _PlaylistItemWidget({
    super.key,
    required this.item,
    required this.index,
    required this.displayIndex,
    required this.isPlaying,
    required this.onTap,
    required this.onRemove,
  });

  @override
  State<_PlaylistItemWidget> createState() => _PlaylistItemWidgetState();
}

class _PlaylistItemWidgetState extends State<_PlaylistItemWidget> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
        decoration: BoxDecoration(
          color: widget.isPlaying
              ? AppColors.primaryRed.withValues(alpha: 0.15)
              : _isHovered
                  ? AppColors.surface(context)
                  : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          border: widget.isPlaying
              ? Border.all(color: AppColors.primaryRed.withValues(alpha: 0.5))
              : null,
        ),
        child: InkWell(
          onTap: widget.onTap,
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              children: [
                // Thumbnail / Index / Logo
                _buildLeading(),

                const SizedBox(width: 12),

                // Title & Info
                Expanded(child: _buildTitleSection()),

                // Badges & Actions
                _buildTrailing(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLeading() {
    // Show channel logo if available
    if (widget.item.logoUrl != null && widget.item.logoUrl!.isNotEmpty) {
      return Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: AppColors.surface(context),
          borderRadius: BorderRadius.circular(8),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: Image.network(
            widget.item.logoUrl!,
            width: 40,
            height: 40,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => _buildDefaultLeading(),
          ),
        ),
      );
    }

    return _buildDefaultLeading();
  }

  Widget _buildDefaultLeading() {
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: widget.isPlaying
            ? AppColors.primaryRed
            : AppColors.surface(context),
        borderRadius: BorderRadius.circular(8),
      ),
      child: widget.isPlaying
          ? const Icon(Icons.play_arrow, color: Colors.white, size: 22)
          : Center(
              child: widget.item.isNetworkStream
                  ? Icon(
                      widget.item.isLive ? Icons.live_tv : Icons.language,
                      size: 20,
                      color: AppColors.textMutedC(context),
                    )
                  : Text(
                      '${widget.displayIndex + 1}',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: AppColors.textMutedC(context),
                        fontSize: 13,
                      ),
                    ),
            ),
    );
  }

  Widget _buildTitleSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          widget.item.name,
          style: TextStyle(
            fontSize: 13,
            fontWeight: widget.isPlaying ? FontWeight.w600 : FontWeight.normal,
            color: widget.isPlaying
                ? AppColors.primaryRed
                : AppColors.textPrimaryC(context),
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 2),
        Row(
          children: [
            // Group tag
            if (widget.item.groupTitle != null &&
                widget.item.groupTitle!.isNotEmpty) ...[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(
                  color: Colors.blue.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(3),
                ),
                child: Text(
                  widget.item.groupTitle!,
                  style: const TextStyle(fontSize: 9, color: Colors.blue),
                ),
              ),
              const SizedBox(width: 6),
            ],

            // Duration or LIVE
            if (widget.item.isLive)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(
                  color: Colors.red.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(3),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.circle, size: 6, color: Colors.red),
                    SizedBox(width: 3),
                    Text(
                      'LIVE',
                      style: TextStyle(
                        fontSize: 9,
                        color: Colors.red,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              )
            else if (widget.item.duration != null)
              Text(
                _formatDuration(widget.item.duration!),
                style: TextStyle(
                    fontSize: 11, color: AppColors.textMutedC(context)),
              )
            else if (widget.item.isNetworkStream)
              Text(
                'Stream',
                style: TextStyle(
                    fontSize: 10, color: AppColors.textMutedC(context)),
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildTrailing() {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Remove button on hover
        AnimatedOpacity(
          opacity: _isHovered ? 1.0 : 0.0,
          duration: const Duration(milliseconds: 150),
          child: IconButton(
            onPressed: widget.onRemove,
            icon: const Icon(Icons.close, size: 16),
            tooltip: 'Remove',
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
            style: IconButton.styleFrom(
                foregroundColor: AppColors.textMutedC(context)),
          ),
        ),
      ],
    );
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
}

/// Helper class for smart playlist chip data
class _SmartPlaylistInfo {
  final String label;
  final IconData icon;
  final int count;

  const _SmartPlaylistInfo({
    required this.label,
    required this.icon,
    required this.count,
  });
}
