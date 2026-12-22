import 'package:flutter/foundation.dart';

/// Mientras esté en `true`, fuerza la visibilidad de Dajov Wrapped fuera de
/// temporada. En `false`, aparece automáticamente del 10 al 31 de diciembre
/// de cada año y se oculta el 1 de enero, mientras sigue recopilando datos
/// todo el año en segundo plano.
const bool kForceWrappedVisibleForTesting = false;

bool isDajovWrappedSeasonActive([DateTime? now]) {
  if (kForceWrappedVisibleForTesting) return true;
  final DateTime current = now ?? DateTime.now();
  return current.month == 12 && current.day >= 10 && current.day <= 31;
}

@immutable
class WrappedTrackStat {
  const WrappedTrackStat({
    required this.trackId,
    required this.title,
    required this.artist,
    required this.artworkUrl,
    required this.playCount,
    required this.totalSeconds,
    this.album = '',
    this.genre = '',
  });

  final String trackId;
  final String title;
  final String artist;
  final String artworkUrl;
  final int playCount;
  final int totalSeconds;
  final String album;
  final String genre;

  int get totalMinutes => (totalSeconds / 60).round();

  WrappedTrackStat copyWith({
    int? playCount,
    int? totalSeconds,
    String? artworkUrl,
    String? title,
    String? artist,
    String? album,
    String? genre,
  }) {
    return WrappedTrackStat(
      trackId: trackId,
      title: title ?? this.title,
      artist: artist ?? this.artist,
      artworkUrl: artworkUrl ?? this.artworkUrl,
      playCount: playCount ?? this.playCount,
      totalSeconds: totalSeconds ?? this.totalSeconds,
      album: album ?? this.album,
      genre: genre ?? this.genre,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'trackId': trackId,
        'title': title,
        'artist': artist,
        'artworkUrl': artworkUrl,
        'playCount': playCount,
        'totalSeconds': totalSeconds,
        'album': album,
        'genre': genre,
      };

  static WrappedTrackStat fromJson(Map<String, dynamic> map) {
    return WrappedTrackStat(
      trackId: (map['trackId'] as String?) ?? '',
      title: (map['title'] as String?) ?? 'Canción',
      artist: (map['artist'] as String?) ?? 'Artista',
      artworkUrl: (map['artworkUrl'] as String?) ?? '',
      playCount: (map['playCount'] as num?)?.toInt() ?? 0,
      totalSeconds: (map['totalSeconds'] as num?)?.toInt() ?? 0,
      album: (map['album'] as String?) ?? '',
      genre: (map['genre'] as String?) ?? '',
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
    this.topSongTitle = '',
  });

  final String artist;
  final int playCount;
  final int totalSeconds;
  final String artworkUrl;
  final String topSongTitle;

  int get totalMinutes => (totalSeconds / 60).round();

  WrappedArtistStat copyWith({
    int? playCount,
    int? totalSeconds,
    String? artworkUrl,
    String? topSongTitle,
  }) {
    return WrappedArtistStat(
      artist: artist,
      playCount: playCount ?? this.playCount,
      totalSeconds: totalSeconds ?? this.totalSeconds,
      artworkUrl: artworkUrl ?? this.artworkUrl,
      topSongTitle: topSongTitle ?? this.topSongTitle,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'artist': artist,
        'playCount': playCount,
        'totalSeconds': totalSeconds,
        'artworkUrl': artworkUrl,
        'topSongTitle': topSongTitle,
      };

  static WrappedArtistStat fromJson(Map<String, dynamic> map) {
    return WrappedArtistStat(
      artist: (map['artist'] as String?) ?? 'Artista',
      playCount: (map['playCount'] as num?)?.toInt() ?? 0,
      totalSeconds: (map['totalSeconds'] as num?)?.toInt() ?? 0,
      artworkUrl: (map['artworkUrl'] as String?) ?? '',
      topSongTitle: (map['topSongTitle'] as String?) ?? '',
    );
  }
}

@immutable
class WrappedAlbumStat {
  const WrappedAlbumStat({
    required this.title,
    required this.artist,
    required this.artworkUrl,
    required this.playCount,
    required this.totalSeconds,
  });

  final String title;
  final String artist;
  final String artworkUrl;
  final int playCount;
  final int totalSeconds;

  int get totalMinutes => (totalSeconds / 60).round();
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
    this.topGenres = const <String>[],
    this.isDemo = false,
  });

  final int year;
  final int totalPlays;
  final int totalSeconds;
  final List<WrappedTrackStat> topTracks;
  final List<WrappedArtistStat> topArtists;
  /// 4 franjas: [0] Madrugada (0-5), [1] Mañana (6-11), [2] Tarde (12-17), [3] Noche (18-23)
  final List<int> hourBuckets;
  final List<String> topGenres;
  final bool isDemo;

  int get totalMinutes => (totalSeconds / 60).round();
  int get uniqueTracksCount => topTracks.length;
  int get uniqueArtistsCount => topArtists.length;
  bool get hasRealData => !isDemo && totalPlays > 0;

  List<String> get effectiveTopGenres {
    if (topGenres.isNotEmpty) return topGenres;
    final Map<String, int> counts = <String, int>{};
    for (final WrappedTrackStat t in topTracks) {
      final String g = t.genre.trim();
      if (g.isNotEmpty && g.toLowerCase() != 'todo') {
        counts[g] = (counts[g] ?? 0) + (t.playCount > 0 ? t.playCount : 1);
      }
    }
    final List<MapEntry<String, int>> sorted = counts.entries.toList()
      ..sort(
        (MapEntry<String, int> a, MapEntry<String, int> b) =>
            b.value.compareTo(a.value),
      );
    if (sorted.isNotEmpty) {
      return sorted.take(5).map((MapEntry<String, int> e) => e.key).toList();
    }
    return const <String>[
      'Electropop',
      'Urbano latino',
      'Pop global',
      'Synthwave',
      'Rock alternativo',
    ];
  }

  List<WrappedAlbumStat> get topAlbums {
    final Map<String, WrappedAlbumStat> grouped = <String, WrappedAlbumStat>{};
    for (final WrappedTrackStat t in topTracks) {
      final String rawAlbum = t.album.trim();
      final String albumTitle =
          (rawAlbum.isEmpty || rawAlbum.toLowerCase() == 'dajov hd')
              ? '${t.title} • Single'
              : rawAlbum;
      final String key = albumTitle.toLowerCase();
      final WrappedAlbumStat? prev = grouped[key];
      grouped[key] = prev == null
          ? WrappedAlbumStat(
              title: albumTitle,
              artist: t.artist,
              artworkUrl: t.artworkUrl,
              playCount: t.playCount,
              totalSeconds: t.totalSeconds,
            )
          : WrappedAlbumStat(
              title: prev.title,
              artist: prev.artist,
              artworkUrl:
                  prev.artworkUrl.isNotEmpty ? prev.artworkUrl : t.artworkUrl,
              playCount: prev.playCount + t.playCount,
              totalSeconds: prev.totalSeconds + t.totalSeconds,
            );
    }
    final List<WrappedAlbumStat> list = grouped.values.toList()
      ..sort((WrappedAlbumStat a, WrappedAlbumStat b) =>
          b.totalSeconds.compareTo(a.totalSeconds));
    return list.take(5).toList(growable: false);
  }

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
        return 'Alquimista de Madrugada';
      case 1:
        return 'Impulso Solar';
      case 2:
        return 'Frecuencia de Atardecer';
      default:
        return 'Magnetismo Nocturno';
    }
  }

  String get archetypeDescription {
    switch (dominantBucketIndex) {
      case 0:
        return 'Melodías hipnóticas cuando la ciudad duerme y cada nota suena el doble de intensa.';
      case 1:
        return 'Arrancas el día con energía pura y conviertes cada mañana en tu escenario principal.';
      case 2:
        return 'Tu química musical explota a media tarde con ritmos que no dejan caer el ánimo.';
      default:
        return 'Cuando cae la noche tus audífonos desbloquean tu verdadera dimensión sonora.';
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
        totalPlays: 1420,
        totalSeconds: 16881 * 60,
        isDemo: true,
        hourBuckets: const <int>[180, 240, 390, 610],
        topGenres: const <String>[
          'Electropop',
          'Urbano latino',
          'Synthwave',
          'Pop rap',
          'Indie alternativo',
        ],
        topTracks: const <WrappedTrackStat>[
          WrappedTrackStat(
            trackId: '4NRXx6U8ABQ',
            title: 'Blinding Lights',
            artist: 'The Weeknd',
            album: 'After Hours',
            genre: 'Synthwave',
            artworkUrl: 'https://i.ytimg.com/vi/4NRXx6U8ABQ/hqdefault.jpg',
            playCount: 94,
            totalSeconds: 94 * 200,
          ),
          WrappedTrackStat(
            trackId: '_ovdm2yX4MA',
            title: 'Levels',
            artist: 'Avicii',
            album: 'True • EDM Classics',
            genre: 'Electropop',
            artworkUrl: 'https://i.ytimg.com/vi/_ovdm2yX4MA/hqdefault.jpg',
            playCount: 78,
            totalSeconds: 78 * 198,
          ),
          WrappedTrackStat(
            trackId: 'H5v3kku4y6Q',
            title: 'As It Was',
            artist: 'Harry Styles',
            album: "Harry's House",
            genre: 'Pop global',
            artworkUrl: 'https://i.ytimg.com/vi/H5v3kku4y6Q/hqdefault.jpg',
            playCount: 65,
            totalSeconds: 65 * 167,
          ),
          WrappedTrackStat(
            trackId: 'Cr8K88UcO0s',
            title: 'Tití Me Preguntó',
            artist: 'Bad Bunny',
            album: 'Un Verano Sin Ti',
            genre: 'Urbano latino',
            artworkUrl: 'https://i.ytimg.com/vi/Cr8K88UcO0s/hqdefault.jpg',
            playCount: 57,
            totalSeconds: 57 * 243,
          ),
          WrappedTrackStat(
            trackId: 'a5uQMwRMHcs',
            title: 'Instant Crush',
            artist: 'Daft Punk',
            album: 'Random Access Memories',
            genre: 'Electropop',
            artworkUrl: 'https://i.ytimg.com/vi/a5uQMwRMHcs/hqdefault.jpg',
            playCount: 49,
            totalSeconds: 49 * 337,
          ),
        ],
        topArtists: const <WrappedArtistStat>[
          WrappedArtistStat(
            artist: 'The Weeknd',
            playCount: 286,
            totalSeconds: 959 * 60,
            artworkUrl: 'https://i.ytimg.com/vi/4NRXx6U8ABQ/hqdefault.jpg',
            topSongTitle: 'Blinding Lights',
          ),
          WrappedArtistStat(
            artist: 'Avicii',
            playCount: 214,
            totalSeconds: 712 * 60,
            artworkUrl: 'https://i.ytimg.com/vi/_ovdm2yX4MA/hqdefault.jpg',
            topSongTitle: 'Levels',
          ),
          WrappedArtistStat(
            artist: 'Bad Bunny',
            playCount: 178,
            totalSeconds: 640 * 60,
            artworkUrl: 'https://i.ytimg.com/vi/Cr8K88UcO0s/hqdefault.jpg',
            topSongTitle: 'Tití Me Preguntó',
          ),
          WrappedArtistStat(
            artist: 'Daft Punk',
            playCount: 142,
            totalSeconds: 518 * 60,
            artworkUrl: 'https://i.ytimg.com/vi/a5uQMwRMHcs/hqdefault.jpg',
            topSongTitle: 'Instant Crush',
          ),
          WrappedArtistStat(
            artist: 'Harry Styles',
            playCount: 119,
            totalSeconds: 410 * 60,
            artworkUrl: 'https://i.ytimg.com/vi/H5v3kku4y6Q/hqdefault.jpg',
            topSongTitle: 'As It Was',
          ),
        ],
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'year': year,
        'totalPlays': totalPlays,
        'totalSeconds': totalSeconds,
        'hourBuckets': hourBuckets,
        'topGenres': topGenres,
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

    final List<String> genres =
        ((map['topGenres'] as List<dynamic>?) ?? const <dynamic>[])
            .whereType<String>()
            .where((String s) => s.trim().isNotEmpty)
            .toList();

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
      topGenres: genres,
      topTracks: tracks,
      topArtists: artists,
    );
  }
}
