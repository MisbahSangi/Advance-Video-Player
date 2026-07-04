import 'dart:io';
import 'dart:async';
import 'package:flutter/foundation.dart';

// Only import and use audio_service on mobile
import 'package:audio_service/audio_service.dart';

class AndroidMediaNotificationService {
  static final AndroidMediaNotificationService instance =
      AndroidMediaNotificationService._();
  AndroidMediaNotificationService._();

  AudioHandler? _audioHandler;
  bool _initialized = false;

  Future<void> initialize() async {
    if (!Platform.isAndroid && !Platform.isIOS) return;
    if (_initialized) return;

    try {
      _audioHandler = await AudioService.init(
        builder: () => _MediaNotificationHandler(),
        config: const AudioServiceConfig(
          androidNotificationChannelId:
              'com.example.video_player_app.channel.audio',
          androidNotificationChannelName: 'Video Player',
          androidNotificationOngoing: true,
          androidStopForegroundOnPause: true,
          androidNotificationIcon: 'mipmap/ic_launcher',
        ),
      );
      _initialized = true;
      debugPrint('Media notification service initialized');
    } catch (e) {
      debugPrint('Failed to initialize media notification: $e');
    }
  }

  /// Update the notification with current media info
  Future<void> updateMediaInfo({
    required String title,
    String? artist,
    Duration? duration,
    Duration? position,
    bool isPlaying = false,
  }) async {
    if (!Platform.isAndroid && !Platform.isIOS) return;
    if (_audioHandler == null) return;

    final handler = _audioHandler as _MediaNotificationHandler;
    handler.updatePlaybackState(isPlaying: isPlaying, position: position);
    handler.setMediaInfo(
      title: title,
      artist: artist,
      duration: duration,
    );
  }

  /// Called when playback stops
  Future<void> stop() async {
    if (!Platform.isAndroid && !Platform.isIOS) return;
    _audioHandler?.stop();
  }

  /// Stream of button actions from notification
  Stream<AppMediaAction>? get actionStream {
    if (_audioHandler == null) return null;
    return (_audioHandler as _MediaNotificationHandler).actionStream;
  }
}

enum AppMediaAction { play, pause, next, previous, stop }

class _MediaNotificationHandler extends BaseAudioHandler {
  final _actionController = StreamController<AppMediaAction>.broadcast();
  Stream<AppMediaAction> get actionStream => _actionController.stream;

  @override
  Future<void> play() async {
    _actionController.add(AppMediaAction.play);
  }

  @override
  Future<void> pause() async {
    _actionController.add(AppMediaAction.pause);
  }

  @override
  Future<void> skipToNext() async {
    _actionController.add(AppMediaAction.next);
  }

  @override
  Future<void> skipToPrevious() async {
    _actionController.add(AppMediaAction.previous);
  }

  @override
  Future<void> stop() async {
    _actionController.add(AppMediaAction.stop);
    await super.stop();
  }

  void updatePlaybackState({bool isPlaying = false, Duration? position}) {
    playbackState.add(PlaybackState(
      controls: [
        MediaControl.skipToPrevious,
        isPlaying ? MediaControl.pause : MediaControl.play,
        MediaControl.skipToNext,
      ],
      systemActions: const {
        MediaAction.seek,
      },
      androidCompactActionIndices: const [0, 1, 2],
      processingState: AudioProcessingState.ready,
      playing: isPlaying,
      updatePosition: position ?? Duration.zero,
    ));
  }

  void setMediaInfo({
    required String title,
    String? artist,
    Duration? duration,
  }) {
    mediaItem.add(MediaItem(
      id: title,
      title: title,
      artist: artist ?? '',
      duration: duration,
    ));
  }

  @override
  Future<void> onTaskRemoved() async {
    await stop();
    await super.onTaskRemoved();
  }
}
