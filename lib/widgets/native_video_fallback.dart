import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_vlc_player/flutter_vlc_player.dart';
import 'package:path_provider/path_provider.dart';

/// VLC-based fallback player for Android.
/// Used when media_kit's software decode produces a black screen for
/// HEVC 10-bit content. VLC uses its own FFmpeg decoder + SurfaceView,
/// bypassing both MediaCodec and ImageReader limitations.
class NativeVideoFallback extends StatefulWidget {
  final String filePath;
  final Duration startPosition;
  final VoidCallback onClose;

  const NativeVideoFallback({
    super.key,
    required this.filePath,
    this.startPosition = Duration.zero,
    required this.onClose,
  });

  @override
  State<NativeVideoFallback> createState() => _NativeVideoFallbackState();
}

class _NativeVideoFallbackState extends State<NativeVideoFallback> {
  VlcPlayerController? _controller;
  bool _initialized = false;
  bool _showControls = true;
  bool _isPlaying = false;
  bool _hasError = false;
  Timer? _hideTimer;
  double _playbackSpeed = 1.0;
  Map<int, String> _audioTracks = {};
  Map<int, String> _subtitleTracks = {};
  int _currentAudioTrack = -1;
  int _currentSubtitleTrack = -1;

  @override
  void initState() {
    super.initState();
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    _initPlayer();
  }

  Future<void> _initPlayer() async {
    try {
      final uri = widget.filePath;
      if (uri.startsWith('http://') || uri.startsWith('https://')) {
        _controller = VlcPlayerController.network(
          uri,
          autoPlay: true,
          hwAcc: HwAcc.auto,
          options: VlcPlayerOptions(),
        );
      } else {
        _controller = VlcPlayerController.file(
          File(uri),
          autoPlay: true,
          hwAcc: HwAcc.auto,
          options: VlcPlayerOptions(),
        );
      }

      _controller!.addOnInitListener(() async {
        if (widget.startPosition > Duration.zero) {
          await _controller!.seekTo(widget.startPosition);
        }
        await _loadTracks();
        if (mounted) {
          setState(() {
            _initialized = true;
            _isPlaying = true;
          });
          _scheduleHideControls();
        }
      });

      _controller!.addListener(_onControllerUpdate);
    } catch (e) {
      debugPrint('VLC fallback player failed: $e');
      if (mounted) {
        setState(() => _hasError = true);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Cannot play this file: $e')),
        );
      }
    }
  }

  Future<void> _loadTracks() async {
    try {
      final ctrl = _controller;
      if (ctrl == null) return;
      _audioTracks = await ctrl.getAudioTracks();
      _subtitleTracks = await ctrl.getSpuTracks();
      debugPrint('VLC audio tracks: $_audioTracks');
      debugPrint('VLC subtitle tracks: $_subtitleTracks');
    } catch (e) {
      debugPrint('Failed to load VLC tracks: $e');
    }
  }

  void _onControllerUpdate() {
    if (!mounted) return;
    final ctrl = _controller;
    if (ctrl == null) return;
    final playing = ctrl.value.isPlaying;
    if (playing != _isPlaying) {
      setState(() => _isPlaying = playing);
    }
  }

  void _scheduleHideControls() {
    _hideTimer?.cancel();
    _hideTimer = Timer(const Duration(seconds: 4), () {
      if (mounted && _isPlaying) {
        setState(() => _showControls = false);
      }
    });
  }

  void _toggleControls() {
    setState(() => _showControls = !_showControls);
    if (_showControls) _scheduleHideControls();
  }

  @override
  void dispose() {
    _hideTimer?.cancel();
    _controller?.removeListener(_onControllerUpdate);
    _controller?.dispose();
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  String _formatDuration(Duration d) {
    final hours = d.inHours;
    final minutes = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    if (hours > 0) return '$hours:$minutes:$seconds';
    return '$minutes:$seconds';
  }

  Future<void> _takeScreenshot() async {
    final ctrl = _controller;
    if (ctrl == null) return;
    try {
      final snapshot = await ctrl.takeSnapshot();
      if (snapshot == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Screenshot not available')),
          );
        }
        return;
      }
      final dir = await getExternalStorageDirectory();
      if (dir == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Cannot access storage')),
          );
        }
        return;
      }
      final file = File(
          '${dir.path}/VLC_snapshot_${DateTime.now().millisecondsSinceEpoch}.png');
      await file.writeAsBytes(snapshot);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Screenshot saved: ${file.path}')),
        );
      }
    } catch (e) {
      debugPrint('Screenshot failed: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Screenshot failed: $e')),
        );
      }
    }
  }

  void _showSpeedSelector() {
    const speeds = [0.5, 0.75, 1.0, 1.25, 1.5, 2.0];
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.grey[900],
      builder: (ctx) => ListView(
        shrinkWrap: true,
        children: speeds.map((s) {
          final isCurrent = (s - _playbackSpeed).abs() < 0.01;
          return ListTile(
            title: Text(
              '${s}x',
              style: TextStyle(
                color: isCurrent ? Colors.orange : Colors.white,
                fontWeight: isCurrent ? FontWeight.bold : FontWeight.normal,
              ),
            ),
            trailing: isCurrent
                ? const Icon(Icons.check, color: Colors.orange)
                : null,
            onTap: () {
              _controller?.setPlaybackSpeed(s);
              setState(() => _playbackSpeed = s);
              Navigator.pop(ctx);
            },
          );
        }).toList(),
      ),
    );
  }

  void _showAudioTrackSelector() {
    if (_audioTracks.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No audio tracks available')),
      );
      return;
    }
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.grey[900],
      builder: (ctx) => ListView(
        shrinkWrap: true,
        children: _audioTracks.entries.map((e) {
          final isCurrent = e.key == _currentAudioTrack;
          return ListTile(
            title: Text(
              e.value.isNotEmpty ? e.value : 'Track ${e.key}',
              style: TextStyle(
                color: isCurrent ? Colors.orange : Colors.white,
              ),
            ),
            trailing: isCurrent
                ? const Icon(Icons.check, color: Colors.orange)
                : null,
            onTap: () {
              _controller?.setAudioTrack(e.key);
              setState(() => _currentAudioTrack = e.key);
              Navigator.pop(ctx);
            },
          );
        }).toList(),
      ),
    );
  }

  void _showSubtitleTrackSelector() {
    if (_subtitleTracks.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No subtitle tracks available')),
      );
      return;
    }
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.grey[900],
      builder: (ctx) => ListView(
        shrinkWrap: true,
        children: [
          ListTile(
            title: Text(
              'Disable',
              style: TextStyle(
                color:
                    _currentSubtitleTrack == -1 ? Colors.orange : Colors.white,
              ),
            ),
            trailing: _currentSubtitleTrack == -1
                ? const Icon(Icons.check, color: Colors.orange)
                : null,
            onTap: () {
              _controller?.setSpuTrack(-1);
              setState(() => _currentSubtitleTrack = -1);
              Navigator.pop(ctx);
            },
          ),
          ..._subtitleTracks.entries.map((e) {
            final isCurrent = e.key == _currentSubtitleTrack;
            return ListTile(
              title: Text(
                e.value.isNotEmpty ? e.value : 'Track ${e.key}',
                style: TextStyle(
                  color: isCurrent ? Colors.orange : Colors.white,
                ),
              ),
              trailing: isCurrent
                  ? const Icon(Icons.check, color: Colors.orange)
                  : null,
              onTap: () {
                _controller?.setSpuTrack(e.key);
                setState(() => _currentSubtitleTrack = e.key);
                Navigator.pop(ctx);
              },
            );
          }),
        ],
      ),
    );
  }

  void _showMediaInfo() {
    final ctrl = _controller;
    if (ctrl == null) return;
    final v = ctrl.value;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.grey[900],
        title: const Text('Media Info', style: TextStyle(color: Colors.white)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _infoRow('File', widget.filePath.split('/').last),
            _infoRow('Duration', _formatDuration(v.duration)),
            if (v.size.width > 0 && v.size.height > 0)
              _infoRow(
                  'Size', '${v.size.width.toInt()} x ${v.size.height.toInt()}'),
            _infoRow('Audio tracks', '${_audioTracks.length}'),
            _infoRow('Subtitle tracks', '${_subtitleTracks.length}'),
            _infoRow('Speed', '${_playbackSpeed}x'),
            _infoRow('Player', 'VLC (libVLC)'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close', style: TextStyle(color: Colors.orange)),
          ),
        ],
      ),
    );
  }

  Widget _infoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(label,
                style: const TextStyle(color: Colors.white54, fontSize: 13)),
          ),
          Expanded(
            child: Text(value,
                style: const TextStyle(color: Colors.white, fontSize: 13)),
          ),
        ],
      ),
    );
  }

  void _showMoreMenu() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.grey[900],
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.speed, color: Colors.white70),
              title: Text('Speed (${_playbackSpeed}x)',
                  style: const TextStyle(color: Colors.white)),
              onTap: () {
                Navigator.pop(ctx);
                _showSpeedSelector();
              },
            ),
            ListTile(
              leading: const Icon(Icons.audiotrack, color: Colors.white70),
              title: Text('Audio Track (${_audioTracks.length})',
                  style: const TextStyle(color: Colors.white)),
              onTap: () {
                Navigator.pop(ctx);
                _showAudioTrackSelector();
              },
            ),
            ListTile(
              leading: const Icon(Icons.subtitles, color: Colors.white70),
              title: Text('Subtitles (${_subtitleTracks.length})',
                  style: const TextStyle(color: Colors.white)),
              onTap: () {
                Navigator.pop(ctx);
                _showSubtitleTrackSelector();
              },
            ),
            ListTile(
              leading: const Icon(Icons.camera_alt, color: Colors.white70),
              title: const Text('Screenshot',
                  style: TextStyle(color: Colors.white)),
              onTap: () {
                Navigator.pop(ctx);
                _takeScreenshot();
              },
            ),
            ListTile(
              leading: const Icon(Icons.info_outline, color: Colors.white70),
              title: const Text('Media Info',
                  style: TextStyle(color: Colors.white)),
              onTap: () {
                Navigator.pop(ctx);
                _showMediaInfo();
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = _controller;
    return Scaffold(
      backgroundColor: Colors.black,
      body: GestureDetector(
        onTap: _toggleControls,
        onDoubleTap: () {
          if (MediaQuery.of(context).orientation == Orientation.landscape) {
            SystemChrome.setPreferredOrientations([
              DeviceOrientation.portraitUp,
            ]);
          } else {
            SystemChrome.setPreferredOrientations([
              DeviceOrientation.landscapeLeft,
              DeviceOrientation.landscapeRight,
            ]);
          }
        },
        child: Stack(
          fit: StackFit.expand,
          children: [
            // VLC Video
            if (ctrl != null && !_hasError)
              Center(
                child: VlcPlayer(
                  controller: ctrl,
                  aspectRatio:
                      (ctrl.value.size.width > 0 && ctrl.value.size.height > 0)
                          ? ctrl.value.size.width / ctrl.value.size.height
                          : 16 / 9,
                  placeholder: const Center(
                    child: CircularProgressIndicator(color: Colors.orange),
                  ),
                ),
              ),
            if (_hasError)
              const Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.error_outline, color: Colors.red, size: 48),
                    SizedBox(height: 12),
                    Text(
                      'Failed to load video',
                      style: TextStyle(color: Colors.white70, fontSize: 16),
                    ),
                  ],
                ),
              ),
            if (!_initialized && !_hasError)
              const Center(
                child: CircularProgressIndicator(color: Colors.orange),
              ),

            // Controls overlay
            if (_showControls && _initialized && ctrl != null)
              _buildControls(ctrl),
          ],
        ),
      ),
    );
  }

  Widget _buildControls(VlcPlayerController ctrl) {
    return Container(
      color: Colors.black38,
      child: SafeArea(
        child: Column(
          children: [
            // Top bar
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_back, color: Colors.white),
                    onPressed: widget.onClose,
                  ),
                  Expanded(
                    child: Text(
                      widget.filePath.split('/').last,
                      style: const TextStyle(color: Colors.white, fontSize: 14),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  // Badge showing this is VLC player
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.orange.withValues(alpha: 0.8),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: const Text(
                      'VLC Player',
                      style: TextStyle(color: Colors.white, fontSize: 10),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.more_vert, color: Colors.white),
                    onPressed: _showMoreMenu,
                  ),
                ],
              ),
            ),

            const Spacer(),

            // Bottom controls
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  // Progress bar
                  ValueListenableBuilder<VlcPlayerValue>(
                    valueListenable: ctrl,
                    builder: (context, value, child) {
                      final position = value.position;
                      final duration = value.duration;
                      return Column(
                        children: [
                          SliderTheme(
                            data: SliderTheme.of(context).copyWith(
                              trackHeight: 3,
                              thumbShape: const RoundSliderThumbShape(
                                  enabledThumbRadius: 6),
                              activeTrackColor: Colors.orange,
                              inactiveTrackColor: Colors.white24,
                              thumbColor: Colors.orange,
                            ),
                            child: Slider(
                              value: duration.inMilliseconds > 0
                                  ? (position.inMilliseconds /
                                          duration.inMilliseconds)
                                      .clamp(0.0, 1.0)
                                  : 0,
                              onChanged: (v) {
                                ctrl.seekTo(Duration(
                                  milliseconds:
                                      (v * duration.inMilliseconds).toInt(),
                                ));
                              },
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  _formatDuration(position),
                                  style: const TextStyle(
                                      color: Colors.white70, fontSize: 12),
                                ),
                                Text(
                                  _formatDuration(duration),
                                  style: const TextStyle(
                                      color: Colors.white70, fontSize: 12),
                                ),
                              ],
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 8),
                  // Play controls
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.replay_10,
                            color: Colors.white, size: 32),
                        onPressed: () async {
                          final pos = ctrl.value.position;
                          await ctrl.seekTo(pos - const Duration(seconds: 10));
                        },
                      ),
                      const SizedBox(width: 24),
                      Container(
                        decoration: const BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                        ),
                        child: IconButton(
                          icon: Icon(
                            _isPlaying ? Icons.pause : Icons.play_arrow,
                            color: Colors.black,
                            size: 40,
                          ),
                          onPressed: () async {
                            _isPlaying ? await ctrl.pause() : await ctrl.play();
                            _scheduleHideControls();
                          },
                        ),
                      ),
                      const SizedBox(width: 24),
                      IconButton(
                        icon: const Icon(Icons.forward_10,
                            color: Colors.white, size: 32),
                        onPressed: () async {
                          final pos = ctrl.value.position;
                          await ctrl.seekTo(pos + const Duration(seconds: 10));
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
