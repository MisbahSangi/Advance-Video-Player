import 'package:flutter/material.dart';
import 'dart:typed_data';

class PlaylistItemModel {
  final String path;
  final String name;
  final Duration?  duration;
  final Uint8List? thumbnail;
  final DateTime addedAt;
  final int?  fileSize;
  final String? resolution;

  PlaylistItemModel({
    required this.path,
    required this.name,
    this.duration,
    this. thumbnail,
    DateTime? addedAt,
    this.fileSize,
    this.resolution,
  }) : addedAt = addedAt ?? DateTime.now();

  String get formattedDuration {
    if (duration == null) return '--: --';
    final hours = duration! .inHours;
    final minutes = duration!.inMinutes. remainder(60);
    final seconds = duration!. inSeconds.remainder(60);
    if (hours > 0) {
      return '$hours: ${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
    }
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  String get formattedFileSize {
    if (fileSize == null) return '';
    if (fileSize! < 1024) return '$fileSize B';
    if (fileSize! < 1024 * 1024) return '${(fileSize! / 1024).toStringAsFixed(1)} KB';
    if (fileSize! < 1024 * 1024 * 1024) return '${(fileSize! / (1024 * 1024)).toStringAsFixed(1)} MB';
    return '${(fileSize! / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }

  PlaylistItemModel copyWith({
    String?  path,
    String? name,
    Duration? duration,
    Uint8List? thumbnail,
    DateTime? addedAt,
    int?  fileSize,
    String? resolution,
  }) {
    return PlaylistItemModel(
      path:  path ?? this.path,
      name:  name ?? this.name,
      duration:  duration ??  this.duration,
      thumbnail: thumbnail ??  this.thumbnail,
      addedAt:  addedAt ?? this.addedAt,
      fileSize:  fileSize ?? this. fileSize,
      resolution: resolution ?? this.resolution,
    );
  }
}

enum PlaylistSortMode {
  addedNewest,
  addedOldest,
  nameAZ,
  nameZA,
  durationShortest,
  durationLongest,
}

extension PlaylistSortModeExtension on PlaylistSortMode {
  String get displayName {
    switch (this) {
      case PlaylistSortMode.addedNewest:
        return 'Added (Newest)';
      case PlaylistSortMode.addedOldest: 
        return 'Added (Oldest)';
      case PlaylistSortMode.nameAZ:
        return 'Name (A-Z)';
      case PlaylistSortMode.nameZA:
        return 'Name (Z-A)';
      case PlaylistSortMode. durationShortest: 
        return 'Duration (Shortest)';
      case PlaylistSortMode. durationLongest:
        return 'Duration (Longest)';
    }
  }

  IconData get icon {
    switch (this) {
      case PlaylistSortMode.addedNewest:
      case PlaylistSortMode.addedOldest:
        return Icons.schedule;
      case PlaylistSortMode.nameAZ:
      case PlaylistSortMode.nameZA:
        return Icons.sort_by_alpha;
      case PlaylistSortMode.durationShortest:
      case PlaylistSortMode.durationLongest:
        return Icons.timer;
    }
  }
}
