import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:path_provider/path_provider.dart';
import 'package:window_manager/window_manager.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/video_preset.dart';
import '../models/video_chapter.dart';
import '../services/lut_service.dart';

class PlayerProvider extends ChangeNotifier {
  late final Player _player;
  late final VideoController _videoController;

  // Playback state
  bool _isPlaying = false;
  bool _isMuted = false;
  bool _isFullscreen = false;
  double _volume = 100.0;
  double _playbackSpeed = 1.0;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  Duration _buffered = Duration.zero;

  // Streaming state
  bool _isBuffering = false;
  bool _isLiveStream = false;
  String? _streamError;
  int _reconnectAttempts = 0;
  static const int _maxReconnectAttempts = 3;

  // Video info
  int? _videoWidth;
  int? _videoHeight;
  double? _aspectRatio;
  double? _fps;
  int? _videoBitrate;
  String? _videoCodec;
  int? _audioBitrate;
  String? _audioCodec;
  int? _sampleRate;
  int? _audioChannels;

  // Loop A-B
  Duration? _loopA;
  Duration? _loopB;
  bool _isLooping = false;
  Timer? _loopTimer;

  // Current media
  String? _currentMediaUri;
  String? _currentMediaName;

  // Tracks
  List<AudioTrack> _audioTracks = [];
  List<SubtitleTrack> _subtitleTracks = [];
  int _currentAudioTrackIndex = 0;
  int _currentSubtitleTrackIndex = -1;

  // Video filters
  double _brightness = 0.0;
  double _contrast = 1.0;
  double _saturation = 1.0;
  double _hue = 0.0;
  double _gamma = 1.0;

  // Video presets
  String? _currentPresetName;
  List<VideoPreset> _customPresets = [];
  static const String _customPresetsKey = 'custom_video_presets';

  // A/V Sync
  Duration _audioDelay = Duration.zero;
  Duration _subtitleDelay = Duration.zero;

  // Subscriptions
  final List<StreamSubscription> _subscriptions = [];

  // Throttle timer for high-frequency updates (position, buffer)
  Timer? _notifyThrottleTimer;
  bool _notifyScheduled = false;

  // Cached SharedPreferences to avoid repeated getInstance() calls
  SharedPreferences? _prefsCache;

  // Guard against overlapping media opens
  bool _isOpeningMedia = false;

  // Always on top
  bool _isAlwaysOnTop = false;

  // Subtitle visibility toggle
  bool _subtitlesVisible = true;
  int _savedSubtitleTrackIndex = -1;

  // Dual subtitles
  int _secondarySubtitleTrackIndex = -1;
  String? _secondarySubtitlePath;

  // Burst screenshots
  bool _isTakingBurstScreenshots = false;

  // LUT support
  String? _currentLutPath;
  String? _currentLutName;
  String? _lutError;
  bool _applyingLut = false;

  // Audio filter support
  bool _applyingAudioFilter = false;
  String? _audioFilterError;

  // Video chapters
  List<VideoChapter> _chapters = [];

  // Android single-retry software fallback
  bool _androidSoftwareRetryDone = false;
  bool _androidFallbackInProgress = false;
  String? _androidCurrentMediaUri;
  bool _androidCurrentMediaIsNetwork = false;
  bool _androidPlaylistRetryDone = false;

  // Native fallback player (for HEVC 10-bit black screen on Android)
  bool _nativeFallbackNeeded = false;

  // ==================== GETTERS ====================

  Player get player => _player;
  VideoController get videoController => _videoController;
  bool get isPlaying => _isPlaying;
  bool get isMuted => _isMuted;
  bool get isFullscreen => _isFullscreen;
  double get volume => _volume;
  double get playbackSpeed => _playbackSpeed;
  Duration get position => _position;
  Duration get duration => _duration;
  Duration get buffered => _buffered;
  bool get isBuffering => _isBuffering;
  bool get isLiveStream => _isLiveStream;
  String? get streamError => _streamError;
  int get reconnectAttempts => _reconnectAttempts;
  int? get videoWidth => _videoWidth;
  int? get videoHeight => _videoHeight;
  double? get aspectRatio => _aspectRatio;
  double? get fps => _fps;
  int? get videoBitrate => _videoBitrate;
  String? get videoCodec => _videoCodec;
  int? get audioBitrate => _audioBitrate;
  String? get audioCodec => _audioCodec;
  int? get sampleRate => _sampleRate;
  int? get audioChannels => _audioChannels;

  String? get currentMediaUri => _currentMediaUri;
  String? get currentMediaName => _currentMediaName;

  List<AudioTrack> get audioTracks => _audioTracks;
  List<SubtitleTrack> get subtitleTracks => _subtitleTracks;
  int get currentAudioTrackIndex => _currentAudioTrackIndex;
  int get currentSubtitleTrackIndex => _currentSubtitleTrackIndex;
  int get selectedAudioTrack => _currentAudioTrackIndex;
  int get selectedSubtitleTrack => _currentSubtitleTrackIndex;

  Duration? get loopA => _loopA;
  Duration? get loopB => _loopB;
  bool get isLooping => _isLooping;
  bool get hasLoopA => _loopA != null;
  bool get hasLoopB => _loopB != null;
  bool get hasFullLoop => _loopA != null && _loopB != null;

  /// Check if current media is a network stream
  bool get isNetworkStream =>
      _currentMediaUri != null &&
      (_currentMediaUri!.startsWith('http://') ||
          _currentMediaUri!.startsWith('https://') ||
          _currentMediaUri!.startsWith('rtsp://') ||
          _currentMediaUri!.startsWith('rtmp://'));

  AudioTrack? get currentAudioTrack {
    if (_currentAudioTrackIndex >= 0 &&
        _currentAudioTrackIndex < _audioTracks.length) {
      return _audioTracks[_currentAudioTrackIndex];
    }
    return null;
  }

  SubtitleTrack? get currentSubtitleTrack {
    if (_currentSubtitleTrackIndex >= 0 &&
        _currentSubtitleTrackIndex < _subtitleTracks.length) {
      return _subtitleTracks[_currentSubtitleTrackIndex];
    }
    return null;
  }

  double get brightness => _brightness;
  double get contrast => _contrast;
  double get saturation => _saturation;
  double get hue => _hue;
  double get gamma => _gamma;
  String? get currentPresetName => _currentPresetName;
  List<VideoPreset> get customPresets => _customPresets;

  Duration get audioDelay => _audioDelay;
  Duration get subtitleDelay => _subtitleDelay;
  bool get isAlwaysOnTop => _isAlwaysOnTop;
  bool get subtitlesVisible => _subtitlesVisible;

  // Dual subtitle getters
  int get secondarySubtitleTrackIndex => _secondarySubtitleTrackIndex;
  bool get hasDualSubtitles =>
      _secondarySubtitleTrackIndex >= 0 || _secondarySubtitlePath != null;
  String? get secondarySubtitlePath => _secondarySubtitlePath;

  // Burst screenshot getter
  bool get isTakingBurstScreenshots => _isTakingBurstScreenshots;

  // LUT getters
  String? get currentLutPath => _currentLutPath;
  String? get currentLutName => _currentLutName;
  bool get hasLutApplied => _currentLutPath != null;
  String? get lutError => _lutError;

  // Audio filter getters
  String? get audioFilterError => _audioFilterError;

  // Chapter getters
  List<VideoChapter> get chapters => _chapters;
  bool get hasChapters => _chapters.isNotEmpty;

  // Native fallback getters
  bool get nativeFallbackNeeded => _nativeFallbackNeeded;
  String? get androidCurrentMediaUri => _androidCurrentMediaUri;

  /// Dismiss the native fallback banner
  void dismissNativeFallback() {
    _nativeFallbackNeeded = false;
    notifyListeners();
  }

  /// Get the current chapter based on playback position
  VideoChapter? get currentChapter {
    if (_chapters.isEmpty) return null;
    for (int i = _chapters.length - 1; i >= 0; i--) {
      if (_position >= _chapters[i].start) {
        return _chapters[i];
      }
    }
    return _chapters.first;
  }

  // ==================== CONSTRUCTOR ====================

  PlayerProvider() {
    if (Platform.isAndroid || Platform.isIOS) {
      Future.microtask(() {
        _initPlayer();
        loadCustomPresets();
      });
    } else {
      _initPlayer();
      loadCustomPresets();
    }
  }

  void _initPlayer() {
    _player = Player(
      configuration: const PlayerConfiguration(
        libass: true,
        logLevel: MPVLogLevel.warn,
      ),
    );
    // On Android: use default config with hardware acceleration.
    // If hardware decode fails (HEVC codec error), we try software decode
    // (hwdec=no). If software decode produces black screen (10-bit content),
    // we offer VLC-based fallback player.
    if (Platform.isAndroid) {
      _videoController = VideoController(
        _player,
        configuration: const VideoControllerConfiguration(
          androidAttachSurfaceAfterVideoParameters: true,
          enableHardwareAcceleration: true,
        ),
      );
    } else {
      _videoController = VideoController(
        _player,
        configuration: const VideoControllerConfiguration(
          enableHardwareAcceleration: true,
        ),
      );
    }

    // Listen for MPV log messages
    _subscriptions.add(
      _player.stream.log.listen((log) {
        debugPrint('MPV [${log.prefix}/${log.level}] ${log.text}');
      }),
    );

    // On Android/iOS: do NOT override hwdec — media_kit sets auto-safe
    // internally with hwdec-codecs, gpu-context, and opengl-es.
    // Let auto-safe do its job; we only intervene on codec errors below.

    // Ensure audio filters are clean on startup
    // Enable subtitle style overrides and visibility
    // On Android/iOS: set cache directory so MPV can cache demuxed data
    Future.delayed(const Duration(milliseconds: 500), () async {
      final platform = _player.platform;
      if (platform is NativePlayer) {
        try {
          await platform.command(['af', 'clr', '']);
        } catch (_) {
          try {
            await platform.setProperty('af', '');
          } catch (_) {}
        }
        debugPrint('Audio filters cleared on init');
      }
      _setMpvProperty('sub-ass-override', 'force');
      _setMpvProperty('sub-visibility', 'yes');

      // Android/iOS: configure MPV cache using a writable directory
      if (Platform.isAndroid || Platform.isIOS) {
        try {
          final cacheDir = await getTemporaryDirectory();
          await _setMpvProperty('cache', 'yes');
          await _setMpvProperty('cache-secs', '30');
          await _setMpvProperty('demuxer-max-bytes', '50MiB');
          await _setMpvProperty('demuxer-max-back-bytes', '25MiB');
          await _setMpvProperty('demuxer-readahead-secs', '5');
          await _setMpvProperty('stream-buffer-size', '256KiB');
          debugPrint('MPV cache configured: ${cacheDir.path}');
        } catch (e) {
          debugPrint('Failed to configure MPV cache: $e');
        }
      }
    });

    _subscriptions.add(
      _player.stream.playing.listen((playing) {
        _isPlaying = playing;
        // Detect successful software fallback on Android
        if (playing && (Platform.isAndroid || Platform.isIOS)) {
          if (_androidSoftwareRetryDone && _androidFallbackInProgress) {
            debugPrint('>>> Android fallback: software decode succeeded!');
            _androidFallbackInProgress = false;
          }
        }
        notifyListeners();
      }),
    );

    // THROTTLED: Position updates fire at ~30fps – batch into one notify per 250ms
    _subscriptions.add(
      _player.stream.position.listen((position) {
        _position = position;
        _scheduleNotify();
      }),
    );

    // MERGED: Single duration listener handles both _duration and live-stream detection
    _subscriptions.add(
      _player.stream.duration.listen((duration) {
        _duration = duration;
        if (_currentMediaUri != null && isNetworkStream) {
          _isLiveStream = duration.inMilliseconds == 0 || duration.inHours > 24;
        } else {
          _isLiveStream = false;
        }
        notifyListeners();
      }),
    );

    // THROTTLED: Buffer updates are also high-frequency
    _subscriptions.add(
      _player.stream.buffer.listen((buffered) {
        _buffered = buffered;
        if (_isPlaying && _duration.inMilliseconds > 0) {
          final bufferAhead =
              buffered.inMilliseconds - _position.inMilliseconds;
          _isBuffering = bufferAhead < 500 && bufferAhead >= 0;
        } else {
          _isBuffering = false;
        }
        _scheduleNotify();
      }),
    );

    // Listen for errors
    _subscriptions.add(
      _player.stream.error.listen((error) async {
        if (error.isEmpty) return;
        debugPrint('Player error: $error');

        // If error is from an audio filter operation, capture separately
        if (_applyingAudioFilter ||
            error.contains('Audio filter') ||
            error.contains('af:') ||
            error.contains('audio filter')) {
          _audioFilterError = error;
          _applyingAudioFilter = false;
          debugPrint('Audio filter error (isolated): $error');
          notifyListeners();
          return;
        }

        // If error is from a LUT operation, capture it separately
        if (_applyingLut ||
            (error.contains('lut3d') ||
                error.contains('lavfi') ||
                error.contains('vf:'))) {
          _lutError = error;
          _applyingLut = false;
          _currentLutPath = null;
          _currentLutName = null;
          notifyListeners();
          return;
        }

        // --- Android/iOS: suppress codec errors, retry once with software decode ---
        if (Platform.isAndroid || Platform.isIOS) {
          // Suppress subtitle decoder errors (PGS not supported — normal)
          if (error.toLowerCase().contains('subtitle') ||
              error.toLowerCase().contains('hdmv_pgs')) {
            debugPrint('Subtitle error suppressed: $error');
            return;
          }

          // Suppress playlist/loading errors on Android.
          // media_kit internally creates a temp file and uses MPV's
          // "loadlist" command. On some devices the temp file creation
          // fails (PathNotFoundException / rename failure in
          // safe_local_storage). We catch it here and retry after a
          // short delay to let the filesystem settle.
          if (error.contains('Unable to load playlist') ||
              error.contains('Loading failed') ||
              error.contains('loadlist')) {
            debugPrint('Playlist/loading error on Android: $error');

            // During software fallback reopen — show friendly error
            if (_androidFallbackInProgress || _androidSoftwareRetryDone) {
              debugPrint('>>> Fallback reopen failed — showing friendly error');
              _streamError =
                  'This video format is not supported on your device.';
              _androidFallbackInProgress = false;
              notifyListeners();
              return;
            }

            // Not a fallback — likely first open. Stop, wait, then retry.
            final uri = _androidCurrentMediaUri;
            if (uri != null && !_androidPlaylistRetryDone) {
              _androidPlaylistRetryDone = true;
              debugPrint(
                  '>>> Playlist retry: stopping player, waiting 1s, then re-opening: $uri');
              try {
                await _player.stop();
                await Future.delayed(const Duration(seconds: 1));
                await _player.open(Media(uri), play: true);
                debugPrint('>>> Playlist retry: succeeded');
                return;
              } catch (e) {
                debugPrint('>>> Playlist retry also failed: $e');
              }
            }

            _streamError = 'Cannot open this file. Try restarting the app.';
            notifyListeners();
            return;
          }

          if (_isCodecError(error)) {
            debugPrint('>>> Codec error on Android: $error');

            // Try software decode first (hwdec=no). If that produces
            // a black screen (common with HEVC 10-bit), we'll offer the
            // VLC-based fallback player after a short delay.
            if (!_androidSoftwareRetryDone) {
              _androidSoftwareFallback();
              return;
            }

            // Software decode already tried — offer VLC fallback
            _nativeFallbackNeeded = true;
            _streamError = 'Hardware decode failed. Try the VLC player.';
            notifyListeners();
            return;
          }
        }

        // --- Desktop or non-codec errors: existing behavior ---
        _streamError = error;
        _isBuffering = false;
        notifyListeners();

        // Auto-retry for network streams
        if (isNetworkStream && _reconnectAttempts < _maxReconnectAttempts) {
          _attemptReconnect();
        }
      }),
    );

    _subscriptions.add(
      _player.stream.volume.listen((volume) {
        _volume = volume;
        notifyListeners();
      }),
    );

    _subscriptions.add(
      _player.stream.rate.listen((rate) {
        _playbackSpeed = rate;
        notifyListeners();
      }),
    );

    _subscriptions.add(
      _player.stream.width.listen((width) {
        _videoWidth = width;
        _scheduleNotify();
      }),
    );

    _subscriptions.add(
      _player.stream.height.listen((height) {
        _videoHeight = height;
        _scheduleNotify();
      }),
    );

    // FIX: Corrected listeners for AudioParams
    _subscriptions.add(
      _player.stream.audioParams.listen((params) {
        _sampleRate = params.sampleRate;
        _audioChannels = int.tryParse(params.channels.toString());
        _scheduleNotify();
      }),
    );

    _subscriptions.add(
      _player.stream.videoParams.listen((params) {
        if (params.w != null && params.h != null && params.h != 0) {
          _aspectRatio = params.w! / params.h!;
        }
        _scheduleNotify();
      }),
    );

    _subscriptions.add(
      _player.stream.tracks.listen((tracks) {
        _audioTracks = tracks.audio;
        _subtitleTracks = tracks.subtitle;
        notifyListeners();
      }),
    );

    _subscriptions.add(
      _player.stream.track.listen((track) {
        final audioTrack = track.audio;
        final subtitleTrack = track.subtitle;

        final indexAudio = _audioTracks.indexOf(audioTrack);
        if (indexAudio != -1) {
          _currentAudioTrackIndex = indexAudio;
        }

        final indexSubtitle = _subtitleTracks.indexOf(subtitleTrack);
        _currentSubtitleTrackIndex = indexSubtitle;

        notifyListeners();
      }),
    );
  }

  /// Batches rapid notifyListeners() calls into one per 250ms frame.
  void _scheduleNotify() {
    if (_notifyScheduled) return;
    _notifyScheduled = true;
    _notifyThrottleTimer?.cancel();
    _notifyThrottleTimer = Timer(const Duration(milliseconds: 100), () {
      _notifyScheduled = false;
      notifyListeners();
    });
  }

  /// Attempt to reconnect to a failed stream
  Future<void> _attemptReconnect() async {
    if (_currentMediaUri == null) return;
    _reconnectAttempts++;
    _streamError = null;
    _isBuffering = true;
    notifyListeners();

    await Future.delayed(Duration(seconds: _reconnectAttempts * 2));

    try {
      await _player.open(Media(_currentMediaUri!));
      _reconnectAttempts = 0;
      _streamError = null;
    } catch (e) {
      _streamError = 'Reconnect failed: $e';
      _isBuffering = false;
    }
    notifyListeners();
  }

  /// Manually retry a failed stream
  Future<void> retryStream() async {
    _reconnectAttempts = 0;
    _streamError = null;
    notifyListeners();
    if (_currentMediaUri != null) {
      await openFile(_currentMediaUri!);
    }
  }

  /// Clear the current stream error
  void clearStreamError() {
    _streamError = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _loopTimer?.cancel();
    _notifyThrottleTimer?.cancel();
    for (final subscription in _subscriptions) {
      subscription.cancel();
    }
    _player.dispose();
    super.dispose();
  }

  // ==================== PLAYBACK CONTROLS ====================

  /// Open a file or URL for playback
  /// Automatically detects if it's a local file or network stream
  Future<void> openFile(String path, {bool isInternalRetry = false}) async {
    // Guard: prevent overlapping open calls that thrash textures
    if (_isOpeningMedia) return;
    _isOpeningMedia = true;

    try {
      // Save position of the *previous* media before switching
      await saveCurrentPosition();

      // Stop current playback first to release decoder + texture memory
      await _player.stop();

      // Reset Android fallback state on new (non-retry) media open
      if ((Platform.isAndroid || Platform.isIOS) && !isInternalRetry) {
        _androidCurrentMediaUri = path;
        _androidCurrentMediaIsNetwork = false;
        _androidSoftwareRetryDone = false;
        _androidFallbackInProgress = false;
        _androidPlaylistRetryDone = false;
        _nativeFallbackNeeded = false;
        debugPrint('>>> Android: stored media URI = $path');
        // Clear any software fallback vf filter from previous file
        try {
          await _setMpvProperty('vf', '');
        } catch (_) {}
      }

      _currentMediaUri = path;
      _currentMediaName = _extractMediaName(path);
      _streamError = null;
      _reconnectAttempts = 0;
      _isBuffering = _isNetworkUrl(path);
      _isLiveStream = false;
      _videoCodec = null;
      _audioCodec = null;
      _fps = null;
      _videoBitrate = null;
      _audioBitrate = null;

      // Don't override hwdec — media_kit sets auto-safe internally
      // which handles HW→SW fallback seamlessly within open().

      debugPrint('Opening media: $path');
      debugPrint('Is network stream: ${_isNetworkUrl(path)}');

      await _player.open(Media(path));
      notifyListeners();

      // Update window title
      _updateWindowTitle();

      // Query codec info after a delay
      _queryMediaProperties();

      // Fetch video chapters
      _fetchChapters();

      // Auto-load matching subtitle files for local media
      if (!_isNetworkUrl(path)) {
        _autoLoadSubtitles(path);
      }
    } catch (e) {
      debugPrint('Error opening file: $e');
      rethrow;
    } finally {
      _isOpeningMedia = false;
    }
  }

  /// Open a network URL for playback
  Future<void> openUrl(String url,
      {String? title, bool isInternalRetry = false}) async {
    if (_isOpeningMedia) return;
    _isOpeningMedia = true;

    try {
      await saveCurrentPosition();
      await _player.stop();

      // Reset Android fallback state on new (non-retry) media open
      if ((Platform.isAndroid || Platform.isIOS) && !isInternalRetry) {
        _androidCurrentMediaUri = url;
        _androidCurrentMediaIsNetwork = true;
        _androidSoftwareRetryDone = false;
        _androidFallbackInProgress = false;
        _androidPlaylistRetryDone = false;
        debugPrint('>>> Android: stored media URL = $url');
        // Clear any software fallback vf filter from previous file
        try {
          await _setMpvProperty('vf', '');
        } catch (_) {}
      }

      _currentMediaUri = url;
      _currentMediaName = title ?? _extractMediaName(url);
      _videoCodec = null;
      _audioCodec = null;
      _fps = null;
      _videoBitrate = null;
      _audioBitrate = null;

      // Don't override hwdec — media_kit sets auto-safe internally.

      debugPrint('Opening URL: $url');

      await _player.open(Media(url));
      notifyListeners();

      _updateWindowTitle();
      _queryMediaProperties();

      // Fetch video chapters
      _fetchChapters();
    } catch (e) {
      debugPrint('Error opening URL: $e');
      rethrow;
    } finally {
      _isOpeningMedia = false;
    }
  }

  /// Alias for openUrl - opens a network stream
  Future<void> openNetworkStream(String url, {String? title}) async {
    await openUrl(url, title: title);
  }

  /// Check if a path is a network URL
  bool _isNetworkUrl(String path) {
    return path.startsWith('http://') ||
        path.startsWith('https://') ||
        path.startsWith('rtsp://') ||
        path.startsWith('rtmp://') ||
        path.startsWith('mms://');
  }

  /// Extract a readable name from path or URL
  String _extractMediaName(String path) {
    if (_isNetworkUrl(path)) {
      try {
        final uri = Uri.parse(path);
        // Try to get filename from path
        if (uri.pathSegments.isNotEmpty) {
          final lastSegment = uri.pathSegments.last;
          // If it looks like a filename, use it
          if (lastSegment.contains('.')) {
            return Uri.decodeComponent(lastSegment);
          }
        }
        // Fall back to host name
        return uri.host;
      } catch (_) {
        return 'Network Stream';
      }
    } else {
      // Local file - get filename
      return path.split(Platform.pathSeparator).last;
    }
  }

  void _updateWindowTitle() {
    if (!Platform.isWindows && !Platform.isLinux && !Platform.isMacOS) return;
    final name = _currentMediaName ?? 'No Media';
    try {
      windowManager.setTitle('$name — Advanced Video Player');
    } catch (_) {}
  }

  /// Check if an error string is a codec/decoding error.
  bool _isCodecError(String error) {
    final e = error.toLowerCase();
    return e.contains('could not open codec') ||
        e.contains('could not open decoder') ||
        e.contains('mediacodec') ||
        e.contains('failed to start') ||
        e.contains('surface') ||
        e.contains('native_window are null');
  }

  /// Reopen current media for Android software decode fallback.
  Future<void> _androidReopenForSoftwareDecode() async {
    final uri = _androidCurrentMediaUri;
    debugPrint('>>> Android reopen: URI = $uri');

    if (uri == null || uri.isEmpty) {
      debugPrint('>>> Android reopen: NO URI stored — cannot retry');
      _streamError = 'Cannot retry playback — file path not available.';
      notifyListeners();
      return;
    }

    // Verify this is a real file path, not a media_kit internal reference
    if (!uri.contains('/storage/') &&
        !uri.startsWith('http') &&
        !uri.startsWith('/') &&
        !uri.startsWith('content://')) {
      debugPrint(
          '>>> Android reopen: URI looks like internal reference, not real path: $uri');
      _streamError = 'Cannot play this video format on your device.';
      notifyListeners();
      return;
    }

    if (_androidCurrentMediaIsNetwork) {
      await openUrl(uri, isInternalRetry: true);
    } else {
      await openFile(uri, isInternalRetry: true);
    }
  }

  /// Android software decode fallback: switches MPV to hwdec=no (pure
  /// software decode). If the video plays but shows a black screen
  /// (common with HEVC 10-bit on ImageReader), we offer VLC fallback.
  Future<void> _androidSoftwareFallback() async {
    if (_androidSoftwareRetryDone || _androidFallbackInProgress) return;
    _androidSoftwareRetryDone = true;
    _androidFallbackInProgress = true;

    debugPrint('>>> Android: switching to software decode (hwdec=no)');

    try {
      final platform = _player.platform;
      if (platform is NativePlayer) {
        await platform.setProperty('hwdec', 'no');
      }
      debugPrint('>>> Android: hwdec set to no');

      // Try seeking to force a re-decode with software
      final pos = _player.state.position;
      if (pos.inSeconds > 0) {
        await _player.seek(pos);
        debugPrint('>>> Android: seeked to $pos for software re-decode');
      } else {
        // Can't seek at position 0 — reopen the file entirely
        await _androidReopenForSoftwareDecode();
      }

      _androidFallbackInProgress = false;

      // Schedule black-screen detection: if software decode "works" but
      // ImageReader can't display 10-bit frames → offer VLC fallback
      _scheduleNativeFallbackCheck();
    } catch (e) {
      debugPrint('>>> Android: software fallback failed: $e');
      _androidFallbackInProgress = false;

      // Software decode failed entirely — offer VLC fallback
      _nativeFallbackNeeded = true;
      _streamError = 'Playback failed. Try the VLC player.';
      notifyListeners();
    }
  }

  /// Schedule a check for black screen after software decode "succeeds".
  /// If audio plays but video is black (HEVC 10-bit on ImageReader),
  /// offer VLC-based fallback player after 3 seconds.
  void _scheduleNativeFallbackCheck() {
    Future.delayed(const Duration(seconds: 3), () {
      if (!_player.state.playing) return;

      final hasVideo = (_player.state.width ?? 0) > 0;
      if (hasVideo && _androidSoftwareRetryDone) {
        debugPrint(
            '>>> Android: software decode playing — suggesting native fallback');
        _nativeFallbackNeeded = true;
        notifyListeners();
      }
    });
  }

  void playPause() {
    _player.playOrPause();
  }

  void play() {
    _player.play();
  }

  void pause() {
    _player.pause();
  }

  void stop() {
    _player.stop();
  }

  Future<void> seekTo(Duration position) async {
    await _player.seek(position);
  }

  Future<void> seek(Duration position) async {
    await seekTo(position);
  }

  Future<void> seekRelative(Duration offset) async {
    final newPosition = _position + offset;
    final clampedPosition = Duration(
      milliseconds: newPosition.inMilliseconds.clamp(
        0,
        _duration.inMilliseconds,
      ),
    );
    await _player.seek(clampedPosition);
  }

  void setVolume(double volume) {
    _volume = volume.clamp(0.0, 100.0);
    _player.setVolume(_volume);
    if (_volume > 0) _isMuted = false;
    notifyListeners();
  }

  void toggleMute() {
    _isMuted = !_isMuted;
    _player.setVolume(_isMuted ? 0 : _volume);
    notifyListeners();
  }

  void setPlaybackSpeed(double speed) {
    _playbackSpeed = speed;
    _player.setRate(speed);
    notifyListeners();
  }

  Future<void> setFullscreen(bool fullscreen) async {
    _isFullscreen = fullscreen;
    if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
      try {
        await windowManager.setFullScreen(fullscreen);
        // After exiting fullscreen, re-assert hidden title bar style
        // to prevent the native frame from reappearing
        if (!fullscreen) {
          await Future.delayed(const Duration(milliseconds: 100));
          await windowManager.setTitleBarStyle(TitleBarStyle.hidden);
        }
      } catch (e) {
        debugPrint('Error setting fullscreen: $e');
      }
    } else if (Platform.isAndroid || Platform.isIOS) {
      // Mobile: use immersive mode for fullscreen
      if (fullscreen) {
        await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
        await SystemChrome.setPreferredOrientations([
          DeviceOrientation.landscapeLeft,
          DeviceOrientation.landscapeRight,
        ]);
      } else {
        await SystemChrome.setEnabledSystemUIMode(
          SystemUiMode.edgeToEdge,
          overlays: SystemUiOverlay.values,
        );
        await SystemChrome.setPreferredOrientations([
          DeviceOrientation.portraitUp,
          DeviceOrientation.landscapeLeft,
          DeviceOrientation.landscapeRight,
        ]);
      }
    }
    notifyListeners();
  }

  void setAspectRatio(double? ratio) {
    _aspectRatio = ratio;
    notifyListeners();
  }

  // ==================== TRACK SELECTION ====================

  Future<void> setAudioTrack(int index) async {
    if (index >= 0 && index < _audioTracks.length) {
      await _player.setAudioTrack(_audioTracks[index]);
      _currentAudioTrackIndex = index;
      notifyListeners();
    }
  }

  Future<void> setSubtitleTrack(int index) async {
    if (index == -1) {
      await _player.setSubtitleTrack(SubtitleTrack.no());
      _currentSubtitleTrackIndex = -1;
    } else if (index >= 0 && index < _subtitleTracks.length) {
      await _player.setSubtitleTrack(_subtitleTracks[index]);
      _currentSubtitleTrackIndex = index;
    }
    notifyListeners();
  }

  Future<void> loadExternalSubtitle(String path) async {
    try {
      await _player.setSubtitleTrack(SubtitleTrack.uri(path));
      notifyListeners();
    } catch (e) {
      debugPrint('Error loading external subtitle: $e');
    }
  }

  // ==================== VIDEO FILTERS ====================

  void setBrightness(double value) {
    _brightness = value.clamp(-1.0, 1.0);
    _currentPresetName = null;
    _applyVideoFilters();
    notifyListeners();
  }

  void setContrast(double value) {
    _contrast = value.clamp(0.0, 2.0);
    _currentPresetName = null;
    _applyVideoFilters();
    notifyListeners();
  }

  void setSaturation(double value) {
    _saturation = value.clamp(0.0, 2.0);
    _currentPresetName = null;
    _applyVideoFilters();
    notifyListeners();
  }

  void setHue(double value) {
    _hue = value.clamp(-180.0, 180.0);
    _currentPresetName = null;
    _applyVideoFilters();
    notifyListeners();
  }

  void setGamma(double value) {
    _gamma = value.clamp(0.1, 3.0);
    _currentPresetName = null;
    _applyVideoFilters();
    notifyListeners();
  }

  void resetVideoFilters() {
    _brightness = 0.0;
    _contrast = 1.0;
    _saturation = 1.0;
    _hue = 0.0;
    _gamma = 1.0;
    _currentPresetName = null;
    _applyVideoFilters();
    notifyListeners();
  }

  // ==================== VIDEO PRESETS ====================

  /// Apply a preset — sets all filters at once
  void applyPreset(VideoPreset preset) {
    _brightness = preset.brightness.clamp(-1.0, 1.0);
    _contrast = preset.contrast.clamp(0.0, 2.0);
    _saturation = preset.saturation.clamp(0.0, 2.0);
    _hue = preset.hue.clamp(-180.0, 180.0);
    _gamma = preset.gamma.clamp(0.1, 3.0);
    _currentPresetName = preset.name;
    _applyVideoFilters();
    notifyListeners();
  }

  /// Save current filter values as a custom preset
  Future<void> saveCustomPreset(String name, String description) async {
    // Remove existing preset with same name
    _customPresets.removeWhere((p) => p.name == name);

    final preset = VideoPreset(
      name: name,
      description: description,
      brightness: _brightness,
      contrast: _contrast,
      saturation: _saturation,
      hue: _hue,
      gamma: _gamma,
      isBuiltIn: false,
    );
    _customPresets.add(preset);
    _currentPresetName = name;
    await _saveCustomPresets();
    notifyListeners();
  }

  /// Delete a custom preset by name
  Future<void> deleteCustomPreset(String name) async {
    _customPresets.removeWhere((p) => p.name == name);
    if (_currentPresetName == name) _currentPresetName = null;
    await _saveCustomPresets();
    notifyListeners();
  }

  /// Load custom presets from storage
  Future<void> loadCustomPresets() async {
    try {
      final prefs = _prefsCache ?? await SharedPreferences.getInstance();
      _prefsCache = prefs;
      final jsonStr = prefs.getString(_customPresetsKey);
      if (jsonStr != null && jsonStr.isNotEmpty) {
        _customPresets = VideoPreset.decodeList(jsonStr);
      }
    } catch (e) {
      debugPrint('Error loading custom presets: $e');
    }
  }

  Future<void> _saveCustomPresets() async {
    try {
      final prefs = _prefsCache ?? await SharedPreferences.getInstance();
      _prefsCache = prefs;
      await prefs.setString(
          _customPresetsKey, VideoPreset.encodeList(_customPresets));
    } catch (e) {
      debugPrint('Error saving custom presets: $e');
    }
  }

  // ==================== A/V SYNC ====================

  void setAudioDelay(Duration delay) {
    _audioDelay = delay;
    _applyAudioDelay();
    notifyListeners();
  }

  void setSubtitleDelay(Duration delay) {
    _subtitleDelay = delay;
    _applySubtitleDelay();
    notifyListeners();
  }

  // ==================== MPV PROPERTY HELPERS ====================

  Future<void> _setMpvProperty(String property, String value) async {
    try {
      final platform = _player.platform;
      if (platform is NativePlayer) {
        debugPrint('MPV SET: $property = $value');
        await platform.setProperty(property, value);
      }
    } catch (e) {
      debugPrint('Error setting mpv property $property=$value: $e');
    }
  }

  Future<String?> _getMpvProperty(String property) async {
    try {
      final platform = _player.platform;
      if (platform is NativePlayer) {
        final result = await platform.getProperty(property);
        return result;
      }
      return null;
    } catch (e) {
      debugPrint('Error getting mpv property $property: $e');
      return null;
    }
  }

  Future<void> _applyVideoFilters() async {
    await _setMpvProperty('brightness', (_brightness * 100).round().toString());
    await _setMpvProperty(
        'contrast', ((_contrast - 1.0) * 100).round().toString());
    await _setMpvProperty(
        'saturation', ((_saturation - 1.0) * 100).round().toString());
    await _setMpvProperty('hue', (_hue / 180.0 * 100).round().toString());
    await _setMpvProperty('gamma', ((_gamma - 1.0) * 100).round().toString());
  }

  Future<void> _applyAudioDelay() async {
    await _setMpvProperty('audio-delay',
        (_audioDelay.inMilliseconds / 1000.0).toStringAsFixed(3));
  }

  Future<void> _applySubtitleDelay() async {
    await _setMpvProperty('sub-delay',
        (_subtitleDelay.inMilliseconds / 1000.0).toStringAsFixed(3));
  }

  Future<void> _queryMediaProperties() async {
    final mediaAtStart = _currentMediaUri;
    await Future.delayed(const Duration(milliseconds: 800));
    // If the user already switched media, don't apply stale results
    if (_currentMediaUri != mediaAtStart) return;

    try {
      final videoCodec = await _getMpvProperty('video-codec');
      final audioCodec = await _getMpvProperty('audio-codec');
      final fps = await _getMpvProperty('estimated-vf-fps');
      final videoBitrate = await _getMpvProperty('video-bitrate');
      final audioBitrate = await _getMpvProperty('audio-bitrate');

      // Double-check media hasn't changed during the async calls
      if (_currentMediaUri != mediaAtStart) return;

      if (videoCodec != null) _videoCodec = _cleanCodecName(videoCodec);
      if (audioCodec != null) _audioCodec = _cleanCodecName(audioCodec);
      if (fps != null) _fps = double.tryParse(fps);
      if (videoBitrate != null) _videoBitrate = int.tryParse(videoBitrate);
      if (audioBitrate != null) _audioBitrate = int.tryParse(audioBitrate);
      notifyListeners();
    } catch (e) {
      debugPrint('Error querying media properties: $e');
    }
  }

  /// Cleans up codec names from mpv (e.g. "hevc ((null))" → "HEVC")
  String _cleanCodecName(String codec) {
    // Remove ((null)), (null), ((Null)), etc.
    String cleaned = codec
        .replaceAll(RegExp(r'\(\(?null\)?\)?', caseSensitive: false), '')
        .trim();
    // Remove trailing/leading parentheses and whitespace
    cleaned = cleaned.replaceAll(RegExp(r'\(\s*\)'), '').trim();
    return cleaned.isEmpty ? codec.trim() : cleaned;
  }

  // ==================== POSITION MEMORY ====================

  Future<SharedPreferences> _getPrefs() async {
    _prefsCache ??= await SharedPreferences.getInstance();
    return _prefsCache!;
  }

  Future<void> saveCurrentPosition() async {
    if (_currentMediaUri == null || _position.inSeconds < 5) return;
    if (_isLiveStream) return;
    try {
      final prefs = await _getPrefs();
      final key = 'pos_${_currentMediaUri.hashCode}';
      await prefs.setInt(key, _position.inMilliseconds);
    } catch (e) {
      debugPrint('Error saving position: $e');
    }
  }

  Future<Duration?> getSavedPosition(String uri) async {
    try {
      final prefs = await _getPrefs();
      final key = 'pos_${uri.hashCode}';
      final ms = prefs.getInt(key);
      return ms != null && ms > 5000 ? Duration(milliseconds: ms) : null;
    } catch (e) {
      debugPrint('Error loading position: $e');
      return null;
    }
  }

  // ==================== SCREENSHOT ====================

  Future<String?> takeScreenshot() async {
    try {
      final directory = await getApplicationDocumentsDirectory();
      final screenshotsDir = Directory('${directory.path}/screenshots');
      if (!await screenshotsDir.exists()) {
        await screenshotsDir.create(recursive: true);
      }

      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final path = '${screenshotsDir.path}/screenshot_$timestamp.png';

      final Uint8List? screenshotBytes = await _player.screenshot();

      if (screenshotBytes != null) {
        final file = File(path);
        await file.writeAsBytes(screenshotBytes);
        return path;
      }
      return null;
    } catch (e) {
      debugPrint('Error taking screenshot: $e');
      return null;
    }
  }

  // ==================== ALWAYS ON TOP ====================

  Future<void> toggleAlwaysOnTop() async {
    if (!Platform.isWindows && !Platform.isLinux && !Platform.isMacOS) return;
    _isAlwaysOnTop = !_isAlwaysOnTop;
    try {
      await windowManager.setAlwaysOnTop(_isAlwaysOnTop);
    } catch (e) {
      debugPrint('Error setting always on top: $e');
    }
    notifyListeners();
  }

  // ==================== SUBTITLE TOGGLE ====================

  Future<void> toggleSubtitles() async {
    if (_subtitlesVisible) {
      // Hide subtitles
      _savedSubtitleTrackIndex = _currentSubtitleTrackIndex;
      await _player.setSubtitleTrack(SubtitleTrack.no());
      _currentSubtitleTrackIndex = -1;
      _subtitlesVisible = false;
    } else {
      // Restore subtitles
      _subtitlesVisible = true;
      if (_savedSubtitleTrackIndex >= 0 &&
          _savedSubtitleTrackIndex < _subtitleTracks.length) {
        await _player
            .setSubtitleTrack(_subtitleTracks[_savedSubtitleTrackIndex]);
        _currentSubtitleTrackIndex = _savedSubtitleTrackIndex;
      }
    }
    notifyListeners();
  }

  // ==================== FRAME STEPPING ====================

  Future<void> stepForward() async {
    try {
      if (_isPlaying) _player.pause();
      await _setMpvProperty('frame-step', '');
    } catch (e) {
      debugPrint('Error stepping frame forward: $e');
    }
  }

  Future<void> stepBackward() async {
    try {
      if (_isPlaying) _player.pause();
      await _setMpvProperty('frame-back-step', '');
    } catch (e) {
      debugPrint('Error stepping frame backward: $e');
    }
  }

  // ==================== AUTO-LOAD SUBTITLES ====================

  Future<void> _autoLoadSubtitles(String videoPath) async {
    try {
      final videoFile = File(videoPath);
      final dir = videoFile.parent;
      final baseName =
          videoFile.uri.pathSegments.last.replaceAll(RegExp(r'\.[^.]+$'), '');

      final subExtensions = ['srt', 'ass', 'ssa', 'vtt', 'sub'];
      for (final ext in subExtensions) {
        final subFile =
            File('${dir.path}${Platform.pathSeparator}$baseName.$ext');
        if (await subFile.exists()) {
          debugPrint('Auto-loading subtitle: ${subFile.path}');
          await loadExternalSubtitle(subFile.path);
          return;
        }
      }
    } catch (e) {
      debugPrint('Error auto-loading subtitles: $e');
    }
  }

  // ==================== DUAL SUBTITLES ====================

  /// Set a secondary subtitle track by index (for dual subtitle display)
  void setSecondarySubtitleTrack(int index) {
    if (index == _currentSubtitleTrackIndex) return; // Can't be same as primary
    _secondarySubtitleTrackIndex = index;
    _secondarySubtitlePath = null;

    // Use MPV's secondary-sid property for dual subtitles
    if (index >= 0 && index < _subtitleTracks.length) {
      final track = _subtitleTracks[index];
      // media_kit tracks have an id property we can use
      _setMpvProperty('secondary-sid', track.id);
    } else {
      _setMpvProperty('secondary-sid', 'no');
      _secondarySubtitleTrackIndex = -1;
    }
    notifyListeners();
  }

  /// Set a secondary subtitle from an external file
  Future<void> setSecondarySubtitleFromFile(String path) async {
    try {
      // Use MPV's sub-file-paths and secondary-sub-file approach
      // First add the subtitle file, then set it as secondary
      await _setMpvProperty('secondary-sub-file', path);
      _secondarySubtitlePath = path;
      _secondarySubtitleTrackIndex = -2; // External marker
      notifyListeners();
    } catch (e) {
      debugPrint('Error setting secondary subtitle: $e');
    }
  }

  /// Clear the secondary subtitle
  void clearSecondarySubtitle() {
    _secondarySubtitleTrackIndex = -1;
    _secondarySubtitlePath = null;
    _setMpvProperty('secondary-sid', 'no');
    notifyListeners();
  }

  // ==================== BURST SCREENSHOTS ====================

  /// Take multiple screenshots at regular intervals throughout the video
  Future<List<String>> takeBurstScreenshots({
    int count = 10,
    Duration interval = const Duration(seconds: 10),
  }) async {
    final List<String> paths = [];
    if (_duration.inMilliseconds == 0) return paths;

    _isTakingBurstScreenshots = true;
    notifyListeners();

    // Save current state
    final wasPlaying = _isPlaying;
    final savedPosition = _position;

    try {
      // Pause playback
      if (wasPlaying) _player.pause();

      // Calculate positions to screenshot
      final totalMs = _duration.inMilliseconds;
      final intervalMs = interval.inMilliseconds;
      const startOffset = 2000; // Skip first 2 seconds

      for (int i = 0; i < count; i++) {
        if (!_isTakingBurstScreenshots) break; // Allow cancellation

        final posMs = startOffset + (i * intervalMs);
        if (posMs >= totalMs) break;

        // Seek to position
        await _player.seek(Duration(milliseconds: posMs));
        // Wait for seek to complete and frame to render
        await Future.delayed(const Duration(milliseconds: 400));

        // Take screenshot
        final path = await takeScreenshot();
        if (path != null) {
          paths.add(path);
        }
      }

      // Restore position and state
      await _player.seek(savedPosition);
      if (wasPlaying) _player.play();
    } catch (e) {
      debugPrint('Error taking burst screenshots: $e');
      // Try to restore state even on error
      try {
        await _player.seek(savedPosition);
        if (wasPlaying) _player.play();
      } catch (_) {}
    } finally {
      _isTakingBurstScreenshots = false;
      notifyListeners();
    }

    return paths;
  }

  /// Cancel an ongoing burst screenshot operation
  void cancelBurstScreenshots() {
    _isTakingBurstScreenshots = false;
    notifyListeners();
  }

  // ==================== LOOP A-B ====================

  void setLoopA() {
    _loopA = _position;
    _loopB = null;
    _isLooping = false;
    _loopTimer?.cancel();
    notifyListeners();
  }

  void setLoopB() {
    if (_loopA == null) return;

    // Make sure B is after A
    if (_position > _loopA!) {
      _loopB = _position;
      _isLooping = true;
      _startLoopMonitor();
    }
    notifyListeners();
  }

  void clearLoop() {
    _loopA = null;
    _loopB = null;
    _isLooping = false;
    _loopTimer?.cancel();
    notifyListeners();
  }

  void toggleLoopAB() {
    if (_loopA == null) {
      // Set point A
      setLoopA();
    } else if (_loopB == null) {
      // Set point B
      setLoopB();
    } else {
      // Clear loop
      clearLoop();
    }
  }

  void _startLoopMonitor() {
    _loopTimer?.cancel();
    _loopTimer = Timer.periodic(const Duration(milliseconds: 200), (_) {
      if (_isLooping && _loopA != null && _loopB != null) {
        if (_position >= _loopB!) {
          _player.seek(_loopA!);
        }
      }
    });
  }

  // ==================== AUDIO EQUALIZER ====================

  /// Apply audio filters from the equalizer to MPV's af property.
  /// Called by the equalizer provider's onFilterChanged callback.
  Future<void> applyAudioFilter(String filterString) async {
    final platform = _player.platform;
    if (platform is! NativePlayer) return;

    debugPrint('applyAudioFilter called with: "$filterString"');

    try {
      if (filterString.isEmpty) {
        // Clear all audio filters — try multiple approaches
        debugPrint('Clearing audio filters...');
        try {
          await platform.setProperty('af', '');
        } catch (e) {
          debugPrint('clear af setProperty failed: $e');
        }
        try {
          await platform.command(['af', 'clr', '']);
        } catch (e) {
          debugPrint('clear af command failed: $e');
        }
        debugPrint('Audio filters cleared');
        return;
      }

      // Build filter string: wrap in lavfi for FFmpeg filter graph
      final mpvFilter = 'lavfi=[$filterString]';
      debugPrint('Setting af to: $mpvFilter');
      _applyingAudioFilter = true;
      _audioFilterError = null;

      // Approach 1: Direct property set (same as media_kit uses internally for scaletempo)
      try {
        await platform.setProperty('af', mpvFilter);
        debugPrint('setProperty af succeeded (no exception)');
      } catch (e) {
        debugPrint('setProperty af failed: $e');
      }

      // Verify
      try {
        final currentAf = await platform.getProperty('af');
        debugPrint('Current af value: "$currentAf"');
      } catch (e) {
        debugPrint('getProperty af failed: $e');
      }

      _applyingAudioFilter = false;
    } catch (e) {
      debugPrint('applyAudioFilter error: $e');
      _applyingAudioFilter = false;
    }
  }

  // ==================== SUBTITLE APPEARANCE ====================

  /// Apply subtitle appearance settings to MPV.
  Future<void> applySubtitleStyle({
    required double fontSize,
    required Color color,
    required bool bold,
    required bool italic,
    required bool outline,
    required Color outlineColor,
    required double backgroundOpacity,
    required Color backgroundColor,
    required int position,
  }) async {
    try {
      // Force override ASS subtitle styles so our settings take effect
      await _setMpvProperty('sub-ass-override', 'force');

      await _setMpvProperty('sub-font-size', fontSize.round().toString());
      await _setMpvProperty('sub-color', _colorToMpv(color));
      await _setMpvProperty('sub-bold', bold ? 'yes' : 'no');
      await _setMpvProperty('sub-italic', italic ? 'yes' : 'no');
      await _setMpvProperty('sub-border-size', outline ? '2.5' : '0');
      await _setMpvProperty('sub-border-color', _colorToMpv(outlineColor));

      // Background: combine opacity with color
      final bgAlpha = (backgroundOpacity * 255).round();
      final bgColor = Color.fromARGB(
        bgAlpha,
        (backgroundColor.r * 255.0).round() & 0xff,
        (backgroundColor.g * 255.0).round() & 0xff,
        (backgroundColor.b * 255.0).round() & 0xff,
      );
      await _setMpvProperty('sub-back-color', _colorToMpv(bgColor));
      await _setMpvProperty('sub-pos', position.toString());

      // Read back and verify
      final readSize = await _getMpvProperty('sub-font-size');
      final readColor = await _getMpvProperty('sub-color');
      final readOverride = await _getMpvProperty('sub-ass-override');
      final readPos = await _getMpvProperty('sub-pos');
      debugPrint(
          'Subtitle style VERIFY: size=$readSize (wanted ${fontSize.round()}), '
          'color=$readColor (wanted ${_colorToMpv(color)}), '
          'override=$readOverride, pos=$readPos (wanted $position)');
    } catch (e) {
      debugPrint('Error applying subtitle style: $e');
    }
  }

  /// Convert a Flutter Color to MPV hex format (#RRGGBBAA)
  /// MPV uses #RRGGBB or #RRGGBBAA (alpha at the END, not start)
  String _colorToMpv(Color color) {
    final r =
        ((color.r * 255.0).round() & 0xff).toRadixString(16).padLeft(2, '0');
    final g =
        ((color.g * 255.0).round() & 0xff).toRadixString(16).padLeft(2, '0');
    final b =
        ((color.b * 255.0).round() & 0xff).toRadixString(16).padLeft(2, '0');
    final a =
        ((color.a * 255.0).round() & 0xff).toRadixString(16).padLeft(2, '0');
    return '#$r$g$b$a';
  }

  // ==================== LUT SUPPORT ====================

  /// Apply a LUT (.cube) file by converting it to a GLSL shader
  /// and loading it via MPV's glsl-shaders property.
  Future<void> applyLut(String path, String name) async {
    try {
      _lutError = null;
      _applyingLut = true;
      debugPrint('=== APPLY LUT START ===');
      debugPrint('LUT name: $name');
      debugPrint('LUT path: $path');

      // Step 1: Clear any existing shader first to bust MPV's cache
      if (_currentLutPath != null) {
        debugPrint('Clearing previous LUT shader...');
        await _setMpvProperty('glsl-shaders', '');
        await Future.delayed(const Duration(milliseconds: 200));
      }

      // Step 2: Parse .cube and generate GLSL shader
      final shaderPath = await LutService.instance.generateGlslShader(path);

      if (shaderPath == null) {
        _applyingLut = false;
        _lutError = 'Failed to parse .cube file';
        debugPrint('LUT ERROR: Failed to generate shader');
        notifyListeners();
        return;
      }

      // Step 3: Verify shader file exists and is non-empty
      final shaderFile = File(shaderPath);
      if (!shaderFile.existsSync() || shaderFile.lengthSync() == 0) {
        _applyingLut = false;
        _lutError = 'Generated shader file is missing or empty';
        debugPrint('LUT ERROR: Shader file missing at $shaderPath');
        notifyListeners();
        return;
      }
      debugPrint('Shader file verified: ${shaderFile.lengthSync()} bytes');

      // Step 4: Use forward slashes for MPV compatibility and apply
      final mpvPath = shaderPath.replaceAll('\\', '/');
      debugPrint('Setting glsl-shaders to: $mpvPath');
      await _setMpvProperty('glsl-shaders', mpvPath);

      // Brief delay to let MPV process the shader
      await Future.delayed(const Duration(milliseconds: 500));

      // Step 5: Verify the property was set
      final currentShader = await _getMpvProperty('glsl-shaders');
      debugPrint('MPV glsl-shaders after set: $currentShader');

      if (_lutError != null) {
        debugPrint('LUT shader failed: $_lutError');
        _applyingLut = false;
        return;
      }

      _applyingLut = false;
      _currentLutPath = path;
      _currentLutName = name;
      debugPrint('=== APPLY LUT SUCCESS: $name ===');
      notifyListeners();
    } catch (e) {
      _applyingLut = false;
      _lutError = e.toString();
      debugPrint('=== APPLY LUT ERROR: $e ===');
      notifyListeners();
    }
  }

  /// Clear LUT error state
  void clearLutError() {
    _lutError = null;
    notifyListeners();
  }

  /// Remove the currently applied LUT
  Future<void> removeLut() async {
    try {
      debugPrint('=== REMOVING LUT ===');
      await _setMpvProperty('glsl-shaders', '');
      await Future.delayed(const Duration(milliseconds: 200));
      final currentShader = await _getMpvProperty('glsl-shaders');
      debugPrint('MPV glsl-shaders after clear: $currentShader');
      _currentLutPath = null;
      _currentLutName = null;
      debugPrint('=== LUT REMOVED ===');
      notifyListeners();
    } catch (e) {
      debugPrint('Error removing LUT: $e');
    }
  }

  // ==================== VIDEO CHAPTERS ====================

  /// Fetch chapter information from MPV
  Future<void> _fetchChapters() async {
    final mediaAtStart = _currentMediaUri;
    await Future.delayed(const Duration(milliseconds: 500));
    if (_currentMediaUri != mediaAtStart) return;

    try {
      final countStr = await _getMpvProperty('chapter-list/count');
      final count = int.tryParse(countStr ?? '0') ?? 0;

      if (count == 0) {
        if (_chapters.isNotEmpty) {
          _chapters = [];
          notifyListeners();
        }
        return;
      }

      final chapters = <VideoChapter>[];
      for (int i = 0; i < count; i++) {
        if (_currentMediaUri != mediaAtStart) return;

        final title = await _getMpvProperty('chapter-list/$i/title');
        final timeStr = await _getMpvProperty('chapter-list/$i/time');
        final time = double.tryParse(timeStr ?? '0') ?? 0.0;

        final startDuration = Duration(
          milliseconds: (time * 1000).round(),
        );

        chapters.add(VideoChapter(
          index: i,
          title: title?.isNotEmpty == true ? title! : 'Chapter ${i + 1}',
          start: startDuration,
        ));
      }

      // Set end times based on the start of the next chapter
      for (int i = 0; i < chapters.length; i++) {
        final end = i + 1 < chapters.length ? chapters[i + 1].start : _duration;
        chapters[i] = VideoChapter(
          index: chapters[i].index,
          title: chapters[i].title,
          start: chapters[i].start,
          end: end,
        );
      }

      if (_currentMediaUri != mediaAtStart) return;
      _chapters = chapters;
      debugPrint('Found ${chapters.length} chapters');
      notifyListeners();
    } catch (e) {
      debugPrint('Error fetching chapters: $e');
    }
  }

  /// Seek to a specific chapter by index
  void seekToChapter(int index) {
    if (index < 0 || index >= _chapters.length) return;
    _player.seek(_chapters[index].start);
  }

  /// Seek to the next chapter
  void nextChapter() {
    final current = currentChapter;
    if (current == null) return;
    final nextIndex = current.index + 1;
    if (nextIndex < _chapters.length) {
      seekToChapter(nextIndex);
    }
  }

  /// Seek to the previous chapter
  void previousChapter() {
    final current = currentChapter;
    if (current == null) return;

    // If more than 3 seconds into the current chapter, go to its start
    if (_position - current.start > const Duration(seconds: 3)) {
      seekToChapter(current.index);
    } else {
      // Otherwise go to the previous chapter
      final prevIndex = current.index - 1;
      if (prevIndex >= 0) {
        seekToChapter(prevIndex);
      } else {
        seekToChapter(0);
      }
    }
  }
}
