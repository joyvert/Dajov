import 'package:flutter/foundation.dart';

/// Mientras esté en `true`, fuerza la visibilidad de Dajov Wrapped fuera de
/// temporada. En `false`, aparece automáticamente del 10 al 31 de diciembre
/// de cada año y se oculta el 1 de enero, mientras sigue recopilando datos
/// todo el año en segundo plano.
const bool kForceWrappedVisibleForTesting = false;

/// Umbral mínimo de actividad real en la cuenta para desbloquear Dajov Wrapped.
const int kMinUniqueTracksForWrapped = 3;
const int kMinPlaysForWrapped = 5;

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
  });

  final int year;
  final int totalPlays;
  final int totalSeconds;
  final List<WrappedTrackStat> topTracks;
  final List<WrappedArtistStat> topArtists;
  /// 4 franjas: [0] Madrugada (0-5), [1] Mañana (6-11), [2] Tarde (12-17), [3] Noche (18-23)
  final List<int> hourBuckets;
  final List<String> topGenres;

  int get totalMinutes => (totalSeconds / 60).round();
  int get uniqueTracksCount => topTracks.length;
  int get uniqueArtistsCount => topArtists.length;
  bool get hasRealData => totalPlays > 0;
  bool get hasEnoughDataForWrapped =>
      totalPlays >= kMinPlaysForWrapped &&
      uniqueTracksCount >= kMinUniqueTracksForWrapped;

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

  static String canonicalTrackKey({
    required String trackId,
    required String title,
    required String artist,
  }) {
    final String cleanTitle = title
        .toLowerCase()
        .replaceAll(
          RegExp(
            r'\((?:official|audio|video|lyric|lyrics|hd|4k|visualizer)[^)]*\)|\[(?:official|audio|video|lyric|lyrics|hd|4k|visualizer)[^\]]*\]',
            caseSensitive: false,
          ),
          '',
        )
        .replaceAll(RegExp(r'[^a-z0-9áéíóúüñ]+'), ' ')
        .trim();
    final String cleanArtist = artist
        .toLowerCase()
        .split(
          RegExp(r'[,•&/]|\bft\.?\b|\bfeat\.?\b|\bx\b', caseSensitive: false),
        )
        .first
        .replaceAll(RegExp(r'[^a-z0-9áéíóúüñ]+'), ' ')
        .trim();
    if (cleanTitle.isNotEmpty && cleanArtist.isNotEmpty) {
      return '$cleanTitle::$cleanArtist';
    }
    return trackId.trim().toLowerCase();
  }

  /// Fusión idempotente (sin duplicar conteos) entre caché local y respaldo en
  /// la nube de la misma cuenta de usuario.
  static ListeningStats merge(ListeningStats a, ListeningStats b) {
    if (a.totalPlays == 0 && a.totalSeconds == 0) return b;
    if (b.totalPlays == 0 && b.totalSeconds == 0) return a;

    final Map<String, WrappedTrackStat> mergedTracks =
        <String, WrappedTrackStat>{};
    for (final WrappedTrackStat t in a.topTracks) {
      if (t.trackId.isEmpty) continue;
      final String k = canonicalTrackKey(
        trackId: t.trackId,
        title: t.title,
        artist: t.artist,
      );
      final WrappedTrackStat? prev = mergedTracks[k];
      if (prev == null) {
        mergedTracks[k] = t;
      } else {
        final String preferredId =
            prev.trackId.startsWith('yt-') ? prev.trackId : t.trackId;
        mergedTracks[k] = WrappedTrackStat(
          trackId: preferredId,
          title: prev.title.length >= t.title.length ? prev.title : t.title,
          artist: prev.artist,
          artworkUrl: prev.artworkUrl.isNotEmpty ? prev.artworkUrl : t.artworkUrl,
          playCount: prev.playCount + t.playCount,
          totalSeconds: prev.totalSeconds + t.totalSeconds,
          album: prev.album.isNotEmpty ? prev.album : t.album,
          genre: prev.genre.isNotEmpty ? prev.genre : t.genre,
        );
      }
    }
    for (final WrappedTrackStat t in b.topTracks) {
      if (t.trackId.isEmpty) continue;
      final String k = canonicalTrackKey(
        trackId: t.trackId,
        title: t.title,
        artist: t.artist,
      );
      final WrappedTrackStat? prev = mergedTracks[k];
      if (prev == null) {
        mergedTracks[k] = t;
      } else {
        final String preferredId =
            prev.trackId.startsWith('yt-') ? prev.trackId : t.trackId;
        mergedTracks[k] = WrappedTrackStat(
          trackId: preferredId,
          title: prev.title,
          artist: prev.artist,
          artworkUrl: prev.artworkUrl.isNotEmpty ? prev.artworkUrl : t.artworkUrl,
          playCount: prev.playCount >= t.playCount ? prev.playCount : t.playCount,
          totalSeconds: prev.totalSeconds >= t.totalSeconds
              ? prev.totalSeconds
              : t.totalSeconds,
          album: prev.album.isNotEmpty ? prev.album : t.album,
          genre: prev.genre.isNotEmpty ? prev.genre : t.genre,
        );
      }
    }

    final Map<String, WrappedArtistStat> mergedArtists =
        <String, WrappedArtistStat>{};
    for (final WrappedArtistStat art in a.topArtists) {
      final String k = art.artist.trim().toLowerCase();
      if (k.isNotEmpty) mergedArtists[k] = art;
    }
    for (final WrappedArtistStat art in b.topArtists) {
      final String k = art.artist.trim().toLowerCase();
      if (k.isEmpty) continue;
      final WrappedArtistStat? prev = mergedArtists[k];
      if (prev == null) {
        mergedArtists[k] = art;
      } else {
        mergedArtists[k] = prev.copyWith(
          playCount:
              prev.playCount >= art.playCount ? prev.playCount : art.playCount,
          totalSeconds: prev.totalSeconds >= art.totalSeconds
              ? prev.totalSeconds
              : art.totalSeconds,
          artworkUrl:
              prev.artworkUrl.isNotEmpty ? prev.artworkUrl : art.artworkUrl,
          topSongTitle: prev.topSongTitle.isNotEmpty
              ? prev.topSongTitle
              : art.topSongTitle,
        );
      }
    }

    final List<int> buckets = List<int>.generate(4, (int i) {
      final int va = i < a.hourBuckets.length ? a.hourBuckets[i] : 0;
      final int vb = i < b.hourBuckets.length ? b.hourBuckets[i] : 0;
      return va >= vb ? va : vb;
    });

    final List<WrappedTrackStat> sortedTracks = mergedTracks.values.toList()
      ..sort((WrappedTrackStat x, WrappedTrackStat y) {
        final int bySeconds = y.totalSeconds.compareTo(x.totalSeconds);
        if (bySeconds != 0) return bySeconds;
        return y.playCount.compareTo(x.playCount);
      });

    final List<WrappedArtistStat> sortedArtists = mergedArtists.values.toList()
      ..sort((WrappedArtistStat x, WrappedArtistStat y) {
        final int bySeconds = y.totalSeconds.compareTo(x.totalSeconds);
        if (bySeconds != 0) return bySeconds;
        return y.playCount.compareTo(x.playCount);
      });

    int sumPlays = 0;
    int sumSeconds = 0;
    for (final WrappedTrackStat t in sortedTracks) {
      sumPlays += t.playCount;
      sumSeconds += t.totalSeconds;
    }

    final int maxPlays = a.totalPlays >= b.totalPlays ? a.totalPlays : b.totalPlays;
    final int maxSecs =
        a.totalSeconds >= b.totalSeconds ? a.totalSeconds : b.totalSeconds;

    return ListeningStats(
      year: a.year,
      totalPlays: maxPlays >= sumPlays ? maxPlays : sumPlays,
      totalSeconds: maxSecs >= sumSeconds ? maxSecs : sumSeconds,
      hourBuckets: buckets,
      topGenres: a.topGenres.isNotEmpty ? a.topGenres : b.topGenres,
      topTracks: sortedTracks,
      topArtists: sortedArtists,
    );
  }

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
            .toList()
          ..sort((WrappedTrackStat x, WrappedTrackStat y) {
            final int bySeconds = y.totalSeconds.compareTo(x.totalSeconds);
            if (bySeconds != 0) return bySeconds;
            return y.playCount.compareTo(x.playCount);
          });

    final List<WrappedArtistStat> artists =
        ((map['topArtists'] as List<dynamic>?) ?? const <dynamic>[])
            .whereType<Map<String, dynamic>>()
            .map(WrappedArtistStat.fromJson)
            .where((WrappedArtistStat a) => a.artist.trim().isNotEmpty)
            .toList()
          ..sort((WrappedArtistStat x, WrappedArtistStat y) {
            final int bySeconds = y.totalSeconds.compareTo(x.totalSeconds);
            if (bySeconds != 0) return bySeconds;
            return y.playCount.compareTo(x.playCount);
          });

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
