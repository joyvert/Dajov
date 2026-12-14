import 'package:dajov/features/lyrics/domain/entities/lyric_line.dart';

abstract final class LrcParser {
  static final RegExp _timeTagRegex = RegExp(
    r'\[(\d{1,3}):(\d{2})(?:[.:](\d{1,3}))?\]',
  );
  static final RegExp _offsetTagRegex = RegExp(
    r'\[offset:\s*([+-]?\d+)\s*\]',
    caseSensitive: false,
  );

  /// Parsea una cadena en formato LRC estándar a una lista ordenada de [LyricLine].
  /// Soporta múltiples timestamps por línea, milisegundos/centisegundos y `[offset:ms]`.
  static List<LyricLine> parse(String rawLrc) {
    if (rawLrc.trim().isEmpty) return const <LyricLine>[];

    int offsetMs = 0;
    final List<LyricLine> parsed = <LyricLine>[];

    final List<String> rawLines = rawLrc.split(RegExp(r'\r?\n'));
    for (final String rawLine in rawLines) {
      final String trimmedLine = rawLine.trim();
      if (trimmedLine.isEmpty) continue;

      final RegExpMatch? offsetMatch = _offsetTagRegex.firstMatch(trimmedLine);
      if (offsetMatch != null) {
        offsetMs = int.tryParse(offsetMatch.group(1) ?? '0') ?? 0;
        continue;
      }

      final List<RegExpMatch> timeMatches =
          _timeTagRegex.allMatches(trimmedLine).toList(growable: false);
      if (timeMatches.isEmpty) continue;

      final String lyricText =
          trimmedLine.replaceAll(_timeTagRegex, '').trim();
      if (lyricText.isEmpty) continue;

      for (final RegExpMatch match in timeMatches) {
        final int minutes = int.parse(match.group(1)!);
        final int seconds = int.parse(match.group(2)!);
        final String? fraction = match.group(3);

        int millis = 0;
        if (fraction != null && fraction.isNotEmpty) {
          if (fraction.length == 1) {
            millis = int.parse(fraction) * 100;
          } else if (fraction.length == 2) {
            millis = int.parse(fraction) * 10;
          } else {
            millis = int.parse(fraction.substring(0, 3));
          }
        }

        final int totalMs =
            (minutes * 60 * 1000) + (seconds * 1000) + millis + offsetMs;
        final Duration timestamp = Duration(
          milliseconds: totalMs < 0 ? 0 : totalMs,
        );

        parsed.add(LyricLine(timestamp: timestamp, text: lyricText));
      }
    }

    parsed.sort(
      (LyricLine a, LyricLine b) => a.timestamp.compareTo(b.timestamp),
    );
    return List<LyricLine>.unmodifiable(parsed);
  }
}

class CleanedTrackMetadata {
  const CleanedTrackMetadata({
    required this.trackName,
    required this.artistName,
  });

  final String trackName;
  final String artistName;
}

abstract final class TrackTitleCleaner {
  static final RegExp _bracketNoise = RegExp(
    r'[\(\[\{][^)\]\}]*(?:official|video|audio|lyric|lyrics|hd|4k|8k|remaster|ncs|release|visualizer|mv|live|topic|vevo|feat\.?|ft\.?)[^)\]\}]*[\)\]\}]',
    caseSensitive: false,
  );
  static final RegExp _featSuffix = RegExp(
    r'\s+(?:feat\.?|ft\.?|featuring)\s+.*$',
    caseSensitive: false,
  );
  static final RegExp _artistNoise = RegExp(
    r'\s*(?:-\s*Topic|VEVO|Official)$',
    caseSensitive: false,
  );
  static final RegExp _multiSpaces = RegExp(r'\s{2,}');

  /// Normaliza títulos y artistas provenientes de YouTube/Piped para mejorar
  /// drásticamente la tasa de acierto en LRCLIB.
  static CleanedTrackMetadata clean({
    required String rawTitle,
    required String rawArtist,
  }) {
    String title = rawTitle
        .replaceAll(_bracketNoise, ' ')
        .replaceAll(_featSuffix, '')
        .replaceAll(_multiSpaces, ' ')
        .trim();

    String artist = rawArtist
        .replaceAll(_artistNoise, '')
        .replaceAll(_multiSpaces, ' ')
        .trim();

    // Detectar patrón habitual de YouTube: "Artista - Nombre de la canción"
    final List<String> dashSplit = title.split(RegExp(r'\s[-–—]\s'));
    if (dashSplit.length >= 2) {
      final String left = dashSplit.first.trim();
      final String right = dashSplit.sublist(1).join(' - ').trim();
      if (left.isNotEmpty && right.isNotEmpty && left.length <= 48) {
        artist = left;
        title = right;
      }
    }

    title = title.replaceAll(RegExp(r'^[-–—\s]+|[-–—\s]+$'), '').trim();
    if (title.isEmpty) {
      title = rawTitle.trim();
    }
    if (artist.isEmpty) {
      artist = rawArtist.trim();
    }

    return CleanedTrackMetadata(trackName: title, artistName: artist);
  }
}
