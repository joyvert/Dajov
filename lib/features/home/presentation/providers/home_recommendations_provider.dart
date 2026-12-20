import 'dart:async';
import 'dart:math' as math;

import 'package:dajov/core/network/dio_provider.dart';
import 'package:dajov/features/library/domain/entities/dajov_album.dart';
import 'package:dajov/features/library/presentation/providers/albums_provider.dart';
import 'package:dajov/features/player/domain/entities/dajov_track.dart';
import 'package:dajov/features/player/presentation/providers/player_ui_provider.dart';
import 'package:dajov/features/search/data/datasources/itunes_music_datasource.dart';
import 'package:dajov/features/search/data/datasources/ytmusic_innertube_datasource.dart';
import 'package:dajov/features/search/domain/entities/search_models.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

@immutable
class HomeRecommendationsState {
  const HomeRecommendationsState({
    required this.tracks,
    this.dynamicMixes = const <DajovAlbum>[],
    this.isRefreshing = false,
    this.isLoadingMore = false,
    this.activeGenre = 'Todo',
    this.batchId = 0,
  });

  final List<DajovTrack> tracks;
  final List<DajovAlbum> dynamicMixes;
  final bool isRefreshing;
  final bool isLoadingMore;
  final String activeGenre;
  final int batchId;

  HomeRecommendationsState copyWith({
    List<DajovTrack>? tracks,
    List<DajovAlbum>? dynamicMixes,
    bool? isRefreshing,
    bool? isLoadingMore,
    String? activeGenre,
    int? batchId,
  }) {
    return HomeRecommendationsState(
      tracks: tracks ?? this.tracks,
      dynamicMixes: dynamicMixes ?? this.dynamicMixes,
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
    required this.updatedAt,
  });

  final List<DajovTrack> tracks;
  final List<DajovAlbum> mixes;
  final DateTime updatedAt;
}

class HomeRecommendationsNotifier extends Notifier<HomeRecommendationsState> {
  final math.Random _random = math.Random();
  int _generation = 0;

  // Memoria de sesión para priorizar descubrimientos nuevos y evitar repetidos.
  final Set<String> _seenSessionKeys = <String>{};
  final Map<String, _CachedGenreBundle> _genreCache =
      <String, _CachedGenreBundle>{};
  final Map<String, Set<String>> _usedSeedsByGenre = <String, Set<String>>{};

  static const int _targetTracksPerBatch = 36;
  static const int _maxTracksInGenreFeed = 96;

  static const Map<String, List<String>> _genreSeeds = <String, List<String>>{
    'Urbano': <String>[
      'reggaeton hits',
      'reggaeton nuevo',
      'trap latino',
      'perreo intenso',
      'urbano latino',
      'dembow dominicano',
      'feid',
      'rauw alejandro',
      'mora',
      'myke towers',
      'quevedo',
      'karol g',
      'bad bunny',
      'eladio carrion',
      'young miko',
      'ryan castro',
      'blessd',
      'jhayco',
      'saiko',
      'cris mj',
      'floyymenor',
      'sech',
      'trueno',
      'bizarrap',
      'alvaro diaz',
      'tainy',
      'danny ocean',
      'khea',
    ],
    'Pop': <String>[
      'pop hits',
      'synth pop',
      'pop latino',
      'indie pop',
      'billie eilish',
      'the weeknd',
      'dua lipa',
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
    ],
    'Rock': <String>[
      'rock alternativo',
      'indie rock',
      'rock en espanol',
      'post punk',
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
    ],
    'Electrónica': <String>[
      'house music',
      'melodic techno',
      'edm festival',
      'synthwave',
      'deep house',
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
    ],
    'Hip-Hop': <String>[
      'hip hop hits',
      'rap en espanol',
      'trap usa',
      'r&b moderno',
      'kendrick lamar',
      'travis scott',
      'drake',
      'canserbero',
      'post malone',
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
    ],
    'Latino': <String>[
      'bachata romantica',
      'salsa clasica',
      'cumbia hits',
      'musica latina',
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
    ],
    'Clásicos': <String>[
      'rock clasico 80s',
      'baladas clasicas',
      'disco 70s 80s',
      'clasicos en espanol',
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
    ],
  };

  @override
  HomeRecommendationsState build() {
    final List<DajovTrack> shuffledInitial =
        List<DajovTrack>.from(DajovFeaturedCatalog.showcase)..shuffle(_random);

    Future<void>.microtask(() => refresh(genre: 'Todo'));

    return HomeRecommendationsState(
      tracks: List<DajovTrack>.unmodifiable(shuffledInitial),
      dynamicMixes: const <DajovAlbum>[],
      isRefreshing: true,
      activeGenre: 'Todo',
      batchId: 1,
    );
  }

  /// Cambia de género o renueva la selección con canciones nuevas y mixes llenos.
  /// Si el usuario pulsa el mismo género o «Mezclar nuevas», fuerza nuevas semillas.
  Future<void> refresh({
    String? genre,
    bool forceFresh = false,
  }) async {
    final String targetGenre = genre ?? state.activeGenre;
    if (targetGenre == 'Tus álbumes') return;

    final int token = ++_generation;
    final _CachedGenreBundle? cached = _genreCache[targetGenre];
    final bool hasRecentCache = cached != null &&
        DateTime.now().difference(cached.updatedAt) <
            const Duration(minutes: 4);

    // Mostrar al instante lo que ya tenemos cacheado para ese género (0 ms de espacio vacío)
    // mientras el motor inteligente busca canciones frescas en paralelo.
    if (cached != null && !forceFresh) {
      state = state.copyWith(
        tracks: cached.tracks,
        dynamicMixes: cached.mixes,
        activeGenre: targetGenre,
        isRefreshing: !hasRecentCache,
        isLoadingMore: false,
      );
      if (hasRecentCache) {
        return;
      }
    } else {
      final List<DajovTrack> seedPreview = _fallbackTracksFor(targetGenre);
      state = state.copyWith(
        tracks: forceFresh && state.activeGenre == targetGenre
            ? state.tracks
            : seedPreview,
        dynamicMixes: forceFresh && state.activeGenre == targetGenre
            ? state.dynamicMixes
            : const <DajovAlbum>[],
        activeGenre: targetGenre,
        isRefreshing: true,
        isLoadingMore: false,
      );
    }

    final List<DajovTrack> fetched = await _fetchSmartBatch(
      targetGenre,
      seedCount: 6,
      excludeKeys: forceFresh ? _seenSessionKeys : const <String>{},
    );

    if (!ref.mounted || token != _generation) return;

    final List<DajovTrack> baseFallback = _fallbackTracksFor(targetGenre);
    final List<DajovTrack> finalTracks = fetched.length >= 10
        ? fetched
        : _mergeUnique(<DajovTrack>[...fetched, ...baseFallback]);

    for (final DajovTrack t in finalTracks) {
      _seenSessionKeys.add(_trackKey(t));
    }
    if (_seenSessionKeys.length > 450) {
      final List<String> trim =
          _seenSessionKeys.skip(_seenSessionKeys.length - 300).toList();
      _seenSessionKeys
        ..clear()
        ..addAll(trim);
    }

    final List<DajovAlbum> mixes = _buildDynamicMixes(
      genre: targetGenre,
      tracks: finalTracks,
      batchSeed: state.batchId + 1,
    );

    _genreCache[targetGenre] = _CachedGenreBundle(
      tracks: List<DajovTrack>.unmodifiable(finalTracks),
      mixes: List<DajovAlbum>.unmodifiable(mixes),
      updatedAt: DateTime.now(),
    );

    state = state.copyWith(
      tracks: List<DajovTrack>.unmodifiable(finalTracks),
      dynamicMixes: List<DajovAlbum>.unmodifiable(mixes),
      isRefreshing: false,
      isLoadingMore: false,
      activeGenre: targetGenre,
      batchId: state.batchId + 1,
    );
  }

  /// Extrae un lote adicional de canciones nuevas del género activo sin perder
  /// las anteriores, para exploración infinita.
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
      seedCount: 5,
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

    final List<DajovAlbum> mixes = _buildDynamicMixes(
      genre: targetGenre,
      tracks: merged,
      batchSeed: state.batchId + 1,
    );

    _genreCache[targetGenre] = _CachedGenreBundle(
      tracks: List<DajovTrack>.unmodifiable(merged),
      mixes: List<DajovAlbum>.unmodifiable(mixes),
      updatedAt: DateTime.now(),
    );

    state = state.copyWith(
      tracks: List<DajovTrack>.unmodifiable(merged),
      dynamicMixes: List<DajovAlbum>.unmodifiable(mixes),
      isLoadingMore: false,
      batchId: state.batchId + 1,
    );
  }

  Future<List<DajovTrack>> _fetchSmartBatch(
    String targetGenre, {
    required int seedCount,
    required Set<String> excludeKeys,
  }) async {
    final Set<String> affinityArtists = _collectUserAffinityArtists(targetGenre);
    final List<({String query, String genre})> seeds = _pickSmartSeeds(
      targetGenre,
      count: seedCount,
      affinityArtists: affinityArtists,
    );

    final ItunesMusicDatasource itunes = ItunesMusicDatasource(
      dio: ref.read(dioProvider),
    );
    final YtMusicInnerTubeDatasource? ytMusic = kIsWeb
        ? null
        : YtMusicInnerTubeDatasource(dio: ref.read(dioProvider));

    final List<Future<List<DajovTrack>>> tasks =
        <Future<List<DajovTrack>>>[];

    for (int i = 0; i < seeds.length; i++) {
      final ({String query, String genre}) seed = seeds[i];
      tasks.add(
        itunes
            .search(seed.query, filter: SearchFilterType.songs, limit: 16)
            .then(
              (List<DajovTrack> list) => list
                  .map(
                    (DajovTrack t) => _decorateTrack(t, seed.genre),
                  )
                  .toList(growable: false),
            )
            .catchError((Object _) => const <DajovTrack>[]),
      );

      // En nativo (.exe / .apk), combinar también YouTube Music InnerTube
      // en 2 semillas para descubrir novedades globales y traer videoId listo.
      if (ytMusic != null && i < 2) {
        tasks.add(
          ytMusic
              .search(seed.query, filter: SearchFilterType.songs, limit: 16)
              .then(
                (List<DajovTrack> list) => list
                    .map(
                      (DajovTrack t) => _decorateTrack(t, seed.genre),
                    )
                    .toList(growable: false),
              )
              .catchError((Object _) => const <DajovTrack>[]),
        );
      }
    }

    final List<List<DajovTrack>> batches = await Future.wait(tasks);
    final List<DajovTrack> rawPool = <DajovTrack>[];
    for (final List<DajovTrack> b in batches) {
      rawPool.addAll(b);
    }

    // Filtrar duraciones inválidas (shorts/podcasts largos) y deduplicar.
    final Map<String, DajovTrack> uniqueByKey = <String, DajovTrack>{};
    for (final DajovTrack t in rawPool) {
      if (t.duration != Duration.zero &&
          (t.duration.inSeconds < 70 || t.duration.inSeconds > 480)) {
        continue;
      }
      final String key = _trackKey(t);
      final DajovTrack? existing = uniqueByKey[key];
      if (existing == null ||
          (!existing.isStreamable && t.isStreamable) ||
          (existing.artworkUrl == null && t.artworkUrl != null)) {
        uniqueByKey[key] = t;
      }
    }

    // Puntuación inteligente: frescura (no vistas) + afinidad personal + stream directo + azar suave.
    final List<({DajovTrack track, double score})> scored =
        uniqueByKey.entries.map((MapEntry<String, DajovTrack> e) {
      final DajovTrack t = e.value;
      final String artistLower = t.artist.toLowerCase();
      double score = _random.nextDouble() * 3.2;
      if (!excludeKeys.contains(e.key)) score += 5.5;
      if (affinityArtists.any((String a) => artistLower.contains(a))) {
        score += 3.0;
      }
      if (t.isStreamable) score += 1.2;
      if (t.artworkUrl != null && t.artworkUrl!.isNotEmpty) score += 0.8;
      return (track: t, score: score);
    }).toList()
          ..sort(
            (
              ({DajovTrack track, double score}) a,
              ({DajovTrack track, double score}) b,
            ) =>
                b.score.compareTo(a.score),
          );

    // Intercalado por diversidad de artista (máximo 1 canción seguida del mismo artista).
    return _diversifyByArtist(
      scored.map((({DajovTrack track, double score}) item) => item.track),
      targetCount: _targetTracksPerBatch,
    );
  }

  List<DajovTrack> _diversifyByArtist(
    Iterable<DajovTrack> ranked, {
    required int targetCount,
  }) {
    final List<DajovTrack> primary = <DajovTrack>[];
    final List<DajovTrack> overflow = <DajovTrack>[];
    final Map<String, int> artistCount = <String, int>{};

    for (final DajovTrack track in ranked) {
      final String artistKey = track.artist.toLowerCase().trim();
      final int count = artistCount[artistKey] ?? 0;
      if (count < 2) {
        artistCount[artistKey] = count + 1;
        primary.add(track);
      } else {
        overflow.add(track);
      }
    }

    final List<DajovTrack> combined = <DajovTrack>[
      ...primary,
      ...overflow,
    ];
    return combined.take(targetCount).toList(growable: false);
  }

  Set<String> _collectUserAffinityArtists(String targetGenre) {
    final Set<String> artists = <String>{};
    try {
      final PlayerUiState player = ref.read(playerUiProvider);
      for (final DajovTrack t in player.favoriteTracksById.values) {
        if (targetGenre == 'Todo' ||
            t.genre.toLowerCase() == targetGenre.toLowerCase()) {
          final String clean = t.artist.toLowerCase().trim();
          if (clean.length >= 3 && clean != 'artista') {
            artists.add(clean);
          }
        }
      }
      final AlbumsState albums = ref.read(albumsProvider);
      for (final DajovTrack t in albums.recentTracks.take(10)) {
        if (targetGenre == 'Todo' ||
            t.genre.toLowerCase() == targetGenre.toLowerCase()) {
          final String clean = t.artist.toLowerCase().trim();
          if (clean.length >= 3 && clean != 'artista') {
            artists.add(clean);
          }
        }
      }
    } catch (_) {
      // Continuar con semillas curadas si aún no están inicializados.
    }
    return artists;
  }

  List<({String query, String genre})> _pickSmartSeeds(
    String genre, {
    required int count,
    required Set<String> affinityArtists,
  }) {
    final Set<String> used =
        _usedSeedsByGenre.putIfAbsent(genre, () => <String>{});
    final List<({String query, String genre})> chosen =
        <({String query, String genre})>[];

    // 1. Incluir hasta 2 artistas afines al gusto personal del usuario si existen.
    if (affinityArtists.isNotEmpty) {
      final List<String> shuffledAffinity = affinityArtists.toList()
        ..shuffle(_random);
      for (final String artist in shuffledAffinity.take(2)) {
        chosen.add((
          query: artist,
          genre: genre == 'Todo' ? _inferGenreForArtist(artist) : genre,
        ));
      }
    }

    // 2. Completar con semillas aún NO usadas del catálogo amplio del género.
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

    // Para 'Todo': mezclar todos los géneros sin repetir semillas recientes.
    final List<String> genres = _genreSeeds.keys.toList()..shuffle(_random);
    for (final String g in genres) {
      if (chosen.length >= count) break;
      final List<String> pool = _genreSeeds[g]!;
      final List<String> unused =
          pool.where((String s) => !used.contains(s)).toList();
      final List<String> candidates = unused.isNotEmpty ? unused : pool;
      final String picked = candidates[_random.nextInt(candidates.length)];
      used.add(picked);
      if (used.length > 40) used.clear();
      chosen.add((query: picked, genre: g));
    }
    return chosen;
  }

  List<DajovAlbum> _buildDynamicMixes({
    required String genre,
    required List<DajovTrack> tracks,
    required int batchSeed,
  }) {
    if (tracks.isEmpty) return const <DajovAlbum>[];

    final String labelGenre = genre == 'Todo' ? 'Para ti' : genre;
    final int accent = _accentForGenre(genre);
    final int dominant = _dominantForGenre(genre);

    final List<String> mixTitles = genre == 'Todo'
        ? <String>[
            'Radar de Descubrimiento',
            'Novedades en Vivo',
            'Vibra Nocturna',
            'Energía Total',
            'Mezcla Inteligente',
            'Éxitos Globales',
          ]
        : <String>[
            'Mix $labelGenre en Vivo',
            'Novedades $labelGenre',
            'Noche de $labelGenre',
            'Energía $labelGenre',
            'Radar $labelGenre',
            'Esenciales $labelGenre',
          ];

    final List<DajovAlbum> mixes = <DajovAlbum>[];
    const int desiredMixCount = 6;
    const int tracksPerMix = 8;

    // Distribuir las canciones extraídas en 6 mixes distintos con portadas reales variadas.
    final int stride = math.max(1, tracks.length ~/ desiredMixCount);
    for (int i = 0; i < desiredMixCount; i++) {
      if (i > 0 && tracks.length < 6) break;
      final int start = (i * stride) % tracks.length;
      final List<DajovTrack> slice = <DajovTrack>[];
      final Set<String> seenInSlice = <String>{};
      for (int offset = 0;
          offset < tracks.length && slice.length < tracksPerMix;
          offset++) {
        final DajovTrack candidate = tracks[(start + offset) % tracks.length];
        if (seenInSlice.add(candidate.id)) {
          slice.add(candidate);
        }
      }
      if (slice.isEmpty) continue;

      final List<String> artistsPreview = slice
          .map((DajovTrack t) => t.artist.split(',').first.trim())
          .where((String a) => a.isNotEmpty)
          .toSet()
          .take(3)
          .toList(growable: false);
      final String subtitle = artistsPreview.isNotEmpty
          ? '${artistsPreview.join(', ')} y más'
          : 'Selección inteligente $labelGenre';
      final DajovTrack coverSource = slice.firstWhere(
        (DajovTrack t) => t.artworkUrl != null && t.artworkUrl!.isNotEmpty,
        orElse: () => slice.first,
      );

      mixes.add(
        DajovAlbum(
          id: 'dyn-mix-${genre.toLowerCase()}-$i-$batchSeed',
          title: mixTitles[i % mixTitles.length],
          subtitle: subtitle,
          genre: genre,
          category: AlbumCategory.mix,
          tracks: List<DajovTrack>.unmodifiable(slice),
          coverUrl: coverSource.artworkUrl,
          accentColorValue: accent,
          dominantColorValue: dominant,
          badgeLabel: genre == 'Todo' ? 'Mix Inteligente' : 'Mix $genre',
        ),
      );
    }

    return mixes;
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

  static String _trackKey(DajovTrack track) {
    final String cleanTitle = track.title
        .toLowerCase()
        .replaceAll(RegExp(r'\([^)]*\)|\[[^\]]*\]'), '')
        .replaceAll(RegExp(r'[^a-z0-9áéíóúüñ]+'), ' ')
        .trim();
    final String cleanArtist = track.artist
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9áéíóúüñ]+'), ' ')
        .trim();
    return '$cleanTitle::$cleanArtist';
  }

  static String _inferGenreForArtist(String artist) {
    for (final MapEntry<String, List<String>> entry in _genreSeeds.entries) {
      if (entry.value.any((String seed) => artist.contains(seed))) {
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
