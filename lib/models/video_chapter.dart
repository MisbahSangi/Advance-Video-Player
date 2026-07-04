/// Represents a single chapter in a video file
class VideoChapter {
  final int index;
  final String title;
  final Duration start;
  final Duration? end;

  VideoChapter({
    required this.index,
    required this.title,
    required this.start,
    this.end,
  });

  /// Format start time as HH:MM:SS or MM:SS
  String get formattedStart {
    final hours = start.inHours;
    final minutes = start.inMinutes.remainder(60);
    final seconds = start.inSeconds.remainder(60);

    if (hours > 0) {
      return '${hours.toString().padLeft(2, '0')}:'
          '${minutes.toString().padLeft(2, '0')}:'
          '${seconds.toString().padLeft(2, '0')}';
    }
    return '${minutes.toString().padLeft(2, '0')}:'
        '${seconds.toString().padLeft(2, '0')}';
  }

  /// Format end time as HH:MM:SS or MM:SS
  String? get formattedEnd {
    if (end == null) return null;
    final hours = end!.inHours;
    final minutes = end!.inMinutes.remainder(60);
    final seconds = end!.inSeconds.remainder(60);

    if (hours > 0) {
      return '${hours.toString().padLeft(2, '0')}:'
          '${minutes.toString().padLeft(2, '0')}:'
          '${seconds.toString().padLeft(2, '0')}';
    }
    return '${minutes.toString().padLeft(2, '0')}:'
        '${seconds.toString().padLeft(2, '0')}';
  }

  /// Duration of this chapter (if end is known)
  Duration? get chapterDuration {
    if (end == null) return null;
    return end! - start;
  }

  @override
  String toString() => 'Chapter $index: $title ($formattedStart)';
}
