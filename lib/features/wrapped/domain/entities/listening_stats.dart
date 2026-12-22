import 'package:flutter/foundation.dart';

@immutable
class WrappedTrackStat {
  const WrappedTrackStat({
    required this.trackId,
    required this.title,
    required this.artist,
    required this.artworkUrl,
    required this.playCount,
    required this.totalSeconds,
  });

  final String trackId;
  final String title;
  final String artist;
  final String artworkUrl;
  final int playCount;
  final int totalSeconds;

  int get totalMinutes => (totalSeconds / 60).round();

  WrappedTrackStat copyWith({
    int? playCount,
    int? totalSeconds,
    String? artworkUrl,
    String? title,
    String? artist,
  }) {
    return WrappedTrackStat(
      trackId: trackId,
      title: title ?? this.title,
      artist: artist ?? this.artist,
      artworkUrl: artworkUrl ?? this.artworkUrl,
      playCount: playCount ?? this.playCount,
      totalSeconds: totalSeconds ?? this.totalSeconds,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'trackId': trackId,
        'title': title,
        'artist': artist,
        'artworkUrl': artworkUrl,
        'playCount': playCount,
        'totalSeconds': totalSeconds,
      };

  static WrappedTrackStat fromJson(Map<String, dynamic> map) {
    return WrappedTrackStat(
      trackId: (map['trackId'] as String?) ?? '',
      title: (map['title'] as String?) ?? 'Canción',
      artist: (map['artist'] as String?) ?? 'Artista',
      artworkUrl: (map['artworkUrl'] as String?) ?? '',
      playCount: (map['playCount'] as num?)?.toInt() ?? 0,
      totalSeconds: (map['totalSeconds'] as num?)?.toInt() ?? 0,
    );
  }
}

@immutable
class WrappedArtistStat {
  const WrappedArtistStat({
    required this.artist,
    required this.playCount,
    required this.totalSeconds,
    this.artworkUrl = '',
  });

  final String artist;
  final int playCount;
  final int totalSeconds;
  final String artworkUrl;

  int get totalMinutes => (totalSeconds / 60).round();

  WrappedArtistStat copyWith({
    int? playCount,
    int? totalSeconds,
    String? artworkUrl,
  }) {
    return WrappedArtistStat(
      artist: artist,
      playCount: playCount ?? this.playCount,
      totalSeconds: totalSeconds ?? this.totalSeconds,
      artworkUrl: artworkUrl ?? this.artworkUrl,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'artist': artist,
        'playCount': playCount,
        'totalSeconds': totalSeconds,
        'artworkUrl': artworkUrl,
      };

  static WrappedArtistStat fromJson(Map<String, dynamic> map) {
    return WrappedArtistStat(
      artist: (map['artist'] as String?) ?? 'Artista',
      playCount: (map['playCount'] as num?)?.toInt() ?? 0,
      totalSeconds: (map['totalSeconds'] as num?)?.toInt() ?? 0,
      artworkUrl: (map['artworkUrl'] as String?) ?? '',
    );
  }
}

@immutable
class ListeningStats {
  const ListeningStats({
    required this.year,
    required this.totalPlays,
    required this.totalSeconds,
    required this.topTracks,
    required this.topArtists,
    required this.hourBuckets,
    this.isDemo = false,
  });

  final int year;
  final int totalPlays;
  final int totalSeconds;
  final List<WrappedTrackStat> topTracks;
  final List<WrappedArtistStat> topArtists;
  /// 4 franjas: [0] Madrugada (0-5), [1] Mañana (6-11), [2] Tarde (12-17), [3] Noche (18-23)
  final List<int> hourBuckets;
  final bool isDemo;

  int get totalMinutes => (totalSeconds / 60).round();
  int get uniqueTracksCount => topTracks.length;
  int get uniqueArtistsCount => topArtists.length;
  bool get hasRealData => !isDemo && totalPlays > 0;

  int get dominantBucketIndex {
    if (hourBuckets.length < 4) return 3;
    int maxIdx = 0;
    int maxVal = hourBuckets[0];
    for (int i = 1; i < 4; i++) {
      if (hourBuckets[i] > maxVal) {
        maxVal = hourBuckets[i];
        maxIdx = i;
      }
    }
    return maxIdx;
  }

  String get dominantTimeLabel {
    switch (dominantBucketIndex) {
      case 0:
        return 'Madrugada (00:00 – 06:00)';
      case 1:
        return 'Mañana (06:00 – 12:00)';
      case 2:
        return 'Tarde (12:00 – 18:00)';
      default:
        return 'Noche (18:00 – 00:00)';
    }
  }

  String get listenerArchetype {
    switch (dominantBucketIndex) {
      case 0:
        return 'Explorador Nocturno';
      case 1:
        return 'Energía de Mañana';
      case 2:
        return 'Piloto de la Tarde';
      default:
        return 'Maestro del Afterhours';
    }
  }

  String get archetypeDescription {
    switch (dominantBucketIndex) {
      case 0:
        return 'Tus mejores sesiones nacen cuando todos duermen y el volumen manda.';
      case 1:
        return 'Arrancas el día con ritmo y conviertes cada mañana en tu banda sonora.';
      case 2:
        return 'Tu pico musical aparece entre tareas, salidas y energía de media tarde.';
      default:
        return 'Cuando cae el sol es cuando Dajov cobra vida en tus audífonos.';
    }
  }

  static ListeningStats empty(int year) => ListeningStats(
        year: year,
        totalPlays: 0,
        totalSeconds: 0,
        topTracks: const <WrappedTrackStat>[],
        topArtists: const <WrappedArtistStat>[],
        hourBuckets: const <int>[0, 0, 0, 0],
      );

  /// Muestra interactiva con canciones de ejemplo para probar animaciones y fluidez.
  static ListeningStats demo(int year) => ListeningStats(
        year: year,
        totalPlays: 486,
        totalSeconds: 486 * 204,
        isDemo: true,
        hourBuckets: const <int>[64, 92, 138, 192],
        topTracks: const <WrappedTrackStat>[
          WrappedTrackStat(
            trackId: 'demo-blinding-lights',
            title: 'Blinding Lights',
            artist: 'The Weeknd',
            artworkUrl: 'https://i.ytimg.com/vi/4NRXx6U8ABQ/hqdefault.jpg',
            playCount: 68,
            totalSeconds: 68 * 200,
          ),
          WrappedTrackStat(
            trackId: 'demo-levels',
            title: 'Levels',
            artist: 'Avicii',
            artworkUrl: 'https://i.ytimg.com/vi/_ovdm2yX4MA/hqdefault.jpg',
            playCount: 54,
            totalSeconds: 54 * 198,
          ),
          WrappedTrackStat(
            trackId: 'demo-as-it-was',
            title: 'As It Was',
            artist: 'Harry Styles',
            artworkUrl: 'https://i.ytimg.com/vi/H5v3kku4y6Q/hqdefault.jpg',
            playCount: 47,
            totalSeconds: 47 * 167,
          ),
          WrappedTrackStat(
            trackId: 'demo-titi',
            title: 'Tití Me Preguntó',
            artist: 'Bad Bunny',
            artworkUrl: 'https://i.ytimg.com/vi/Cr8K88UcO0s/hqdefault.jpg',
            playCount: 39,
            totalSeconds: 39 * 243,
          ),
          WrappedTrackStat(
            trackId: 'demo-instant-crush',
            title: 'Instant Crush',
            artist: 'Daft Punk',
            artworkUrl: 'https://i.ytimg.com/vi/a5uQMwRMHcs/hqdefault.jpg',
            playCount: 33,
            totalSeconds: 33 * 337,
          ),
        ],
        topArtists: const <WrappedArtistStat>[
          WrappedArtistStat(
            artist: 'The Weeknd',
            playCount: 112,
            totalSeconds: 112 * 212,
            artworkUrl: 'https://i.ytimg.com/vi/4NRXx6U8ABQ/hqdefault.jpg',
          ),
          WrappedArtistStat(
            artist: 'Avicii',
            playCount: 84,
            totalSeconds: 84 * 205,
            artworkUrl: 'https://i.ytimg.com/vi/_ovdm2yX4MA/hqdefault.jpg',
          ),
          WrappedArtistStat(
            artist: 'Bad Bunny',
            playCount: 73,
            totalSeconds: 73 * 228,
            artworkUrl: 'https://i.ytimg.com/vi/Cr8K88UcO0s/hqdefault.jpg',
          ),
          WrappedArtistStat(
            artist: 'Daft Punk',
            playCount: 59,
            totalSeconds: 59 * 265,
            artworkUrl: 'https://i.ytimg.com/vi/a5uQMwRMHcs/hqdefault.jpg',
          ),
          WrappedArtistStat(
            artist: 'Harry Styles',
            playCount: 47,
            totalSeconds: 47 * 172,
            artworkUrl: 'https://i.ytimg.com/vi/H5v3kku4y6Q/hqdefault.jpg',
          ),
        ],
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'year': year,
        'totalPlays': totalPlays,
        'totalSeconds': totalSeconds,
        'hourBuckets': hourBuckets,
        'topTracks': topTracks.map((WrappedTrackStat t) => t.toJson()).toList(),
        'topArtists':
            topArtists.map((WrappedArtistStat a) => a.toJson()).toList(),
      };

  static ListeningStats fromJson(Map<String, dynamic> map, {int? fallbackYear}) {
    final int resolvedYear =
        (map['year'] as num?)?.toInt() ?? fallbackYear ?? DateTime.now().year;
    final List<dynamic> rawBuckets =
        (map['hourBuckets'] as List<dynamic>?) ?? const <dynamic>[];
    final List<int> buckets = List<int>.generate(4, (int i) {
      if (i < rawBuckets.length && rawBuckets[i] is num) {
        return (rawBuckets[i] as num).toInt();
      }
      return 0;
    });

    final List<WrappedTrackStat> tracks =
        ((map['topTracks'] as List<dynamic>?) ?? const <dynamic>[])
            .whereType<Map<String, dynamic>>()
            .map(WrappedTrackStat.fromJson)
            .where((WrappedTrackStat t) => t.trackId.isNotEmpty)
            .toList();

    final List<WrappedArtistStat> artists =
        ((map['topArtists'] as List<dynamic>?) ?? const <dynamic>[])
            .whereType<Map<String, dynamic>>()
            .map(WrappedArtistStat.fromJson)
            .where((WrappedArtistStat a) => a.artist.trim().isNotEmpty)
            .toList();

    return ListeningStats(
      year: resolvedYear,
      totalPlays: (map['totalPlays'] as num?)?.toInt() ?? 0,
      totalSeconds: (map['totalSeconds'] as num?)?.toInt() ?? 0,
      hourBuckets: buckets,
      topTracks: tracks,
      topArtists: artists,
    );
  }
}
