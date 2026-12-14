import 'package:dajov/features/player/domain/entities/dajov_track.dart';
import 'package:dajov/features/search/domain/entities/search_models.dart';
import 'package:dio/dio.dart';

/// Cliente directo de YouTube Music InnerTube (`music.youtube.com/youtubei/v1/search`)
/// para plataformas nativas (Android, Windows, iOS).
///
/// En Web (`kIsWeb`), los navegadores bloquean `music.youtube.com` por CORS,
/// por lo que en Web se combina `ItunesMusicDatasource` + `InvidiousRemoteDatasource`.
class YtMusicInnerTubeDatasource {
  YtMusicInnerTubeDatasource({required Dio dio}) : _dio = dio;

  final Dio _dio;

  static const String _searchUrl =
      'https://music.youtube.com/youtubei/v1/search';
  static const String _suggestionsUrl =
      'https://music.youtube.com/youtubei/v1/music/get_search_suggestions';

  // Parámetros InnerTube WEB_REMIX oficiales para filtrar por categoría en YT Music.
  static const String _paramsSongs = 'EgWKAQIIAWoMEAMQBBAJEAoQBRAV';
  static const String _paramsVideos = 'EgWKAQIQAWoMEAMQBBAJEAoQBRAV';

  static Map<String, Object?> _webRemixContext() {
    return const <String, Object?>{
      'client': <String, Object?>{
        'clientName': 'WEB_REMIX',
        'clientVersion': '1.20241201.01.00',
        'hl': 'es',
        'gl': 'US',
      },
    };
  }

  Future<List<DajovTrack>> search(
    String query, {
    SearchFilterType filter = SearchFilterType.all,
    int limit = 25,
  }) async {
    final String clean = query.trim();
    if (clean.isEmpty) return const <DajovTrack>[];

    final String? params = switch (filter) {
      SearchFilterType.songs => _paramsSongs,
      SearchFilterType.videos => _paramsVideos,
      SearchFilterType.all || SearchFilterType.artists => null,
    };

    final Map<String, Object?> payload = <String, Object?>{
      'context': _webRemixContext(),
      'query': clean,
      if (params != null) 'params': params,
    };

    final Response<dynamic> response = await _dio.post<dynamic>(
      _searchUrl,
      data: payload,
      options: Options(
        headers: const <String, String>{
          'Content-Type': 'application/json',
          'Origin': 'https://music.youtube.com',
          'Referer': 'https://music.youtube.com/',
        },
        receiveTimeout: const Duration(seconds: 8),
      ),
    );

    if (response.data is! Map<String, dynamic>) {
      return const <DajovTrack>[];
    }

    final List<DajovTrack> tracks = <DajovTrack>[];
    final Set<String> seenIds = <String>{};
    _extractTracksFromNode(
      response.data as Map<String, dynamic>,
      tracks: tracks,
      seenIds: seenIds,
      isVideoFilter: filter == SearchFilterType.videos,
      limit: limit,
    );
    return tracks;
  }

  Future<List<String>> getSuggestions(String query) async {
    final String clean = query.trim();
    if (clean.isEmpty) return const <String>[];

    try {
      final Response<dynamic> response = await _dio.post<dynamic>(
        _suggestionsUrl,
        data: <String, Object?>{
          'context': _webRemixContext(),
          'input': clean,
        },
        options: Options(
          headers: const <String, String>{
            'Content-Type': 'application/json',
            'Origin': 'https://music.youtube.com',
            'Referer': 'https://music.youtube.com/',
          },
          receiveTimeout: const Duration(seconds: 4),
        ),
      );
      if (response.data is! Map<String, dynamic>) {
        return const <String>[];
      }
      final Set<String> results = <String>{};
      _collectSuggestionStrings(response.data, results);
      return results.take(8).toList(growable: false);
    } catch (_) {
      return const <String>[];
    }
  }

  void _extractTracksFromNode(
    Object? node, {
    required List<DajovTrack> tracks,
    required Set<String> seenIds,
    required bool isVideoFilter,
    required int limit,
  }) {
    if (tracks.length >= limit || node == null) return;

    if (node is List<dynamic>) {
      for (final dynamic item in node) {
        _extractTracksFromNode(
          item,
          tracks: tracks,
          seenIds: seenIds,
          isVideoFilter: isVideoFilter,
          limit: limit,
        );
        if (tracks.length >= limit) return;
      }
      return;
    }

    if (node is! Map<String, dynamic>) return;

    final Object? renderer = node['musicResponsiveListItemRenderer'];
    if (renderer is Map<String, dynamic>) {
      final DajovTrack? parsed = _parseListItem(
        renderer,
        isVideoFilter: isVideoFilter,
      );
      if (parsed != null &&
          parsed.videoId != null &&
          seenIds.add(parsed.videoId!)) {
        tracks.add(parsed);
        if (tracks.length >= limit) return;
      }
    }

    for (final Object? value in node.values) {
      if (value is Map<String, dynamic> || value is List<dynamic>) {
        _extractTracksFromNode(
          value,
          tracks: tracks,
          seenIds: seenIds,
          isVideoFilter: isVideoFilter,
          limit: limit,
        );
        if (tracks.length >= limit) return;
      }
    }
  }

  DajovTrack? _parseListItem(
    Map<String, dynamic> renderer, {
    required bool isVideoFilter,
  }) {
    final String? videoId = _findVideoId(renderer);
    if (videoId == null || videoId.isEmpty) return null;

    final List<String> columns = _extractFlexTexts(renderer);
    if (columns.isEmpty) return null;

    final String title = columns.first;
    final String metaLine = columns.length > 1 ? columns[1] : '';
    final List<String> parts = metaLine
        .split('•')
        .map((String s) => s.trim())
        .where((String s) => s.isNotEmpty)
        .toList(growable: false);

    String artist = 'Artista';
    String album = isVideoFilter ? 'Videoclip Oficial HD' : 'YouTube Music HD';
    Duration duration = Duration.zero;

    for (final String part in parts) {
      final Duration? parsedDuration = _tryParseDuration(part);
      if (parsedDuration != null) {
        duration = parsedDuration;
        continue;
      }
      if (_isTypeLabel(part)) continue;
      if (artist == 'Artista') {
        artist = part;
      } else if (album == 'YouTube Music HD' ||
          album == 'Videoclip Oficial HD') {
        album = part;
      }
    }

    if (artist == 'Artista' && parts.isNotEmpty) {
      artist = parts.first;
    }

    final String artworkUrl = _extractBestThumbnail(renderer) ??
        'https://i.ytimg.com/vi/$videoId/hqdefault.jpg';

    return DajovTrack(
      id: 'yt-$videoId',
      videoId: videoId,
      title: title,
      artist: artist,
      album: album,
      duration: duration,
      artworkUrl: artworkUrl,
      hasOfficialVideo: true,
    );
  }

  String? _findVideoId(Object? node) {
    if (node is Map<String, dynamic>) {
      final Object? watchEndpoint = node['watchEndpoint'];
      if (watchEndpoint is Map<String, dynamic>) {
        final Object? id = watchEndpoint['videoId'];
        if (id is String && id.isNotEmpty) return id;
      }
      final Object? direct = node['videoId'];
      if (direct is String && direct.isNotEmpty) return direct;
      for (final Object? value in node.values) {
        final String? found = _findVideoId(value);
        if (found != null) return found;
      }
    } else if (node is List<dynamic>) {
      for (final dynamic item in node) {
        final String? found = _findVideoId(item);
        if (found != null) return found;
      }
    }
    return null;
  }

  List<String> _extractFlexTexts(Map<String, dynamic> renderer) {
    final Object? rawCols = renderer['flexColumns'];
    if (rawCols is! List<dynamic>) return const <String>[];
    final List<String> lines = <String>[];
    for (final dynamic col in rawCols) {
      if (col is! Map<String, dynamic>) continue;
      final Object? colRenderer = col['musicResponsiveListItemFlexColumnRenderer'];
      if (colRenderer is! Map<String, dynamic>) continue;
      final Object? text = colRenderer['text'];
      if (text is! Map<String, dynamic>) continue;
      final Object? runs = text['runs'];
      if (runs is! List<dynamic>) continue;
      final String joined = runs
          .whereType<Map<String, dynamic>>()
          .map((Map<String, dynamic> r) => (r['text'] as String?) ?? '')
          .join()
          .trim();
      if (joined.isNotEmpty) {
        lines.add(joined);
      }
    }
    return lines;
  }

  String? _extractBestThumbnail(Map<String, dynamic> renderer) {
    final Object? thumb = renderer['thumbnail'];
    if (thumb is! Map<String, dynamic>) return null;
    final Object? musicThumb = thumb['musicThumbnailRenderer'];
    if (musicThumb is! Map<String, dynamic>) return null;
    final Object? inner = musicThumb['thumbnail'];
    if (inner is! Map<String, dynamic>) return null;
    final Object? list = inner['thumbnails'];
    if (list is! List<dynamic> || list.isEmpty) return null;
    final dynamic last = list.last;
    if (last is Map<String, dynamic>) {
      final Object? url = last['url'];
      if (url is String && url.startsWith('http')) {
        return url;
      }
    }
    return null;
  }

  static bool _isTypeLabel(String text) {
    final String lower = text.toLowerCase();
    return lower == 'canción' ||
        lower == 'song' ||
        lower == 'video' ||
        lower == 'álbum' ||
        lower == 'album' ||
        lower == 'artista' ||
        lower == 'artist' ||
        lower.endsWith('reproducciones') ||
        lower.endsWith('views') ||
        lower.endsWith('plays');
  }

  static Duration? _tryParseDuration(String text) {
    final RegExpMatch? match =
        RegExp(r'^(\d{1,2}):(\d{2})(?::(\d{2}))?$').firstMatch(text.trim());
    if (match == null) return null;
    final int a = int.parse(match.group(1)!);
    final int b = int.parse(match.group(2)!);
    final String? cGroup = match.group(3);
    if (cGroup != null) {
      final int c = int.parse(cGroup);
      return Duration(hours: a, minutes: b, seconds: c);
    }
    return Duration(minutes: a, seconds: b);
  }

  void _collectSuggestionStrings(Object? node, Set<String> out) {
    if (out.length >= 8 || node == null) return;
    if (node is Map<String, dynamic>) {
      final Object? renderer = node['searchSuggestionRenderer'];
      if (renderer is Map<String, dynamic>) {
        final Object? nav = renderer['navigationEndpoint'];
        if (nav is Map<String, dynamic>) {
          final Object? endpoint = nav['searchEndpoint'];
          if (endpoint is Map<String, dynamic>) {
            final Object? q = endpoint['query'];
            if (q is String && q.trim().isNotEmpty) {
              out.add(q.trim());
            }
          }
        }
      }
      for (final Object? value in node.values) {
        _collectSuggestionStrings(value, out);
      }
    } else if (node is List<dynamic>) {
      for (final dynamic item in node) {
        _collectSuggestionStrings(item, out);
      }
    }
  }
}
