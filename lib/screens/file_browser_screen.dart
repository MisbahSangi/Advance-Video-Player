import 'dart:io';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:provider/provider.dart';
import '../providers/player_provider.dart';
import '../providers/playlist_provider.dart';
import '../theme/app_theme.dart';

/// VLC/MX Player-style Android file browser.
/// Requests storage permission, then shows folder tree with video files.
class FileBrowserScreen extends StatefulWidget {
  const FileBrowserScreen({super.key});

  @override
  State<FileBrowserScreen> createState() => _FileBrowserScreenState();
}

class _FileBrowserScreenState extends State<FileBrowserScreen> {
  bool _hasPermission = false;
  bool _checkingPermission = true;
  bool _permissionDeniedPermanently = false;

  Directory _currentDir = Directory('/storage/emulated/0');
  final List<Directory> _navigationStack = [];
  List<FileSystemEntity> _entries = [];
  int _videoFileCount = 0;

  // Quick-access folders (like VLC)
  static const List<_QuickFolder> _quickFolders = [
    _QuickFolder(
        'Internal Storage', '/storage/emulated/0', Icons.phone_android),
    _QuickFolder('Downloads', '/storage/emulated/0/Download', Icons.download),
    _QuickFolder('Movies', '/storage/emulated/0/Movies', Icons.movie),
    _QuickFolder('DCIM', '/storage/emulated/0/DCIM', Icons.camera_alt),
    _QuickFolder('Videos', '/storage/emulated/0/Videos', Icons.video_library),
    _QuickFolder('Music', '/storage/emulated/0/Music', Icons.music_note),
    _QuickFolder(
        'Documents', '/storage/emulated/0/Documents', Icons.description),
  ];

  static const Set<String> _videoExtensions = {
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
    '.ts',
    '.mts',
    '.m2ts',
    '.vob',
    '.ogv',
  };

  static const Set<String> _audioExtensions = {
    '.mp3',
    '.flac',
    '.wav',
    '.aac',
    '.ogg',
    '.m4a',
    '.wma',
    '.opus',
    '.aiff',
    '.ape',
    '.alac',
  };

  Set<String> get _mediaExtensions =>
      {..._videoExtensions, ..._audioExtensions};

  @override
  void initState() {
    super.initState();
    _checkAndRequestPermission();
  }

  Future<void> _checkAndRequestPermission() async {
    setState(() {
      _checkingPermission = true;
      _permissionDeniedPermanently = false;
    });

    PermissionStatus status;

    // Check if already granted
    if (await Permission.manageExternalStorage.isGranted) {
      status = PermissionStatus.granted;
    } else if (await Permission.storage.isGranted) {
      status = PermissionStatus.granted;
    } else if (await Permission.videos.isGranted) {
      status = PermissionStatus.granted;
    } else {
      // Use device_info_plus to get exact SDK version
      final deviceInfo = await DeviceInfoPlugin().androidInfo;
      final sdkInt = deviceInfo.version.sdkInt;

      if (sdkInt >= 33) {
        // Android 13+ (API 33): Use granular media permissions
        final videoStatus = await Permission.videos.request();
        final audioStatus = await Permission.audio.request();
        if (videoStatus.isGranted || audioStatus.isGranted) {
          status = PermissionStatus.granted;
        } else {
          status = videoStatus;
        }
      } else if (sdkInt >= 30) {
        // Android 11-12 (API 30-32): Try MANAGE_EXTERNAL_STORAGE first
        status = await Permission.manageExternalStorage.request();
        if (!status.isGranted) {
          // Fallback to regular storage
          status = await Permission.storage.request();
        }
      } else {
        // Android 10 and below: Use legacy storage permission
        status = await Permission.storage.request();
      }
    }

    setState(() {
      _hasPermission = status.isGranted;
      _checkingPermission = false;
      _permissionDeniedPermanently = status.isPermanentlyDenied;
    });

    if (_hasPermission) {
      _loadDirectory(_currentDir);
    }
  }

  void _loadDirectory(Directory dir) {
    try {
      final allEntries = dir.listSync();
      final filtered = <FileSystemEntity>[];
      int videoCount = 0;

      for (final entry in allEntries) {
        final name = entry.path.split('/').last;
        if (name.startsWith('.')) continue; // Skip hidden

        if (entry is Directory) {
          filtered.add(entry);
        } else if (entry is File) {
          final ext = name.toLowerCase();
          final dotIndex = ext.lastIndexOf('.');
          if (dotIndex >= 0) {
            final extension = ext.substring(dotIndex);
            if (_mediaExtensions.contains(extension)) {
              filtered.add(entry);
              if (_videoExtensions.contains(extension)) videoCount++;
            }
          }
        }
      }

      // Sort: directories first (alphabetical), then files (alphabetical)
      filtered.sort((a, b) {
        if (a is Directory && b is! Directory) return -1;
        if (a is! Directory && b is Directory) return 1;
        return a.path.split('/').last.toLowerCase().compareTo(
              b.path.split('/').last.toLowerCase(),
            );
      });

      setState(() {
        _currentDir = dir;
        _entries = filtered;
        _videoFileCount = videoCount;
      });
    } catch (e) {
      debugPrint('Error listing directory: $e');
      setState(() {
        _entries = [];
        _videoFileCount = 0;
      });
    }
  }

  void _navigateTo(Directory dir) {
    _navigationStack.add(_currentDir);
    _loadDirectory(dir);
  }

  bool _navigateBack() {
    if (_navigationStack.isNotEmpty) {
      final prev = _navigationStack.removeLast();
      _loadDirectory(prev);
      return true;
    }
    return false;
  }

  void _openMediaFile(File file) {
    final player = context.read<PlayerProvider>();
    final playlist = context.read<PlaylistProvider>();
    final name = file.path.split('/').last;

    playlist.addFile(file.path, name);
    player.openFile(file.path);

    Navigator.of(context).pop(); // Return to player
  }

  void _addAllVideosToPlaylist() {
    final playlist = context.read<PlaylistProvider>();
    final player = context.read<PlayerProvider>();
    final videoFiles = _entries.whereType<File>().toList();
    bool first = true;

    for (final file in videoFiles) {
      final name = file.path.split('/').last;
      playlist.addFile(file.path, name);
      if (first) {
        player.openFile(file.path);
        first = false;
      }
    }

    if (videoFiles.isNotEmpty) {
      Navigator.of(context).pop();
    }
  }

  String _formatFileSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }

  IconData _getFileIcon(String path) {
    final ext = path.toLowerCase();
    final dotIndex = ext.lastIndexOf('.');
    if (dotIndex < 0) return Icons.insert_drive_file;
    final extension = ext.substring(dotIndex);
    if (_videoExtensions.contains(extension)) return Icons.movie;
    if (_audioExtensions.contains(extension)) return Icons.music_note;
    return Icons.insert_drive_file;
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _navigationStack.isEmpty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _navigateBack();
      },
      child: Scaffold(
        backgroundColor: const Color(0xFF121212),
        appBar: _buildAppBar(),
        body: _buildBody(),
      ),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    final folderName = _currentDir.path.split('/').last;
    final showBackArrow = _navigationStack.isNotEmpty;

    return AppBar(
      backgroundColor: const Color(0xFF1E1E1E),
      leading: showBackArrow
          ? IconButton(
              icon: const Icon(Icons.arrow_back),
              onPressed: _navigateBack,
            )
          : IconButton(
              icon: const Icon(Icons.close),
              onPressed: () => Navigator.of(context).pop(),
            ),
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            showBackArrow ? folderName : 'Browse Files',
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
          ),
          if (_hasPermission && !_checkingPermission)
            Text(
              '${_entries.length} items • $_videoFileCount videos',
              style: TextStyle(fontSize: 12, color: Colors.grey[400]),
            ),
        ],
      ),
      actions: [
        if (_hasPermission && _videoFileCount > 0)
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert),
            color: const Color(0xFF2A2A2A),
            onSelected: (value) {
              if (value == 'play_all') _addAllVideosToPlaylist();
            },
            itemBuilder: (_) => [
              const PopupMenuItem(
                value: 'play_all',
                child: Row(
                  children: [
                    Icon(Icons.playlist_play, color: Colors.white70, size: 20),
                    SizedBox(width: 12),
                    Text('Play all videos',
                        style: TextStyle(color: Colors.white)),
                  ],
                ),
              ),
            ],
          ),
      ],
    );
  }

  Widget _buildBody() {
    if (_checkingPermission) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: AppColors.primaryRed),
            SizedBox(height: 16),
            Text('Checking storage permission...',
                style: TextStyle(color: Colors.white70)),
          ],
        ),
      );
    }

    if (!_hasPermission) {
      return _buildPermissionRequest();
    }

    if (_navigationStack.isEmpty) {
      return _buildQuickAccessView();
    }

    return _buildDirectoryListing();
  }

  Widget _buildPermissionRequest() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 100,
              height: 100,
              decoration: BoxDecoration(
                color: AppColors.primaryRed.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(50),
              ),
              child: Icon(
                Icons.folder_off,
                size: 48,
                color: AppColors.primaryRed.withValues(alpha: 0.7),
              ),
            ),
            const SizedBox(height: 24),
            const Text(
              'Storage Access Required',
              style: TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              _permissionDeniedPermanently
                  ? 'Permission was permanently denied.\nPlease enable storage access in app settings.'
                  : 'To browse and play your video files,\nthis app needs access to your storage.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey[400], fontSize: 14),
            ),
            const SizedBox(height: 32),
            ElevatedButton.icon(
              onPressed: _permissionDeniedPermanently
                  ? () => openAppSettings()
                  : _checkAndRequestPermission,
              icon: Icon(
                  _permissionDeniedPermanently ? Icons.settings : Icons.folder),
              label: Text(_permissionDeniedPermanently
                  ? 'Open Settings'
                  : 'Grant Permission'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryRed,
                foregroundColor: Colors.white,
                padding:
                    const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickAccessView() {
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 8),
      children: [
        // Quick-access folders
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Text(
            'QUICK ACCESS',
            style: TextStyle(
              color: Colors.grey[500],
              fontSize: 12,
              fontWeight: FontWeight.w600,
              letterSpacing: 1.2,
            ),
          ),
        ),
        ..._quickFolders.map(_buildQuickFolderTile),

        const Divider(color: Colors.white12, height: 32),

        // Current directory files
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Text(
            'INTERNAL STORAGE',
            style: TextStyle(
              color: Colors.grey[500],
              fontSize: 12,
              fontWeight: FontWeight.w600,
              letterSpacing: 1.2,
            ),
          ),
        ),
        ..._entries.map(_buildEntryTile),

        if (_entries.isEmpty)
          Padding(
            padding: const EdgeInsets.all(32),
            child: Center(
              child: Text(
                'No media files found',
                style: TextStyle(color: Colors.grey[600], fontSize: 14),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildQuickFolderTile(_QuickFolder folder) {
    final dir = Directory(folder.path);
    final exists = dir.existsSync();

    return ListTile(
      leading: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: exists
              ? AppColors.primaryRed.withValues(alpha: 0.15)
              : Colors.grey.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(
          folder.icon,
          color: exists ? AppColors.primaryRed : Colors.grey[600],
          size: 22,
        ),
      ),
      title: Text(
        folder.name,
        style: TextStyle(
          color: exists ? Colors.white : Colors.grey[600],
          fontWeight: FontWeight.w500,
        ),
      ),
      subtitle: Text(
        folder.path.replaceFirst('/storage/emulated/0', 'Internal Storage'),
        style: TextStyle(color: Colors.grey[500], fontSize: 12),
      ),
      trailing: exists
          ? const Icon(Icons.chevron_right, color: Colors.white30)
          : null,
      enabled: exists,
      onTap: exists ? () => _navigateTo(dir) : null,
    );
  }

  Widget _buildDirectoryListing() {
    if (_entries.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.folder_open, size: 64, color: Colors.grey[700]),
            const SizedBox(height: 16),
            Text(
              'No media files in this folder',
              style: TextStyle(color: Colors.grey[500], fontSize: 16),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      itemCount: _entries.length,
      padding: const EdgeInsets.symmetric(vertical: 4),
      itemBuilder: (context, index) => _buildEntryTile(_entries[index]),
    );
  }

  Widget _buildEntryTile(FileSystemEntity entity) {
    final name = entity.path.split('/').last;

    if (entity is Directory) {
      return _buildFolderTile(entity, name);
    } else if (entity is File) {
      return _buildFileTile(entity, name);
    }
    return const SizedBox.shrink();
  }

  Widget _buildFolderTile(Directory dir, String name) {
    // Count video files in this folder (non-recursive, fast)
    int count = 0;
    try {
      count = dir.listSync().whereType<File>().where((f) {
        final ext = f.path.toLowerCase();
        final di = ext.lastIndexOf('.');
        return di >= 0 && _mediaExtensions.contains(ext.substring(di));
      }).length;
    } catch (_) {}

    return ListTile(
      leading: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: Colors.amber.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(10),
        ),
        child: const Icon(Icons.folder, color: Colors.amber, size: 24),
      ),
      title: Text(
        name,
        style:
            const TextStyle(color: Colors.white, fontWeight: FontWeight.w500),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: count > 0
          ? Text('$count media files',
              style: TextStyle(color: Colors.grey[500], fontSize: 12))
          : null,
      trailing: const Icon(Icons.chevron_right, color: Colors.white30),
      onTap: () => _navigateTo(dir),
    );
  }

  Widget _buildFileTile(File file, String name) {
    final stat = file.statSync();
    final size = _formatFileSize(stat.size);
    final icon = _getFileIcon(file.path);
    final isVideo = _videoExtensions.contains(
      name.toLowerCase().substring(name.lastIndexOf('.')),
    );

    return ListTile(
      leading: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: isVideo
              ? AppColors.primaryRed.withValues(alpha: 0.15)
              : Colors.blue.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(
          icon,
          color: isVideo ? AppColors.primaryRed : Colors.blue,
          size: 22,
        ),
      ),
      title: Text(
        name,
        style: const TextStyle(color: Colors.white),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(
        size,
        style: TextStyle(color: Colors.grey[500], fontSize: 12),
      ),
      onTap: () => _openMediaFile(file),
      onLongPress: () => _showFileOptions(file, name),
    );
  }

  void _showFileOptions(File file, String name) {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1E1E1E),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Text(
                name,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                  fontSize: 16,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const Divider(color: Colors.white12),
            ListTile(
              leading: const Icon(Icons.play_arrow, color: Colors.white70),
              title: const Text('Play', style: TextStyle(color: Colors.white)),
              onTap: () {
                Navigator.pop(context); // Close bottom sheet
                _openMediaFile(file);
              },
            ),
            ListTile(
              leading: const Icon(Icons.playlist_add, color: Colors.white70),
              title: const Text('Add to Playlist',
                  style: TextStyle(color: Colors.white)),
              onTap: () {
                Navigator.pop(context);
                context.read<PlaylistProvider>().addFile(file.path, name);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Added to playlist'),
                    backgroundColor: AppColors.success,
                    duration: Duration(seconds: 1),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickFolder {
  final String name;
  final String path;
  final IconData icon;
  const _QuickFolder(this.name, this.path, this.icon);
}
