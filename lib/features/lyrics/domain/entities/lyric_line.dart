import 'package:flutter/foundation.dart';

@immutable
class LyricLine {
  const LyricLine({
    required this.timestamp,
    required this.text,
  });

  final Duration timestamp;
  final String text;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is LyricLine &&
        other.timestamp == timestamp &&
        other.text == text;
  }

  @override
  int get hashCode => Object.hash(timestamp, text);
}

@immutable
class TrackLyrics {
  const TrackLyrics({
    required this.trackId,
    required this.lines,
    this.plainLyrics,
    this.sourceTrackName,
    this.sourceArtistName,
    this.isInstrumental = false,
  });

  final String trackId;
  final List<LyricLine> lines;
  final String? plainLyrics;
  final String? sourceTrackName;
  final String? sourceArtistName;
  final bool isInstrumental;

  bool get isSynced => lines.isNotEmpty;

  bool get hasPlainLyrics =>
      plainLyrics != null && plainLyrics!.trim().isNotEmpty;

  bool get hasAnyLyrics => isSynced || hasPlainLyrics || isInstrumental;

  /// Búsqueda binaria O(log n) para encontrar la línea activa en el instante [position].
  /// Devuelve -1 si la reproducción aún está antes de la primera línea.
  int activeLineIndexAt(Duration position) {
    if (lines.isEmpty) return -1;
    if (position < lines.first.timestamp) return -1;

    int low = 0;
    int high = lines.length - 1;
    int result = 0;

    while (low <= high) {
      final int mid = low + ((high - low) >> 1);
      if (lines[mid].timestamp <= position) {
        result = mid;
        low = mid + 1;
      } else {
        high = mid - 1;
      }
    }

    return result;
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is TrackLyrics &&
        other.trackId == trackId &&
        listEquals(other.lines, lines) &&
        other.plainLyrics == plainLyrics &&
        other.sourceTrackName == sourceTrackName &&
        other.sourceArtistName == sourceArtistName &&
        other.isInstrumental == isInstrumental;
  }

  @override
  int get hashCode => Object.hash(
        trackId,
        Object.hashAll(lines),
        plainLyrics,
        sourceTrackName,
        sourceArtistName,
        isInstrumental,
      );
}
