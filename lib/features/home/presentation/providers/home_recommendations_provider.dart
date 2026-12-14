import 'dart:async';
import 'dart:math' as math;

import 'package:dajov/core/network/dio_provider.dart';
import 'package:dajov/features/player/domain/entities/dajov_track.dart';
import 'package:dajov/features/search/data/datasources/itunes_music_datasource.dart';
import 'package:dajov/features/search/domain/entities/search_models.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

@immutable
class HomeRecommendationsState {
  const HomeRecommendationsState({
    required this.tracks,
    this.isRefreshing = false,
    this.activeGenre = 'Todo',
    this.batchId = 0,
  });

  final List<DajovTrack> tracks;
  final bool isRefreshing;
  final String activeGenre;
  final int batchId;

  HomeRecommendationsState copyWith({
    List<DajovTrack>? tracks,
    bool? isRefreshing,
    String? activeGenre,
    int? batchId,
  }) {
    return HomeRecommendationsState(
      tracks: tracks ?? this.tracks,
      isRefreshing: isRefreshing ?? this.isRefreshing,
      activeGenre: activeGenre ?? this.activeGenre,
      batchId: batchId ?? this.batchId,
    );
  }
}

class HomeRecommendationsNotifier extends Notifier<HomeRecommendationsState> {
  final math.Random _random = math.Random();
  int _generation = 0;

  static const Map<String, List<String>> _genreSeeds = <String, List<String>>{
    'Urbano': <String>[
      'reggaeton hits',
      'feid',
      'rauw alejandro',
      'mora',
      'myke towers',
      'quevedo',
      'karol g',
      'bad bunny',
      'eladio carrion',
      'young miko',
    ],
    'Pop': <String>[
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
    ],
    'Hip-Hop': <String>[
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
    ],
    'Clásicos': <String>[
      'queen',
      'michael jackson',
      'guns n roses',
      'fleetwood mac',
      'pink floyd',
      'the beatles',
      'oasis',
      'nirvana',
      'mana',
      'luis miguel',
    ],
  };

  @override
  HomeRecommendationsState build() {
    final List<DajovTrack> shuffledInitial =
        List<DajovTrack>.from(DajovFeaturedCatalog.showcase)..shuffle(_random);

    // Al abrir la app, pedir inmediatamente canciones nuevas aleatorias en vivo.
    Future<void>.microtask(() => refresh(genre: 'Todo'));

    return HomeRecommendationsState(
      tracks: List<DajovTrack>.unmodifiable(shuffledInitial),
      isRefreshing: true,
      activeGenre: 'Todo',
      batchId: 1,
    );
  }

  Future<void> refresh({String? genre}) async {
    final String targetGenre = genre ?? state.activeGenre;
    if (targetGenre == 'Tus álbumes') return;

    final int token = ++_generation;
    state = state.copyWith(
      isRefreshing: true,
      activeGenre: targetGenre,
    );

    final ItunesMusicDatasource itunes = ItunesMusicDatasource(
      dio: ref.read(dioProvider),
    );

    final List<({String query, String genre})> chosenSeeds =
        _pickRandomSeeds(targetGenre, count: 3);

    try {
      final List<List<DajovTrack>> responses =
          await Future.wait<List<DajovTrack>>(
        chosenSeeds.map(
          (({String query, String genre}) seed) => itunes
              .search(seed.query, filter: SearchFilterType.songs, limit: 12)
              .then(
                (List<DajovTrack> list) => list
                    .map(
                      (DajovTrack t) => t.copyWith(
                        genre: seed.genre,
                        dominantColorValue: _dominantForGenre(seed.genre),
                        accentColorValue: _accentForGenre(seed.genre),
                      ),
                    )
                    .toList(growable: false),
              )
              .catchError((Object _) => const <DajovTrack>[]),
        ),
      );

      if (!ref.mounted || token != _generation) return;

      final List<DajovTrack> combined = <DajovTrack>[];
      final Set<String> seen = <String>{};

      for (final List<DajovTrack> batch in responses) {
        final List<DajovTrack> shuffledBatch = List<DajovTrack>.from(batch)
          ..shuffle(_random);
        for (final DajovTrack track in shuffledBatch.take(8)) {
          final String key =
              '${track.title.toLowerCase()}::${track.artist.toLowerCase()}';
          if (seen.add(key)) {
            combined.add(track);
          }
        }
      }

      if (combined.length >= 6) {
        combined.shuffle(_random);
        state = state.copyWith(
          tracks: List<DajovTrack>.unmodifiable(combined.take(24)),
          isRefreshing: false,
          activeGenre: targetGenre,
          batchId: state.batchId + 1,
        );
        return;
      }
    } catch (_) {
      // Fallback limpio al catálogo curado mezclado aleatoriamente.
    }

    if (!ref.mounted || token != _generation) return;

    final List<DajovTrack> fallback = targetGenre == 'Todo'
        ? List<DajovTrack>.from(DajovFeaturedCatalog.showcase)
        : DajovFeaturedCatalog.showcase
            .where((DajovTrack t) => t.genre == targetGenre)
            .toList();
    fallback.shuffle(_random);

    state = state.copyWith(
      tracks: List<DajovTrack>.unmodifiable(
        fallback.isEmpty ? DajovFeaturedCatalog.showcase : fallback,
      ),
      isRefreshing: false,
      activeGenre: targetGenre,
      batchId: state.batchId + 1,
    );
  }

  List<({String query, String genre})> _pickRandomSeeds(
    String genre, {
    required int count,
  }) {
    if (genre != 'Todo' && _genreSeeds.containsKey(genre)) {
      final List<String> pool = List<String>.from(_genreSeeds[genre]!)
        ..shuffle(_random);
      return pool
          .take(count)
          .map((String q) => (query: q, genre: genre))
          .toList(growable: false);
    }

    final List<String> genres = _genreSeeds.keys.toList()..shuffle(_random);
    final List<({String query, String genre})> result =
        <({String query, String genre})>[];
    for (int i = 0; i < count && i < genres.length; i++) {
      final String g = genres[i];
      final List<String> list = _genreSeeds[g]!;
      final String q = list[_random.nextInt(list.length)];
      result.add((query: q, genre: g));
    }
    return result;
  }

  static int _dominantForGenre(String genre) {
    return switch (genre) {
      'Urbano' => 0xFF0A1124,
      'Pop' => 0xFF2D162C,
      'Rock' => 0xFF221D15,
      'Electrónica' => 0xFF0E2C27,
      'Hip-Hop' => 0xFF182034,
      'Latino' => 0xFF142E24,
      'Clásicos' => 0xFF291A16,
      _ => 0xFF0D1426,
    };
  }

  static int _accentForGenre(String genre) {
    return switch (genre) {
      'Urbano' => 0xFF257BFF,
      'Pop' => 0xFFFF6B9D,
      'Rock' => 0xFFFFC857,
      'Electrónica' => 0xFF2CE5A7,
      'Hip-Hop' => 0xFF7B8CDE,
      'Latino' => 0xFF42E2B8,
      'Clásicos' => 0xFFFF8A5B,
      _ => 0xFF257BFF,
    };
  }
}

final NotifierProvider<HomeRecommendationsNotifier, HomeRecommendationsState>
    homeRecommendationsProvider =
    NotifierProvider<HomeRecommendationsNotifier, HomeRecommendationsState>(
  HomeRecommendationsNotifier.new,
);
