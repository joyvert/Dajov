import 'package:dajov/features/player/domain/entities/dajov_track.dart';
import 'package:dajov/features/search/data/datasources/invidious_remote_datasource.dart';
import 'package:dajov/features/search/data/datasources/itunes_music_datasource.dart';
import 'package:dajov/features/search/data/datasources/piped_remote_datasource.dart';
import 'package:dajov/features/search/data/datasources/youtube_explode_datasource.dart';
import 'package:dajov/features/search/data/datasources/ytmusic_innertube_datasource.dart';
import 'package:dajov/features/search/domain/entities/search_models.dart';
import 'package:dajov/features/search/domain/repositories/media_source_repository.dart';
import 'package:flutter/foundation.dart';

class MediaSourceRepositoryImpl implements MediaSourceRepository {
  MediaSourceRepositoryImpl({
    required YoutubeExplodeDatasource youtubeDatasource,
    required YtMusicInnerTubeDatasource ytMusicDatasource,
    required ItunesMusicDatasource itunesDatasource,
    required PipedRemoteDatasource pipedDatasource,
    required InvidiousRemoteDatasource invidiousDatasource,
  })  : _youtube = youtubeDatasource,
        _ytMusic = ytMusicDatasource,
        _itunes = itunesDatasource,
        _piped = pipedDatasource,
        _invidious = invidiousDatasource;

  final YoutubeExplodeDatasource _youtube;
  final YtMusicInnerTubeDatasource _ytMusic;
  final ItunesMusicDatasource _itunes;
  final PipedRemoteDatasource _piped;
  final InvidiousRemoteDatasource _invidious;

  static const int _maxCachedManifests = 30;
  final Map<String, ResolvedMediaStreams> _streamCache =
      <String, ResolvedMediaStreams>{};
  final Map<String, DajovTrack> _resolvedTrackCache = <String, DajovTrack>{};

  @override
  Future<List<DajovTrack>> searchTracks(
    String query, {
    SearchFilterType filter = SearchFilterType.all,
    SearchSourceMode preferredSource = SearchSourceMode.youtubeExplode,
  }) async {
    final String trimmed = query.trim();
    if (trimmed.isEmpty) return const <DajovTrack>[];

    // Si el usuario pegó una URL o ID directo de YouTube, resolver al instante.
    final DajovTrack? directTrack =
        await _invidious.resolveDirectYouTubeUrlOrId(trimmed);
    if (directTrack != null) {
      return <DajovTrack>[directTrack];
    }

    if (kIsWeb || preferredSource == SearchSourceMode.pipedApi) {
      return _searchWebAndCatalog(trimmed, filter: filter);
    }

    return _searchNativeYtMusic(trimmed, filter: filter);
  }

  Future<List<DajovTrack>> _searchNativeYtMusic(
    String query, {
    required SearchFilterType filter,
  }) async {
    final Future<List<DajovTrack>> ytMusicFuture = _ytMusic
        .search(query, filter: filter)
        .catchError((Object _) => const <DajovTrack>[]);

    final Future<List<DajovTrack>> itunesFuture =
        filter == SearchFilterType.videos
            ? Future<List<DajovTrack>>.value(const <DajovTrack>[])
            : _itunes
                .search(query, filter: filter, limit: 20)
                .catchError((Object _) => const <DajovTrack>[]);

    final List<List<DajovTrack>> both = await Future.wait<List<DajovTrack>>(
      <Future<List<DajovTrack>>>[ytMusicFuture, itunesFuture],
    );

    final List<DajovTrack> ytMusicHits = both[0];
    final List<DajovTrack> itunesHits = both[1];

    if (ytMusicHits.isNotEmpty || itunesHits.isNotEmpty) {
      return _mergeResults(
        primary: filter == SearchFilterType.artists && itunesHits.isNotEmpty
            ? itunesHits
            : ytMusicHits,
        secondary: filter == SearchFilterType.artists && itunesHits.isNotEmpty
            ? ytMusicHits
            : itunesHits,
      );
    }

    try {
      final List<DajovTrack> ytExplodeHits =
          await _youtube.search(query, filter: filter);
      if (ytExplodeHits.isNotEmpty) return ytExplodeHits;
    } catch (_) {
      // Continuar con Invidious / Piped.
    }

    try {
      final List<DajovTrack> invHits =
          await _invidious.search(query, filter: filter);
      if (invHits.isNotEmpty) return invHits;
    } catch (_) {
      // Continuar con Piped.
    }

    return _piped.search(query, filter: filter);
  }

  Future<List<DajovTrack>> _searchWebAndCatalog(
    String query, {
    required SearchFilterType filter,
  }) async {
    final Future<List<DajovTrack>> invFuture = _invidious
        .search(query, filter: filter)
        .catchError((Object _) => const <DajovTrack>[]);

    final Future<List<DajovTrack>> itunesFuture =
        filter == SearchFilterType.videos
            ? Future<List<DajovTrack>>.value(const <DajovTrack>[])
            : _itunes
                .search(query, filter: filter, limit: 25)
                .catchError((Object _) => const <DajovTrack>[]);

    final List<List<DajovTrack>> both = await Future.wait<List<DajovTrack>>(
      <Future<List<DajovTrack>>>[invFuture, itunesFuture],
    );

    List<DajovTrack> invHits = both[0];
    final List<DajovTrack> itunesHits = both[1];

    if (invHits.isEmpty && itunesHits.isEmpty) {
      try {
        invHits = await _piped.search(query, filter: filter);
      } catch (_) {
        // Ignorar si Piped también falla.
      }
    }

    if (invHits.isNotEmpty || itunesHits.isNotEmpty) {
      // Para búsquedas de artistas o música general, priorizar metadatos limpios
      // de catálogo global enriquecidos con videoIds cuando coincidan.
      if (filter == SearchFilterType.artists && itunesHits.isNotEmpty) {
        return _mergeResults(primary: itunesHits, secondary: invHits);
      }
      if (invHits.isNotEmpty) {
        return _mergeResults(primary: invHits, secondary: itunesHits);
      }
      return itunesHits;
    }

    if (!kIsWeb) {
      return _youtube.search(query, filter: filter);
    }
    return _localFallbackSearch(query);
  }

  List<DajovTrack> _mergeResults({
    required List<DajovTrack> primary,
    required List<DajovTrack> secondary,
  }) {
    final Map<String, String> titleArtistToVideoId = <String, String>{};
    for (final DajovTrack t in <DajovTrack>[...primary, ...secondary]) {
      if (t.videoId != null && t.videoId!.isNotEmpty) {
        final String key = _normalizeKey(t.title, t.artist);
        titleArtistToVideoId.putIfAbsent(key, () => t.videoId!);
      }
    }

    final List<DajovTrack> merged = <DajovTrack>[];
    final Set<String> seenKeys = <String>{};
    final Set<String> seenVideoIds = <String>{};

    void addTrack(DajovTrack raw) {
      final String normKey = _normalizeKey(raw.title, raw.artist);
      final String? matchedVideoId =
          raw.videoId ?? titleArtistToVideoId[normKey];
      final DajovTrack enriched =
          (raw.videoId == null && matchedVideoId != null)
              ? raw.copyWith(id: 'yt-$matchedVideoId', videoId: matchedVideoId)
              : raw;

      if (enriched.videoId != null &&
          enriched.videoId!.isNotEmpty &&
          !seenVideoIds.add(enriched.videoId!)) {
        return;
      }
      if (!seenKeys.add(normKey)) return;
      merged.add(enriched);
    }

    for (final DajovTrack t in primary) {
      addTrack(t);
    }
    for (final DajovTrack t in secondary) {
      addTrack(t);
    }
    return merged;
  }

  static String _normalizeKey(String title, String artist) {
    final String cleanTitle = title
        .toLowerCase()
        .replaceAll(RegExp(r'\([^)]*\)|\[[^\]]*\]'), '')
        .replaceAll(RegExp(r'[^a-z0-9áéíóúüñ]+'), ' ')
        .trim();
    final String cleanArtist = artist
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9áéíóúüñ]+'), ' ')
        .trim();
    return '$cleanTitle::$cleanArtist';
  }

  List<DajovTrack> _localFallbackSearch(String query) {
    final String lower = query.toLowerCase();
    return DajovFeaturedCatalog.showcase.where((DajovTrack t) {
      return t.title.toLowerCase().contains(lower) ||
          t.artist.toLowerCase().contains(lower) ||
          t.album.toLowerCase().contains(lower);
    }).toList(growable: false);
  }

  @override
  Future<DajovTrack> resolvePlayableTrack(DajovTrack track) async {
    if (track.isStreamable) return track;

    final DajovTrack? cached = _resolvedTrackCache[track.id];
    if (cached != null) return cached;

    final String query = '${track.artist} ${track.title} official audio'.trim();
    List<DajovTrack> hits = const <DajovTrack>[];

    if (kIsWeb) {
      try {
        hits = await _invidious.search(query, limit: 3);
      } catch (_) {
        // Continuar con Piped.
      }
      if (hits.isEmpty) {
        try {
          hits = await _piped.search(query, limit: 3);
        } catch (_) {
          // Sin resultados.
        }
      }
    } else {
      try {
        hits = await _ytMusic.search(query, filter: SearchFilterType.songs, limit: 3);
      } catch (_) {
        // Continuar con YouTube Explode.
      }
      if (hits.isEmpty) {
        try {
          hits = await _youtube.search(query, limit: 3);
        } catch (_) {
          // Continuar con Invidious.
        }
      }
      if (hits.isEmpty) {
        try {
          hits = await _invidious.search(query, limit: 3);
        } catch (_) {
          // Sin resultados.
        }
      }
    }

    for (final DajovTrack candidate in hits) {
      if (candidate.videoId != null && candidate.videoId!.isNotEmpty) {
        final DajovTrack resolved = track.copyWith(
          videoId: candidate.videoId,
          hasOfficialVideo: true,
        );
        if (_resolvedTrackCache.length >= 60) {
          _resolvedTrackCache.remove(_resolvedTrackCache.keys.first);
        }
        _resolvedTrackCache[track.id] = resolved;
        return resolved;
      }
    }

    throw StateError(
      'No se encontró un stream reproducible para "${track.title}".',
    );
  }

  @override
  Future<List<String>> getSuggestions(
    String query, {
    SearchSourceMode preferredSource = SearchSourceMode.youtubeExplode,
  }) async {
    final String trimmed = query.trim();
    if (trimmed.isEmpty) return const <String>[];

    if (kIsWeb || preferredSource == SearchSourceMode.pipedApi) {
      final List<List<String>> both = await Future.wait<List<String>>(
        <Future<List<String>>>[
          _invidious
              .getSuggestions(trimmed)
              .catchError((Object _) => const <String>[]),
          _itunes
              .getSuggestions(trimmed)
              .catchError((Object _) => const <String>[]),
        ],
      );
      final Set<String> combined = <String>{...both[0], ...both[1]};
      if (combined.isNotEmpty) {
        return combined.take(8).toList(growable: false);
      }
      return _piped.getSuggestions(trimmed);
    }

    final List<String> ytMusicSuggestions =
        await _ytMusic.getSuggestions(trimmed);
    if (ytMusicSuggestions.isNotEmpty) return ytMusicSuggestions;

    try {
      final List<String> ytSuggestions = await _youtube.getSuggestions(trimmed);
      if (ytSuggestions.isNotEmpty) return ytSuggestions;
    } catch (_) {
      // Continuar con iTunes / Invidious.
    }

    final List<String> itunesSuggestions = await _itunes.getSuggestions(trimmed);
    if (itunesSuggestions.isNotEmpty) return itunesSuggestions;

    return _invidious.getSuggestions(trimmed);
  }

  @override
  ResolvedMediaStreams? getCachedStreams(String videoId) {
    final ResolvedMediaStreams? cached = _streamCache[videoId];
    if (cached == null) return null;
    if (cached.isExpired) {
      _streamCache.remove(videoId);
      return null;
    }
    return cached;
  }

  @override
  Future<ResolvedMediaStreams> resolveStreams(
    String videoId, {
    SearchSourceMode preferredSource = SearchSourceMode.youtubeExplode,
    bool forceRefresh = false,
    bool preferAlternateClient = false,
  }) async {
    if (!forceRefresh && !preferAlternateClient) {
      final ResolvedMediaStreams? cached = getCachedStreams(videoId);
      if (cached != null) return cached;
    }

    final ResolvedMediaStreams resolved = await _fetchStreamsWithFallback(
      videoId,
      preferredSource,
      preferAlternateClient: preferAlternateClient,
    );

    if (_streamCache.length >= _maxCachedManifests) {
      _streamCache.remove(_streamCache.keys.first);
    }
    _streamCache[videoId] = resolved;
    return resolved;
  }

  Future<ResolvedMediaStreams> _fetchStreamsWithFallback(
    String videoId,
    SearchSourceMode preferredSource, {
    bool preferAlternateClient = false,
  }) async {
    if (preferredSource == SearchSourceMode.pipedApi) {
      try {
        return await _piped.resolveStreams(videoId);
      } catch (_) {
        try {
          return await _invidious.resolveStreams(videoId);
        } catch (_) {
          if (!kIsWeb) {
            try {
              return await _ytMusic.resolveStreams(
                videoId,
                preferAlternateClient: preferAlternateClient,
              );
            } catch (_) {
              return _youtube.resolveStreams(videoId);
            }
          }
          rethrow;
        }
      }
    }

    // En nativo (.exe / .apk), priorizar CDN directo firmado para la IP del usuario
    // (YtMusicInnerTube IOS_PRODUCER / VISIONOS) sin corte 403 ni proxies lentos.
    if (!kIsWeb) {
      try {
        return await _ytMusic.resolveStreams(
          videoId,
          preferAlternateClient: preferAlternateClient,
        );
      } catch (_) {
        // Continuar con Invidious / Piped / YoutubeExplode.
      }

      if (preferAlternateClient) {
        try {
          return await _invidious.resolveStreams(videoId);
        } catch (_) {
          // Continuar con Piped / YoutubeExplode.
        }
      }

      try {
        return await _youtube.resolveStreams(videoId);
      } catch (_) {
        // Continuar con Invidious / Piped.
      }
    }

    try {
      return await _invidious.resolveStreams(videoId);
    } catch (_) {
      return _piped.resolveStreams(videoId);
    }
  }

  @override
  Future<List<DajovTrack>> getTrendingTracks({
    SearchSourceMode preferredSource = SearchSourceMode.youtubeExplode,
  }) async {
    try {
      final List<DajovTrack> live = await searchTracks(
        'top hits',
        filter: SearchFilterType.songs,
        preferredSource: preferredSource,
      );
      if (live.isNotEmpty) {
        return live.take(12).toList(growable: false);
      }
    } catch (_) {
      // Fallback limpio al catálogo curado.
    }
    return DajovFeaturedCatalog.showcase;
  }

  @override
  void dispose() {
    _streamCache.clear();
    _resolvedTrackCache.clear();
    _youtube.dispose();
  }
}
