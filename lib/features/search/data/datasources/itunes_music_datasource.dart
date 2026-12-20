import 'dart:convert';

import 'package:dajov/features/player/domain/entities/dajov_track.dart';
import 'package:dajov/features/search/domain/entities/search_models.dart';
import 'package:dio/dio.dart';

/// Fuente global de catálogo musical vía iTunes Search API (`itunes.apple.com`).
///
/// 100 % compatible con CORS en Web (`Access-Control-Allow-Origin: *`), sin
/// llaves de API y con cobertura mundial de artistas, álbumes y canciones.
/// Al reproducir una pista descubierta aquí, el repositorio resuelve
/// automáticamente su `videoId` de YouTube para reproducción completa HD.
class ItunesMusicDatasource {
  ItunesMusicDatasource({required Dio dio}) : _dio = dio;

  final Dio _dio;
  static const String _endpoint = 'https://itunes.apple.com/search';

  Future<List<DajovTrack>> search(
    String query, {
    SearchFilterType filter = SearchFilterType.all,
    int limit = 25,
  }) async {
    final String clean = query.trim();
    if (clean.isEmpty) return const <DajovTrack>[];

    final Map<String, Object?> params = <String, Object?>{
      'term': clean,
      'media': 'music',
      'entity': 'song',
      'limit': limit.clamp(5, 40),
      if (filter == SearchFilterType.artists) 'attribute': 'artistTerm',
    };

    Response<dynamic> response = await _dio.get<dynamic>(
      _endpoint,
      queryParameters: params,
      options: Options(receiveTimeout: const Duration(seconds: 7)),
    );

    List<DajovTrack> parsed = _parseResults(response.data);

    // Si el filtro por artista exacto devolvió poco, reintentar búsqueda amplia.
    if (parsed.isEmpty && filter == SearchFilterType.artists) {
      response = await _dio.get<dynamic>(
        _endpoint,
        queryParameters: <String, Object?>{
          'term': clean,
          'media': 'music',
          'entity': 'song',
          'limit': limit.clamp(5, 40),
        },
        options: Options(receiveTimeout: const Duration(seconds: 7)),
      );
      parsed = _parseResults(response.data);
    }

    return parsed;
  }

  Future<List<String>> getSuggestions(String query) async {
    final String clean = query.trim();
    if (clean.length < 2) return const <String>[];

    try {
      final Response<dynamic> response = await _dio.get<dynamic>(
        _endpoint,
        queryParameters: <String, Object?>{
          'term': clean,
          'media': 'music',
          'entity': 'song',
          'limit': 12,
        },
        options: Options(receiveTimeout: const Duration(seconds: 4)),
      );
      final List<DajovTrack> tracks = _parseResults(response.data);
      final Set<String> suggestions = <String>{};
      for (final DajovTrack track in tracks) {
        suggestions.add(track.artist);
        suggestions.add('${track.artist} - ${track.title}');
        if (suggestions.length >= 8) break;
      }
      return suggestions.take(8).toList(growable: false);
    } catch (_) {
      return const <String>[];
    }
  }

  static bool _isLowQualitySpam(String title, String artist) {
    final String t = title.toLowerCase();
    final String a = artist.toLowerCase();
    const List<String> spamTokens = <String>[
      'karaoke',
      'ringtone',
      'tribute to',
      'originally performed by',
      'made famous by',
      '8-bit',
      'lullaby renditions',
      'backing track',
    ];
    for (final String token in spamTokens) {
      if (t.contains(token) || a.contains(token)) return true;
    }
    return false;
  }

  List<DajovTrack> _parseResults(dynamic rawData) {
    dynamic decoded = rawData;
    // Apple iTunes Search API responde con `Content-Type: text/javascript`,
    // por lo que Dio entrega `response.data` como `String` sin decodificar.
    if (decoded is String) {
      final String trimmed = decoded.trim();
      if (trimmed.isEmpty) return const <DajovTrack>[];
      try {
        decoded = jsonDecode(trimmed);
      } catch (_) {
        return const <DajovTrack>[];
      }
    }
    if (decoded is! Map<String, dynamic>) return const <DajovTrack>[];
    final Object? rawList = decoded['results'];
    if (rawList is! List<dynamic>) return const <DajovTrack>[];

    final List<DajovTrack> tracks = <DajovTrack>[];
    final Set<String> seenKeys = <String>{};

    for (final dynamic item in rawList) {
      if (item is! Map<String, dynamic>) continue;
      final String title =
          (item['trackName'] as String?)?.trim() ?? '';
      final String artist =
          (item['artistName'] as String?)?.trim() ?? '';
      if (title.isEmpty || artist.isEmpty) continue;
      if (_isLowQualitySpam(title, artist)) continue;

      final String dedupeKey =
          '${title.toLowerCase()}::${artist.toLowerCase()}';
      if (!seenKeys.add(dedupeKey)) continue;

      final int trackId = (item['trackId'] as num?)?.toInt() ??
          dedupeKey.hashCode.abs();
      final int durationMs = (item['trackTimeMillis'] as num?)?.toInt() ?? 0;
      if (durationMs > 0 && durationMs < 25000) continue;

      final String album =
          (item['collectionName'] as String?)?.trim() ?? 'Dajov Music';
      final String genre =
          (item['primaryGenreName'] as String?)?.trim() ?? 'Pop';
      final String? rawArt = item['artworkUrl100'] as String?;
      final String? hdArt = rawArt?.replaceAll('100x100bb', '600x600bb');

      tracks.add(
        DajovTrack(
          id: 'itunes-$trackId',
          title: title,
          artist: artist,
          album: album,
          genre: genre,
          duration: Duration(milliseconds: durationMs),
          artworkUrl: hdArt,
          hasOfficialVideo: true,
        ),
      );
    }

    return tracks;
  }
}
