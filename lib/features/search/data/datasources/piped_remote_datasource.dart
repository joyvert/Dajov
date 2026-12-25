import 'package:dajov/features/player/domain/entities/dajov_track.dart';
import 'package:dajov/features/search/domain/entities/search_models.dart';
import 'package:dio/dio.dart';

class PipedRemoteDatasource {
  PipedRemoteDatasource({
    required Dio dio,
    List<String>? instances,
  })  : _dio = dio,
        _instances = instances ?? defaultInstances;

  static const List<String> defaultInstances = <String>[
    'https://pipedapi.kavin.rocks',
    'https://pipedapi.adminforge.de',
    'https://api.piped.private.coffee',
  ];

  final Dio _dio;
  final List<String> _instances;

  Future<List<DajovTrack>> search(
    String query, {
    SearchFilterType filter = SearchFilterType.all,
    int limit = 20,
  }) async {
    final String pipedFilter = switch (filter) {
      SearchFilterType.all => 'all',
      SearchFilterType.songs => 'music_songs',
      SearchFilterType.videos => 'videos',
      SearchFilterType.artists => 'music_songs',
    };

    final Map<String, dynamic> data = await _getJsonWithFallback(
      '/search',
      queryParameters: <String, Object?>{
        'q': query.trim(),
        'filter': pipedFilter,
      },
    );

    final Object? rawItems = data['items'];
    if (rawItems is! List<dynamic>) return const <DajovTrack>[];

    final List<DajovTrack> tracks = <DajovTrack>[];
    for (final dynamic item in rawItems) {
      if (item is! Map<String, dynamic>) continue;
      final String? url = item['url'] as String?;
      final String? videoId = _extractVideoId(url);
      if (videoId == null) continue;

      final int durationSec = (item['duration'] as num?)?.toInt() ?? 0;
      if (durationSec < 25) continue;

      final String title = (item['title'] as String?)?.trim() ?? 'Sin título';
      final String uploader =
          (item['uploaderName'] as String?)?.trim() ?? 'Artista';
      final String? thumbnail = item['thumbnail'] as String?;

      tracks.add(
        DajovTrack(
          id: 'yt-$videoId',
          videoId: videoId,
          title: title,
          artist: uploader,
          album: 'Piped HD',
          duration: Duration(seconds: durationSec),
          artworkUrl: thumbnail ??
              'https://i.ytimg.com/vi/$videoId/hqdefault.jpg',
          hasOfficialVideo: true,
        ),
      );
      if (tracks.length >= limit) break;
    }

    return tracks;
  }

  Future<List<String>> getSuggestions(String query) async {
    final String trimmed = query.trim();
    if (trimmed.isEmpty) return const <String>[];

    Object? lastError;
    for (final String baseUrl in _instances) {
      try {
        final Response<dynamic> response = await _dio.get<dynamic>(
          '$baseUrl/suggestions',
          queryParameters: <String, Object?>{'query': trimmed},
        );
        final dynamic payload = response.data;
        if (payload is List<dynamic>) {
          return payload
              .whereType<String>()
              .take(8)
              .toList(growable: false);
        }
      } catch (error) {
        lastError = error;
      }
    }

    if (lastError != null) {
      return const <String>[];
    }
    return const <String>[];
  }

  Future<ResolvedMediaStreams> resolveStreams(String videoId) async {
    final Map<String, dynamic> data = await _getJsonWithFallback(
      '/streams/$videoId',
    );

    final List<Map<String, dynamic>> audioList = _extractMapList(
      data['audioStreams'],
    );
    final List<Map<String, dynamic>> videoList = _extractMapList(
      data['videoStreams'],
    );

    audioList.sort((Map<String, dynamic> a, Map<String, dynamic> b) {
      final int aBitrate = (a['bitrate'] as num?)?.toInt() ?? 0;
      final int bBitrate = (b['bitrate'] as num?)?.toInt() ?? 0;
      return bBitrate.compareTo(aBitrate);
    });

    final String? audioUrl =
        audioList.isNotEmpty ? audioList.first['url'] as String? : null;
    final int? audioKbps = audioList.isNotEmpty
        ? (((audioList.first['bitrate'] as num?)?.toInt() ?? 0) / 1000).round()
        : null;

    // Seleccionar stream de video HD (<= 1080p)
    final List<Map<String, dynamic>> hdVideos = videoList.where((
      Map<String, dynamic> stream,
    ) {
      final int height = (stream['height'] as num?)?.toInt() ?? 0;
      return height > 0 && height <= 1080;
    }).toList();

    final List<Map<String, dynamic>> videoPool =
        hdVideos.isNotEmpty ? hdVideos : videoList;

    videoPool.sort((Map<String, dynamic> a, Map<String, dynamic> b) {
      final String aCodec = ((a['codec'] as String?) ?? '').toLowerCase();
      final String bCodec = ((b['codec'] as String?) ?? '').toLowerCase();
      final int aNotAv1 = aCodec.contains('av01') ? 0 : 1;
      final int bNotAv1 = bCodec.contains('av01') ? 0 : 1;
      if (aNotAv1 != bNotAv1) return bNotAv1.compareTo(aNotAv1);
      final int aAvc = aCodec.contains('avc1') ? 1 : 0;
      final int bAvc = bCodec.contains('avc1') ? 1 : 0;
      if (aAvc != bAvc) return bAvc.compareTo(aAvc);
      final int aHeight = (a['height'] as num?)?.toInt() ?? 0;
      final int bHeight = (b['height'] as num?)?.toInt() ?? 0;
      final int aSweet = (aHeight >= 360 && aHeight <= 720) ? 1 : 0;
      final int bSweet = (bHeight >= 360 && bHeight <= 720) ? 1 : 0;
      if (aSweet != bSweet) return bSweet.compareTo(aSweet);
      if (aHeight != bHeight) return bHeight.compareTo(aHeight);
      final int aBitrate = (a['bitrate'] as num?)?.toInt() ?? 0;
      final int bBitrate = (b['bitrate'] as num?)?.toInt() ?? 0;
      return bBitrate.compareTo(aBitrate);
    });

    final Map<String, dynamic>? chosenVideo =
        videoPool.isNotEmpty ? videoPool.first : null;
    final String? videoUrl = chosenVideo?['url'] as String?;
    final bool isVideoOnly = (chosenVideo?['videoOnly'] as bool?) ?? true;
    final String? qualityLabel = chosenVideo?['quality'] as String?;

    final List<ResolvedVideoCandidate> videoFallbacks =
        <ResolvedVideoCandidate>[];
    final Set<int> seenH = <int>{
      (chosenVideo?['height'] as num?)?.toInt() ?? 0,
    };
    for (final Map<String, dynamic> alt in videoPool.skip(1)) {
      final String? altUrl = alt['url'] as String?;
      if (altUrl == null || altUrl.isEmpty || altUrl == videoUrl) continue;
      final int altH = (alt['height'] as num?)?.toInt() ?? 0;
      if (altH > 720 || (altH > 0 && !seenH.add(altH))) continue;
      final bool altVideoOnly = (alt['videoOnly'] as bool?) ?? true;
      videoFallbacks.add(
        ResolvedVideoCandidate(
          url: altUrl,
          isMuxed: !altVideoOnly,
          qualityLabel: alt['quality'] as String?,
        ),
      );
      if (videoFallbacks.length >= 2) break;
    }

    final String? effectiveAudioUrl =
        audioUrl ?? (!isVideoOnly ? videoUrl : null);

    if (effectiveAudioUrl == null || effectiveAudioUrl.isEmpty) {
      throw StateError(
        'La instancia de Piped no devolvió flujos reproducibles para $videoId.',
      );
    }

    return ResolvedMediaStreams(
      videoId: videoId,
      audioUrl: effectiveAudioUrl,
      videoUrl: videoUrl,
      isVideoMuxed: !isVideoOnly,
      videoFallbacks: List<ResolvedVideoCandidate>.unmodifiable(videoFallbacks),
      audioBitrateKbps: audioKbps,
      videoQualityLabel: qualityLabel,
      expiresAt: DateTime.now().add(const Duration(minutes: 45)),
    );
  }

  Future<Map<String, dynamic>> _getJsonWithFallback(
    String path, {
    Map<String, Object?>? queryParameters,
  }) async {
    Object? lastError;
    for (final String baseUrl in _instances) {
      try {
        final Response<dynamic> response = await _dio.get<dynamic>(
          '$baseUrl$path',
          queryParameters: queryParameters,
        );
        if (response.data is Map<String, dynamic>) {
          return response.data as Map<String, dynamic>;
        }
      } catch (error) {
        lastError = error;
      }
    }
    throw StateError(
      'No se pudo conectar con ninguna instancia de Piped: $lastError',
    );
  }

  List<Map<String, dynamic>> _extractMapList(Object? raw) {
    if (raw is! List<dynamic>) return <Map<String, dynamic>>[];
    return raw.whereType<Map<String, dynamic>>().toList();
  }

  String? _extractVideoId(String? relativeUrl) {
    if (relativeUrl == null || relativeUrl.isEmpty) return null;
    final Uri? parsed = Uri.tryParse('https://piped.video$relativeUrl');
    final String? queryId = parsed?.queryParameters['v'];
    if (queryId != null && queryId.isNotEmpty) return queryId;
    return null;
  }
}
