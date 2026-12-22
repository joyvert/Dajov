import 'dart:async';
import 'dart:math' as math;

import 'package:dajov/core/network/dio_provider.dart';
import 'package:dajov/features/library/domain/entities/dajov_album.dart';
import 'package:dajov/features/library/presentation/providers/albums_provider.dart';
import 'package:dajov/features/player/domain/entities/dajov_track.dart';
import 'package:dajov/features/player/presentation/providers/player_ui_provider.dart';
import 'package:dajov/features/search/data/datasources/invidious_remote_datasource.dart';
import 'package:dajov/features/search/data/datasources/itunes_music_datasource.dart';
import 'package:dajov/features/search/data/datasources/ytmusic_innertube_datasource.dart';
import 'package:dajov/features/search/domain/entities/search_models.dart';
import 'package:dajov/features/wrapped/domain/entities/listening_stats.dart';
import 'package:dajov/features/wrapped/presentation/providers/listening_stats_provider.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

@immutable
class HomeRecommendationsState {
  const HomeRecommendationsState({
    required this.tracks,
    this.dynamicMixes = const <DajovAlbum>[],
    this.dynamicAlbums = const <DajovAlbum>[],
    this.isRefreshing = false,
    this.isLoadingMore = false,
    this.activeGenre = 'Todo',
    this.batchId = 0,
  });

  final List<DajovTrack> tracks;
  final List<DajovAlbum> dynamicMixes;
  final List<DajovAlbum> dynamicAlbums;
  final bool isRefreshing;
  final bool isLoadingMore;
  final String activeGenre;
  final int batchId;

  HomeRecommendationsState copyWith({
    List<DajovTrack>? tracks,
    List<DajovAlbum>? dynamicMixes,
    List<DajovAlbum>? dynamicAlbums,
    bool? isRefreshing,
    bool? isLoadingMore,
    String? activeGenre,
    int? batchId,
  }) {
    return HomeRecommendationsState(
      tracks: tracks ?? this.tracks,
      dynamicMixes: dynamicMixes ?? this.dynamicMixes,
      dynamicAlbums: dynamicAlbums ?? this.dynamicAlbums,
      isRefreshing: isRefreshing ?? this.isRefreshing,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      activeGenre: activeGenre ?? this.activeGenre,
      batchId: batchId ?? this.batchId,
    );
  }
}

class _CachedGenreBundle {
  const _CachedGenreBundle({
    required this.tracks,
    required this.mixes,
    required this.albums,
    required this.updatedAt,
  });

  final List<DajovTrack> tracks;
  final List<DajovAlbum> mixes;
  final List<DajovAlbum> albums;
  final DateTime updatedAt;
}

class _UserTasteVector {
  const _UserTasteVector({
    required this.artistWeights,
    required this.recentKeys,
    required this.preferredDurationSec,
  });

  final Map<String, double> artistWeights;
  final Set<String> recentKeys;
  final int preferredDurationSec;
}

class HomeRecommendationsNotifier extends Notifier<HomeRecommendationsState> {
  final math.Random _random = math.Random();
  int _generation = 0;

  final Set<String> _seenSessionKeys = <String>{};
  final Map<String, _CachedGenreBundle> _genreCache =
      <String, _CachedGenreBundle>{};
  final Map<String, Set<String>> _usedSeedsByGenre = <String, Set<String>>{};

  static const int _targetTracksPerBatch = 40;
  static const int _maxTracksInGenreFeed = 120;

  static const Map<String, List<String>> _genreSeeds = <String, List<String>>{
    'Urbano': <String>[
      'feid',
      'bad bunny',
      'rauw alejandro',
      'karol g',
      'mora',
      'myke towers',
      'quevedo',
      'eladio carrion',
      'young miko',
      'ryan castro',
      'blessd',
      'jhayco',
      'saiko',
      'cris mj',
      'sech',
      'trueno',
      'bizarrap',
      'alvaro diaz',
      'tainy',
      'danny ocean',
      'ozuna',
      'j balvin',
      'daddy yankee',
      'don omar',
      'wisin y yandel',
      'nicki nicole',
      'tiago pzk',
      'arcangel',
    ],
    'Pop': <String>[
      'the weeknd',
      'dua lipa',
      'billie eilish',
      'bruno mars',
      'sabrina carpenter',
      'taylor swift',
      'ariana grande',
      'olivia rodrigo',
      'sza',
      'harry styles',
      'charli xcx',
      'tate mcrae',
      'chappell roan',
      'benson boone',
      'gracie abrams',
      'miley cyrus',
      'lady gaga',
      'shawn mendes',
      'doja cat',
      'troye sivan',
      'post malone',
      'justin bieber',
      'katy perry',
      'adele',
      'ed sheeran',
      'rihanna',
    ],
    'Rock': <String>[
      'arctic monkeys',
      'soda stereo',
      'coldplay',
      'linkin park',
      'red hot chili peppers',
      'nirvana',
      'tame impala',
      'imagine dragons',
      'the strokes',
      'muse',
      'foo fighters',
      'radiohead',
      'green day',
      'paramore',
      'enjambre',
      'zoe',
      'caifanes',
      'heroes del silencio',
      'gorillaz',
      'the killers',
      'system of a down',
      'metallica',
      'cerati',
      'blink 182',
      'evanescence',
      'audoslave',
    ],
    'Electrónica': <String>[
      'daft punk',
      'avicii',
      'calvin harris',
      'fred again',
      'kygo',
      'martin garrix',
      'disclosure',
      'rufus du sol',
      'alan walker',
      'david guetta',
      'skrillex',
      'peggy gou',
      'dom dolla',
      'john summit',
      'fisher',
      'swedish house mafia',
      'alesso',
      'zedd',
      'tiesto',
      'porter robinson',
      'odesza',
      'flume',
      'deadmau5',
      'marshmello',
    ],
    'Hip-Hop': <String>[
      'kendrick lamar',
      'travis scott',
      'drake',
      'canserbero',
      'metro boomin',
      'j cole',
      'eminem',
      'kanye west',
      'residente',
      'tyler the creator',
      'future',
      '21 savage',
      'duki',
      'wos',
      'milo j',
      'don toliver',
      'playboi carti',
      'nas',
      'lil uzi vert',
      '50 cent',
      'snoop dogg',
      'tupac',
      'mac miller',
      'a\$ap rocky',
    ],
    'Latino': <String>[
      'romeo santos',
      'marc anthony',
      'juan luis guerra',
      'shakira',
      'camilo',
      'sebastian yatra',
      'manuel turizo',
      'aventura',
      'carlos vives',
      'natalia lafourcade',
      'luis fonsi',
      'grupo frontera',
      'peso pluma',
      'morat',
      'mon laferte',
      'fonseca',
      'ruben blades',
      'hector lavoe',
      'juanes',
      'alejandro sanz',
      'prince royce',
      'carin leon',
      'christian nodal',
      'selena',
    ],
    'Clásicos': <String>[
      'queen',
      'michael jackson',
      'guns n roses',
      'fleetwood mac',
      'pink floyd',
      'the beatles',
      'oasis',
      'mana',
      'luis miguel',
      'jose jose',
      'juan gabriel',
      'bee gees',
      'elton john',
      'prince',
      'david bowie',
      'bon jovi',
      'eagles',
      'toto',
      'abBA',
      'a-ha',
      'ac dc',
      'phil collins',
      'billy joel',
      'dire straits',
      'depeche mode',
      'the police',
    ],
  };

  @override
  HomeRecommendationsState build() {
    final List<DajovTrack> shuffledInitial =
        List<DajovTrack>.from(DajovFeaturedCatalog.showcase)..shuffle(_random);

    Future<void>.microtask(() => refresh(genre: 'Todo'));

    return HomeRecommendationsState(
      tracks: List<DajovTrack>.unmodifiable(shuffledInitial),
      isRefreshing: true,
      activeGenre: 'Todo',
      batchId: 1,
    );
  }

  Future<void> refresh({
    String? genre,
    bool forceFresh = false,
  }) async {
    final String targetGenre = genre ?? state.activeGenre;
    if (targetGenre == 'Tus álbumes') return;

    final int token = ++_generation;
    final _CachedGenreBundle? cached = _genreCache[targetGenre];
    final bool hasUsableCache = cached != null && cached.tracks.length >= 16;
    final bool hasFreshCache = hasUsableCache &&
        DateTime.now().difference(cached.updatedAt) <
            const Duration(minutes: 4);

    if (hasUsableCache && !forceFresh) {
      state = state.copyWith(
        tracks: cached.tracks,
        dynamicMixes: cached.mixes,
        dynamicAlbums: cached.albums,
        activeGenre: targetGenre,
        isRefreshing: !hasFreshCache,
        isLoadingMore: false,
      );
      if (hasFreshCache) {
        return;
      }
    } else {
      state = state.copyWith(
        tracks: (forceFresh && state.activeGenre == targetGenre)
            ? state.tracks
            : const <DajovTrack>[],
        dynamicMixes: (forceFresh && state.activeGenre == targetGenre)
            ? state.dynamicMixes
            : const <DajovAlbum>[],
        dynamicAlbums: (forceFresh && state.activeGenre == targetGenre)
            ? state.dynamicAlbums
            : const <DajovAlbum>[],
        activeGenre: targetGenre,
        isRefreshing: true,
        isLoadingMore: false,
      );
    }

    final List<DajovTrack> fetched = await _fetchSmartBatch(
      targetGenre,
      seedCount: 8,
      excludeKeys: forceFresh ? _seenSessionKeys : const <String>{},
    );

    if (!ref.mounted || token != _generation) return;

    final List<DajovTrack> finalTracks = fetched.length >= 12
        ? fetched
        : _mergeUnique(<DajovTrack>[
            ...fetched,
            ..._fallbackTracksFor(targetGenre),
          ]);

    for (final DajovTrack t in finalTracks) {
      _seenSessionKeys.add(_trackKey(t));
    }
    if (_seenSessionKeys.length > 600) {
      final List<String> keep =
          _seenSessionKeys.skip(_seenSessionKeys.length - 360).toList();
      _seenSessionKeys
        ..clear()
        ..addAll(keep);
    }

    final Set<String> staticCoverUrls = _collectStaticCoversFor(targetGenre);
    final int nextBatch = state.batchId + 1;
    final List<DajovAlbum> mixes = _buildDynamicMixes(
      genre: targetGenre,
      tracks: finalTracks,
      batchSeed: nextBatch,
      avoidCovers: staticCoverUrls,
    );
    final List<DajovAlbum> albums = _buildDynamicAlbums(
      genre: targetGenre,
      tracks: finalTracks,
      batchSeed: nextBatch,
      avoidCovers: <String>{
        ...staticCoverUrls,
        for (final DajovAlbum m in mixes)
          if (m.coverUrl != null) m.coverUrl!,
      },
    );

    _genreCache[targetGenre] = _CachedGenreBundle(
      tracks: List<DajovTrack>.unmodifiable(finalTracks),
      mixes: List<DajovAlbum>.unmodifiable(mixes),
      albums: List<DajovAlbum>.unmodifiable(albums),
      updatedAt: DateTime.now(),
    );

    state = state.copyWith(
      tracks: List<DajovTrack>.unmodifiable(finalTracks),
      dynamicMixes: List<DajovAlbum>.unmodifiable(mixes),
      dynamicAlbums: List<DajovAlbum>.unmodifiable(albums),
      isRefreshing: false,
      isLoadingMore: false,
      activeGenre: targetGenre,
      batchId: nextBatch,
    );
  }

  Future<void> loadMore() async {
    final String targetGenre = state.activeGenre;
    if (targetGenre == 'Tus álbumes' ||
        state.isRefreshing ||
        state.isLoadingMore ||
        state.tracks.length >= _maxTracksInGenreFeed) {
      return;
    }

    final int token = ++_generation;
    state = state.copyWith(isLoadingMore: true);

    final Set<String> currentKeys = <String>{
      ..._seenSessionKeys,
      for (final DajovTrack t in state.tracks) _trackKey(t),
    };

    final List<DajovTrack> extra = await _fetchSmartBatch(
      targetGenre,
      seedCount: 7,
      excludeKeys: currentKeys,
    );

    if (!ref.mounted || token != _generation) return;

    final List<DajovTrack> merged = _mergeUnique(<DajovTrack>[
      ...state.tracks,
      ...extra,
    ]).take(_maxTracksInGenreFeed).toList(growable: false);

    for (final DajovTrack t in extra) {
      _seenSessionKeys.add(_trackKey(t));
    }

    final Set<String> staticCoverUrls = _collectStaticCoversFor(targetGenre);
    final int nextBatch = state.batchId + 1;
    final List<DajovAlbum> mixes = _buildDynamicMixes(
      genre: targetGenre,
      tracks: merged,
      batchSeed: nextBatch,
      avoidCovers: staticCoverUrls,
    );
    final List<DajovAlbum> albums = _buildDynamicAlbums(
      genre: targetGenre,
      tracks: merged,
      batchSeed: nextBatch,
      avoidCovers: <String>{
        ...staticCoverUrls,
        for (final DajovAlbum m in mixes)
          if (m.coverUrl != null) m.coverUrl!,
      },
    );

    _genreCache[targetGenre] = _CachedGenreBundle(
      tracks: List<DajovTrack>.unmodifiable(merged),
      mixes: List<DajovAlbum>.unmodifiable(mixes),
      albums: List<DajovAlbum>.unmodifiable(albums),
      updatedAt: DateTime.now(),
    );

    state = state.copyWith(
      tracks: List<DajovTrack>.unmodifiable(merged),
      dynamicMixes: List<DajovAlbum>.unmodifiable(mixes),
      dynamicAlbums: List<DajovAlbum>.unmodifiable(albums),
      isLoadingMore: false,
      batchId: nextBatch,
    );
  }

  Future<List<DajovTrack>> _fetchSmartBatch(
    String targetGenre, {
    required int seedCount,
    required Set<String> excludeKeys,
  }) async {
    final _UserTasteVector taste = _buildUserTasteVector(targetGenre);
    final List<({String query, String genre})> seeds = _pickSmartSeeds(
      targetGenre,
      count: seedCount,
      taste: taste,
    );

    final ItunesMusicDatasource itunes = ItunesMusicDatasource(
      dio: ref.read(dioProvider),
    );
    final YtMusicInnerTubeDatasource? ytMusic = kIsWeb
        ? null
        : YtMusicInnerTubeDatasource(dio: ref.read(dioProvider));
    final InvidiousRemoteDatasource? invidious = kIsWeb
        ? InvidiousRemoteDatasource(dio: ref.read(dioProvider))
        : null;

    final List<Future<List<DajovTrack>>> tasks =
        <Future<List<DajovTrack>>>[];

    for (int i = 0; i < seeds.length; i++) {
      final ({String query, String genre}) seed = seeds[i];
      tasks.add(
        itunes
            .search(seed.query, filter: SearchFilterType.songs, limit: 18)
            .then(
              (List<DajovTrack> list) => list
                  .map((DajovTrack t) => _decorateTrack(t, seed.genre))
                  .toList(growable: false),
            )
            .catchError((Object _) => const <DajovTrack>[]),
      );

      if (ytMusic != null && i < 3) {
        tasks.add(
          ytMusic
              .search(seed.query, filter: SearchFilterType.songs, limit: 14)
              .then(
                (List<DajovTrack> list) => list
                    .map((DajovTrack t) => _decorateTrack(t, seed.genre))
                    .toList(growable: false),
              )
              .catchError((Object _) => const <DajovTrack>[]),
        );
      } else if (invidious != null && i < 2) {
        tasks.add(
          invidious
              .search(seed.query, filter: SearchFilterType.songs, limit: 10)
              .timeout(
                const Duration(seconds: 4),
                onTimeout: () => const <DajovTrack>[],
              )
              .then(
                (List<DajovTrack> list) => list
                    .map((DajovTrack t) => _decorateTrack(t, seed.genre))
                    .toList(growable: false),
              )
              .catchError((Object _) => const <DajovTrack>[]),
        );
      }
    }

    final List<List<DajovTrack>> batches = await Future.wait(tasks);
    final Map<String, DajovTrack> uniqueByKey = <String, DajovTrack>{};
    final Map<String, String> knownVideoIds = <String, String>{};

    for (final List<DajovTrack> batch in batches) {
      for (final DajovTrack t in batch) {
        if (t.videoId != null && t.videoId!.isNotEmpty) {
          knownVideoIds.putIfAbsent(_trackKey(t), () => t.videoId!);
        }
      }
    }

    for (final List<DajovTrack> batch in batches) {
      for (final DajovTrack raw in batch) {
        if (raw.duration != Duration.zero &&
            (raw.duration.inSeconds < 65 || raw.duration.inSeconds > 540)) {
          continue;
        }
        final String key = _trackKey(raw);
        final String? matchedVideoId = raw.videoId ?? knownVideoIds[key];
        final DajovTrack enriched =
            (raw.videoId == null && matchedVideoId != null)
                ? raw.copyWith(id: 'yt-$matchedVideoId', videoId: matchedVideoId)
                : raw;

        final DajovTrack? existing = uniqueByKey[key];
        if (existing == null) {
          uniqueByKey[key] = enriched;
        } else {
          // Preferir portada 600x600 limpia de estudio combinada con videoId si existe.
          final bool preferNewArt = (existing.artworkUrl == null ||
                  existing.artworkUrl!.contains('ytimg.com')) &&
              (enriched.artworkUrl != null &&
                  !enriched.artworkUrl!.contains('ytimg.com'));
          uniqueByKey[key] = existing.copyWith(
            videoId: existing.videoId ?? enriched.videoId,
            artworkUrl: preferNewArt ? enriched.artworkUrl : existing.artworkUrl,
            duration: existing.duration > Duration.zero
                ? existing.duration
                : enriched.duration,
          );
        }
      }
    }

    final int hour = DateTime.now().hour;
    final List<({DajovTrack track, double score})> scored =
        uniqueByKey.entries.map((MapEntry<String, DajovTrack> e) {
      final DajovTrack t = e.value;
      final String primaryArtist = _primaryArtistKey(t.artist);
      double score = _random.nextDouble() * 2.8;

      // 1. Novedad en la sesión actual
      if (!excludeKeys.contains(e.key)) {
        score += 6.0;
      }
      if (taste.recentKeys.contains(e.key)) {
        score -= 2.5;
      }

      // 2. Vector de afinidad con los gustos del usuario
      for (final MapEntry<String, double> entry in taste.artistWeights.entries) {
        if (primaryArtist.contains(entry.key) ||
            entry.key.contains(primaryArtist)) {
          score += entry.value.clamp(0.8, 4.0);
          break;
        }
      }

      // 3. Afinidad de duración y contexto horario
      if (t.duration > Duration.zero) {
        final int diffSec =
            (t.duration.inSeconds - taste.preferredDurationSec).abs();
        if (diffSec <= 45) score += 1.1;
        if (hour >= 20 || hour <= 4) {
          // Noche: ligero impulso a temas atmosféricos/medios
          if (t.duration.inSeconds >= 175 && t.duration.inSeconds <= 300) {
            score += 0.7;
          }
        } else {
          // Día/Tarde: ligero impulso a temas dinámicos y concisos
          if (t.duration.inSeconds >= 135 && t.duration.inSeconds <= 235) {
            score += 0.7;
          }
        }
      }

      // 4. Calidad multimedia (videoId + portada HD)
      if (t.isStreamable) score += 1.4;
      if (t.artworkUrl != null && t.artworkUrl!.isNotEmpty) score += 1.0;

      return (track: t, score: score);
    }).toList()
          ..sort(
            (
              ({DajovTrack track, double score}) a,
              ({DajovTrack track, double score}) b,
            ) =>
                b.score.compareTo(a.score),
          );

    // Round-robin estricto por artista y portada para máxima variedad visual y musical.
    return _interleaveRoundRobinByArtist(
      scored.map((({DajovTrack track, double score}) item) => item.track),
      targetCount: _targetTracksPerBatch,
    );
  }

  /// Intercala en rondas (`1ra canción de cada artista`, luego `2da canción de
  /// cada artista`, etc.) para que las primeras 20+ tarjetas sean de artistas
  /// y portadas completamente diferentes.
  List<DajovTrack> _interleaveRoundRobinByArtist(
    Iterable<DajovTrack> ranked, {
    required int targetCount,
  }) {
    final Map<String, List<DajovTrack>> buckets = <String, List<DajovTrack>>{};
    final List<String> artistOrder = <String>[];

    for (final DajovTrack track in ranked) {
      final String key = _primaryArtistKey(track.artist);
      final List<DajovTrack>? bucket = buckets[key];
      if (bucket == null) {
        buckets[key] = <DajovTrack>[track];
        artistOrder.add(key);
      } else if (bucket.length < 4) {
        // Evitar portadas idénticas consecutivas del mismo álbum cuando sea posible
        final bool sameAlbumArt = bucket.any(
          (DajovTrack existing) =>
              existing.artworkUrl != null &&
              existing.artworkUrl == track.artworkUrl,
        );
        if (!sameAlbumArt || bucket.length < 2) {
          bucket.add(track);
        }
      }
    }

    final List<DajovTrack> interleaved = <DajovTrack>[];
    int round = 0;
    while (interleaved.length < targetCount) {
      bool addedInRound = false;
      for (final String artist in artistOrder) {
        final List<DajovTrack> list = buckets[artist]!;
        if (round < list.length) {
          interleaved.add(list[round]);
          addedInRound = true;
          if (interleaved.length >= targetCount) break;
        }
      }
      if (!addedInRound) break;
      round++;
    }

    return interleaved;
  }

  _UserTasteVector _buildUserTasteVector(String targetGenre) {
    final Map<String, double> weights = <String, double>{};
    final Set<String> recentKeys = <String>{};
    int durationSumSec = 0;
    int durationCount = 0;

    void accumulate(DajovTrack t, double weight, {bool isRecent = false}) {
      if (isRecent) {
        recentKeys.add(_trackKey(t));
      }
      if (t.duration.inSeconds >= 90 && t.duration.inSeconds <= 420) {
        durationSumSec += t.duration.inSeconds;
        durationCount++;
      }
      if (targetGenre != 'Todo' &&
          t.genre.toLowerCase() != targetGenre.toLowerCase()) {
        return;
      }
      final String key = _primaryArtistKey(t.artist);
      if (key.length >= 3 && key != 'artista' && key != 'dajov cloud') {
        weights[key] = (weights[key] ?? 0.0) + weight;
      }
    }

    try {
      final PlayerUiState player = ref.read(playerUiProvider);
      for (final DajovTrack t in player.favoriteTracksById.values) {
        accumulate(t, 3.0);
      }
      final AlbumsState albums = ref.read(albumsProvider);
      for (final DajovAlbum userAlbum in albums.userAlbums) {
        for (final DajovTrack t in userAlbum.tracks.take(25)) {
          accumulate(t, 2.2);
        }
      }
      int idx = 0;
      for (final DajovTrack t in albums.recentTracks.take(12)) {
        final double decay = math.max(0.8, 2.0 - (idx * 0.12));
        accumulate(t, decay, isRecent: idx < 3);
        idx++;
      }
      final ListeningStats wrapped = ref.read(listeningStatsProvider);
      if (wrapped.hasRealData) {
        for (final WrappedArtistStat artistStat in wrapped.topArtists.take(12)) {
          final String key = _primaryArtistKey(artistStat.artist);
          if (key.length >= 3 && key != 'artista' && key != 'dajov cloud') {
            final double boost =
                math.min(6.0, 1.4 + (artistStat.playCount * 0.45));
            weights[key] = (weights[key] ?? 0.0) + boost;
          }
        }
      }
    } catch (_) {
      // Continuar sin vector de usuario si los providers aún están montándose.
    }

    final int preferredDuration =
        durationCount > 0 ? (durationSumSec ~/ durationCount) : 210;
    return _UserTasteVector(
      artistWeights: weights,
      recentKeys: recentKeys,
      preferredDurationSec: preferredDuration,
    );
  }

  List<({String query, String genre})> _pickSmartSeeds(
    String genre, {
    required int count,
    required _UserTasteVector taste,
  }) {
    final Set<String> used =
        _usedSeedsByGenre.putIfAbsent(genre, () => <String>{});
    final List<({String query, String genre})> chosen =
        <({String query, String genre})>[];

    // 1. Semillas personalizadas según los artistas con mayor peso del usuario
    if (taste.artistWeights.isNotEmpty) {
      final List<MapEntry<String, double>> topArtists =
          taste.artistWeights.entries.toList()
            ..sort(
              (MapEntry<String, double> a, MapEntry<String, double> b) =>
                  b.value.compareTo(a.value),
            );
      final List<String> candidates = topArtists
          .take(5)
          .map((MapEntry<String, double> e) => e.key)
          .toList()
        ..shuffle(_random);
      for (final String artist in candidates.take(2)) {
        chosen.add((
          query: artist,
          genre: genre == 'Todo' ? _inferGenreForArtist(artist) : genre,
        ));
      }
    }

    // 2. Semillas diversas del grafo curado del género (rotando sin repetir)
    if (genre != 'Todo' && _genreSeeds.containsKey(genre)) {
      final List<String> fullPool = _genreSeeds[genre]!;
      List<String> available =
          fullPool.where((String s) => !used.contains(s)).toList();
      if (available.length < count) {
        used.clear();
        available = List<String>.from(fullPool);
      }
      available.shuffle(_random);

      for (final String q in available) {
        if (chosen.length >= count) break;
        if (chosen.any((({String query, String genre}) c) =>
            c.query.toLowerCase() == q.toLowerCase())) {
          continue;
        }
        used.add(q);
        chosen.add((query: q, genre: genre));
      }
      return chosen;
    }

    // Modo 'Todo': 8 semillas balanceadas entre todos los géneros
    final List<String> genres = _genreSeeds.keys.toList()..shuffle(_random);
    int idx = 0;
    while (chosen.length < count && idx < count * 2) {
      final String g = genres[idx % genres.length];
      idx++;
      final List<String> pool = _genreSeeds[g]!;
      final List<String> unused =
          pool.where((String s) => !used.contains(s)).toList();
      final List<String> candidates = unused.isNotEmpty ? unused : pool;
      final String picked = candidates[_random.nextInt(candidates.length)];
      if (chosen.any((({String query, String genre}) c) =>
          c.query.toLowerCase() == picked.toLowerCase())) {
        continue;
      }
      used.add(picked);
      if (used.length > 50) used.clear();
      chosen.add((query: picked, genre: g));
    }
    return chosen;
  }

  Set<String> _collectStaticCoversFor(String genre) {
    final Set<String> covers = <String>{};
    try {
      final AlbumsState albums = ref.read(albumsProvider);
      for (final DajovAlbum a in <DajovAlbum>[
        ...albums.dailyMixes,
        ...albums.recommendedAlbums,
      ]) {
        if (genre == 'Todo' || a.genre == genre) {
          final String? url = a.effectiveCoverUrl;
          if (url != null && url.isNotEmpty) covers.add(url);
        }
      }
    } catch (_) {}
    return covers;
  }

  List<DajovAlbum> _buildDynamicMixes({
    required String genre,
    required List<DajovTrack> tracks,
    required int batchSeed,
    required Set<String> avoidCovers,
  }) {
    if (tracks.length < 4) return const <DajovAlbum>[];

    final String labelGenre = genre == 'Todo' ? 'Para ti' : genre;
    final int accent = _accentForGenre(genre);
    final int dominant = _dominantForGenre(genre);
    final Set<String> usedCovers = Set<String>.from(avoidCovers);

    final List<String> mixTitles = genre == 'Todo'
        ? <String>[
            'Radar Inteligente',
            'Descubrimiento Diario',
            'Vibra Nocturna',
            'Energía sin Pausa',
            'Tendencias Globales',
            'Selección Personal',
          ]
        : <String>[
            'Radar de $labelGenre',
            'Esenciales de $labelGenre',
            'Vibra $labelGenre',
            'Noche de $labelGenre',
            'Energía $labelGenre',
            'Joyas de $labelGenre',
          ];

    final List<DajovAlbum> mixes = <DajovAlbum>[];
    const int desiredMixCount = 6;
    const int tracksPerMix = 9;
    final int stride = math.max(2, tracks.length ~/ desiredMixCount);

    for (int i = 0; i < desiredMixCount; i++) {
      final int start = (i * stride) % tracks.length;
      final List<DajovTrack> slice = <DajovTrack>[];
      final Set<String> seenIds = <String>{};

      for (int offset = 0;
          offset < tracks.length && slice.length < tracksPerMix;
          offset++) {
        final DajovTrack candidate = tracks[(start + offset) % tracks.length];
        if (seenIds.add(candidate.id)) {
          slice.add(candidate);
        }
      }
      if (slice.isEmpty) continue;

      // Elegir una portada HD que AÚN NO se haya usado en ninguna otra tarjeta
      DajovTrack? distinctCoverTrack;
      for (final DajovTrack t in slice) {
        if (t.artworkUrl != null &&
            t.artworkUrl!.isNotEmpty &&
            !usedCovers.contains(t.artworkUrl)) {
          distinctCoverTrack = t;
          break;
        }
      }
      distinctCoverTrack ??= tracks.cast<DajovTrack?>().firstWhere(
            (DajovTrack? t) =>
                t?.artworkUrl != null &&
                t!.artworkUrl!.isNotEmpty &&
                !usedCovers.contains(t.artworkUrl),
            orElse: () => slice.first,
          );

      final String? chosenCover = distinctCoverTrack?.artworkUrl;
      if (chosenCover != null && chosenCover.isNotEmpty) {
        usedCovers.add(chosenCover);
      }

      // Poner la canción cuya portada representa al mix en primera posición
      if (distinctCoverTrack != null && slice.first.id != distinctCoverTrack.id) {
        slice
          ..removeWhere((DajovTrack t) => t.id == distinctCoverTrack!.id)
          ..insert(0, distinctCoverTrack);
      }

      final List<String> artistsPreview = slice
          .map((DajovTrack t) => t.artist.split(',').first.trim())
          .where((String a) => a.isNotEmpty)
          .toSet()
          .take(3)
          .toList(growable: false);
      final String subtitle = artistsPreview.isNotEmpty
          ? '${artistsPreview.join(', ')} y más'
          : 'Selección inteligente • $labelGenre';

      mixes.add(
        DajovAlbum(
          id: 'dyn-mix-${genre.toLowerCase()}-$i-$batchSeed',
          title: mixTitles[i % mixTitles.length],
          subtitle: subtitle,
          genre: genre,
          category: AlbumCategory.mix,
          tracks: List<DajovTrack>.unmodifiable(slice),
          coverUrl: chosenCover,
          accentColorValue: accent,
          dominantColorValue: dominant,
          badgeLabel: genre == 'Todo' ? 'Mix IA' : 'Mix $genre',
        ),
      );
    }

    return mixes;
  }

  /// Agrupa álbumes reales descubiertos en las canciones extraídas para que
  /// `Álbumes de <género>` también quede lleno de discos distintos sin huecos.
  List<DajovAlbum> _buildDynamicAlbums({
    required String genre,
    required List<DajovTrack> tracks,
    required int batchSeed,
    required Set<String> avoidCovers,
  }) {
    if (tracks.length < 5) return const <DajovAlbum>[];

    final int accent = _accentForGenre(genre);
    final int dominant = _dominantForGenre(genre);
    final Set<String> usedCovers = Set<String>.from(avoidCovers);
    final Map<String, List<DajovTrack>> byAlbum = <String, List<DajovTrack>>{};

    for (final DajovTrack t in tracks) {
      final String cleanAlbum = t.album
          .replaceAll(
              RegExp(r'\s*-\s*(Single|EP)$', caseSensitive: false), '')
          .trim();
      if (cleanAlbum.isEmpty || cleanAlbum == 'Dajov Music') continue;
      final String key =
          '${cleanAlbum.toLowerCase()}::${_primaryArtistKey(t.artist)}';
      byAlbum.putIfAbsent(key, () => <DajovTrack>[]).add(t);
    }

    final List<DajovAlbum> albums = <DajovAlbum>[];
    int idx = 0;
    for (final List<DajovTrack> group in byAlbum.values) {
      if (albums.length >= 6) break;
      final DajovTrack lead = group.first;
      final String? cover = lead.artworkUrl;
      if (cover == null || cover.isEmpty || usedCovers.contains(cover)) {
        continue;
      }
      usedCovers.add(cover);

      // Completar con pistas afines del mismo género para que al abrir el álbum
      // siempre haya una sesión completa lista para escuchar.
      final List<DajovTrack> albumTracks = <DajovTrack>[
        ...group,
        for (final DajovTrack extra in tracks)
          if (extra.artist.toLowerCase() == lead.artist.toLowerCase() &&
              !group.any((DajovTrack g) => g.id == extra.id))
            extra,
      ];
      if (albumTracks.length < 5) {
        for (final DajovTrack radioTrack in tracks) {
          if (albumTracks.length >= 7) break;
          if (!albumTracks.any((DajovTrack a) => a.id == radioTrack.id)) {
            albumTracks.add(radioTrack);
          }
        }
      }

      albums.add(
        DajovAlbum(
          id: 'dyn-album-${genre.toLowerCase()}-${idx++}-$batchSeed',
          title: lead.album.replaceAll(
              RegExp(r'\s*-\s*(Single|EP)$', caseSensitive: false), ''),
          subtitle: '${lead.artist} • Radio $genre',
          genre: genre,
          category: AlbumCategory.recommended,
          tracks: List<DajovTrack>.unmodifiable(albumTracks),
          coverUrl: cover,
          accentColorValue: accent,
          dominantColorValue: dominant,
          badgeLabel: genre,
        ),
      );
    }

    return albums;
  }

  List<DajovTrack> _fallbackTracksFor(String targetGenre) {
    final List<DajovTrack> filtered = targetGenre == 'Todo'
        ? List<DajovTrack>.from(DajovFeaturedCatalog.showcase)
        : DajovFeaturedCatalog.showcase
            .where((DajovTrack t) => t.genre == targetGenre)
            .toList();
    if (filtered.isEmpty) {
      return List<DajovTrack>.from(DajovFeaturedCatalog.showcase)
        ..shuffle(_random);
    }
    filtered.shuffle(_random);
    return filtered;
  }

  List<DajovTrack> _mergeUnique(List<DajovTrack> list) {
    final List<DajovTrack> out = <DajovTrack>[];
    final Set<String> seen = <String>{};
    for (final DajovTrack t in list) {
      if (seen.add(_trackKey(t))) {
        out.add(t);
      }
    }
    return out;
  }

  DajovTrack _decorateTrack(DajovTrack track, String genre) {
    return track.copyWith(
      genre: genre,
      dominantColorValue: _dominantForGenre(genre),
      accentColorValue: _accentForGenre(genre),
    );
  }

  static String _primaryArtistKey(String artist) {
    final String primary = artist
        .toLowerCase()
        .split(RegExp(r',|&|\bfeat\.?\b|\bft\.?\b|\bx\b'))
        .first
        .replaceAll(RegExp(r'[^a-z0-9áéíóúüñ]+'), ' ')
        .trim();
    return primary.isEmpty ? artist.toLowerCase().trim() : primary;
  }

  static String _trackKey(DajovTrack track) {
    final String cleanTitle = track.title
        .toLowerCase()
        .replaceAll(RegExp(r'\([^)]*\)|\[[^\]]*\]'), '')
        .replaceAll(RegExp(r'[^a-z0-9áéíóúüñ]+'), ' ')
        .trim();
    final String cleanArtist = _primaryArtistKey(track.artist);
    return '$cleanTitle::$cleanArtist';
  }

  static String _inferGenreForArtist(String artist) {
    for (final MapEntry<String, List<String>> entry in _genreSeeds.entries) {
      if (entry.value
          .any((String seed) => artist.contains(seed.toLowerCase()))) {
        return entry.key;
      }
    }
    return 'Urbano';
  }

  static int _dominantForGenre(String genre) {
    return switch (genre) {
      'Urbano' => 0xFF1E0D06,
      'Pop' => 0xFF2D162C,
      'Rock' => 0xFF221D15,
      'Electrónica' => 0xFF0E2C27,
      'Hip-Hop' => 0xFF1A1412,
      'Latino' => 0xFF142E24,
      'Clásicos' => 0xFF291A16,
      _ => 0xFF1A0D06,
    };
  }

  static int _accentForGenre(String genre) {
    return switch (genre) {
      'Urbano' => 0xFFFF5E00,
      'Pop' => 0xFFFF6B9D,
      'Rock' => 0xFFFFC857,
      'Electrónica' => 0xFF2CE5A7,
      'Hip-Hop' => 0xFFFF9248,
      'Latino' => 0xFF42E2B8,
      'Clásicos' => 0xFFFF8A5B,
      _ => 0xFFFF5E00,
    };
  }
}

final NotifierProvider<HomeRecommendationsNotifier, HomeRecommendationsState>
    homeRecommendationsProvider =
    NotifierProvider<HomeRecommendationsNotifier, HomeRecommendationsState>(
  HomeRecommendationsNotifier.new,
);
