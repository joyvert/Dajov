import 'package:dajov/features/player/domain/entities/dajov_track.dart';
import 'package:dajov/features/search/domain/entities/search_models.dart';
import 'package:dio/dio.dart';

class InvidiousRemoteDatasource {
  InvidiousRemoteDatasource({required Dio dio}) : _dio = dio;

  static const List<String> _fallbackInstances = <String>[
    'https://yt.chocolatemoo53.com',
    'https://invidious.perennialte.ch',
    'https://inv.nadeko.net',
    'https://invidious.nerdvpn.de',
  ];

  final Dio _dio;
  List<String>? _discoveredInstances;

  Future<List<String>> _getInstances() async {
    if (_discoveredInstances != null && _discoveredInstances!.isNotEmpty) {
      return _discoveredInstances!;
    }

    try {
      final Response<dynamic> response = await _dio.get<dynamic>(
        'https://api.invidious.io/instances.json',
        queryParameters: const <String, Object?>{'sort_by': 'health'},
        options: Options(receiveTimeout: const Duration(seconds: 3)),
      );
      if (response.data is List<dynamic>) {
        final List<String> live = <String>[];
        for (final dynamic entry in response.data as List<dynamic>) {
          if (entry is List<dynamic> && entry.length >= 2) {
            final dynamic meta = entry[1];
            if (meta is Map<String, dynamic> &&
                meta['api'] == true &&
                meta['cors'] == true &&
                meta['type'] == 'https') {
              final String? uri = meta['uri'] as String?;
              if (uri != null && uri.startsWith('https://')) {
                live.add(uri.replaceAll(RegExp(r'/$'), ''));
              }
            }
          }
          if (live.length >= 5) break;
        }
        if (live.isNotEmpty) {
          _discoveredInstances = <String>[...live, ..._fallbackInstances];
          return _discoveredInstances!;
        }
      }
    } catch (_) {
      // Usar instancias de respaldo.
    }

    return _fallbackInstances;
  }

  Future<List<DajovTrack>> search(
    String query, {
    SearchFilterType filter = SearchFilterType.all,
    int limit = 20,
  }) async {
    final String effectiveQuery = switch (filter) {
      SearchFilterType.all => query.trim(),
      SearchFilterType.songs => '${query.trim()} official audio',
      SearchFilterType.videos => '${query.trim()} official music video',
      SearchFilterType.artists => '${query.trim()} top songs',
    };

    final List<String> instances = await _getInstances();
    Object? lastError;

    for (final String baseUrl in instances) {
      try {
        final Response<dynamic> response = await _dio.get<dynamic>(
          '$baseUrl/api/v1/search',
          queryParameters: <String, Object?>{
            'q': effectiveQuery,
            'type': 'video',
          },
          options: Options(receiveTimeout: const Duration(seconds: 7)),
        );
        if (response.data is List<dynamic>) {
          final List<DajovTrack> tracks = <DajovTrack>[];
          for (final dynamic item in response.data as List<dynamic>) {
            if (item is! Map<String, dynamic>) continue;
            final String? videoId = item['videoId'] as String?;
            if (videoId == null || videoId.isEmpty) continue;
            final int lengthSec = (item['lengthSeconds'] as num?)?.toInt() ?? 0;
            if (lengthSec < 25) continue;

            final String title =
                (item['title'] as String?)?.trim() ?? 'Sin título';
            final String author =
                (item['author'] as String?)?.trim() ?? 'Artista';

            tracks.add(
              DajovTrack(
                id: 'yt-$videoId',
                videoId: videoId,
                title: title,
                artist: author,
                album: filter == SearchFilterType.videos
                    ? 'Videoclip Oficial HD'
                    : 'Dajov HD',
                duration: Duration(seconds: lengthSec),
                artworkUrl: 'https://i.ytimg.com/vi/$videoId/hqdefault.jpg',
                hasOfficialVideo: true,
              ),
            );
            if (tracks.length >= limit) break;
          }
          if (tracks.isNotEmpty) return tracks;
        }
      } catch (error) {
        lastError = error;
      }
    }

    throw StateError('Invidious no disponible: $lastError');
  }

  Future<List<String>> getSuggestions(String query) async {
    final String trimmed = query.trim();
    if (trimmed.isEmpty) return const <String>[];

    final List<String> instances = await _getInstances();
    for (final String baseUrl in instances.take(3)) {
      try {
        final Response<dynamic> response = await _dio.get<dynamic>(
          '$baseUrl/api/v1/search/suggestions',
          queryParameters: <String, Object?>{'q': trimmed},
          options: Options(receiveTimeout: const Duration(seconds: 4)),
        );
        if (response.data is Map<String, dynamic>) {
          final Object? raw =
              (response.data as Map<String, dynamic>)['suggestions'];
          if (raw is List<dynamic>) {
            return raw.whereType<String>().take(8).toList(growable: false);
          }
        }
      } catch (_) {
        // Continuar con siguiente instancia.
      }
    }
    return const <String>[];
  }

  /// Permite pegar cualquier enlace o ID de YouTube directo en el buscador
  /// resolviendo metadatos con `noembed.com` (100% compatible con CORS en Web).
  Future<DajovTrack?> resolveDirectYouTubeUrlOrId(String input) async {
    final String? videoId = extractYouTubeVideoId(input);
    if (videoId == null) return null;

    try {
      final Response<dynamic> response = await _dio.get<dynamic>(
        'https://noembed.com/embed',
        queryParameters: <String, Object?>{
          'url': 'https://www.youtube.com/watch?v=$videoId',
        },
        options: Options(receiveTimeout: const Duration(seconds: 3)),
      );
      if (response.data is Map<String, dynamic>) {
        final Map<String, dynamic> map =
            response.data as Map<String, dynamic>;
        final String title =
            (map['title'] as String?)?.trim() ?? 'Video YouTube ($videoId)';
        final String author =
            (map['author_name'] as String?)?.trim() ?? 'YouTube';
        final String thumb = (map['thumbnail_url'] as String?) ??
            'https://i.ytimg.com/vi/$videoId/hqdefault.jpg';

        return DajovTrack(
          id: 'yt-$videoId',
          videoId: videoId,
          title: title,
          artist: author,
          album: 'YouTube HD',
          duration: Duration.zero,
          artworkUrl: thumb,
          hasOfficialVideo: true,
        );
      }
    } catch (_) {
      // Fallback mínimo con el videoId para reproducirlo igual.
    }

    return DajovTrack(
      id: 'yt-$videoId',
      videoId: videoId,
      title: 'Video YouTube ($videoId)',
      artist: 'YouTube HD',
      album: 'YouTube HD',
      duration: Duration.zero,
      artworkUrl: 'https://i.ytimg.com/vi/$videoId/hqdefault.jpg',
      hasOfficialVideo: true,
    );
  }

  static const String _nativeBrowserUserAgent =
      'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 '
      '(KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36';

  Future<ResolvedMediaStreams> resolveStreams(String videoId) async {
    final List<String> instances = await _getInstances();
    Object? lastError;

    for (final String baseUrl in instances) {
      try {
        final Map<String, String> proxyHeaders = <String, String>{
          'User-Agent': _nativeBrowserUserAgent,
          'Referer': '$baseUrl/',
        };

        final Response<dynamic> response = await _dio.get<dynamic>(
          '$baseUrl/api/v1/videos/$videoId',
          queryParameters: const <String, Object?>{'local': 'true'},
          options: Options(
            headers: proxyHeaders,
            receiveTimeout: const Duration(seconds: 9),
          ),
        );
        if (response.data is! Map<String, dynamic>) continue;
        final Map<String, dynamic> data =
            response.data as Map<String, dynamic>;

        final List<Map<String, dynamic>> adaptive =
            _extractMapList(data['adaptiveFormats']);
        final List<Map<String, dynamic>> muxed =
            _extractMapList(data['formatStreams']);

        final List<Map<String, dynamic>> audioPool = adaptive
            .where((Map<String, dynamic> m) =>
                ((m['type'] as String?) ?? '').startsWith('audio/'))
            .toList()
          ..sort((Map<String, dynamic> a, Map<String, dynamic> b) {
            final int aMp4 =
                ((a['type'] as String?) ?? '').contains('audio/mp4') ? 1 : 0;
            final int bMp4 =
                ((b['type'] as String?) ?? '').contains('audio/mp4') ? 1 : 0;
            if (aMp4 != bMp4) return bMp4.compareTo(aMp4);
            return _parseInt(b['bitrate']).compareTo(_parseInt(a['bitrate']));
          });

        String? audioUrl;
        int? audioBitrateKbps;
        bool isVideoMuxed = false;

        for (final Map<String, dynamic> item in audioPool) {
          final String? resolved = _resolveProxiedUrl(baseUrl, videoId, item);
          if (resolved != null) {
            audioUrl = resolved;
            final int bps = _parseInt(item['bitrate']);
            if (bps > 0) audioBitrateKbps = (bps / 1000).round();
            break;
          }
        }

        if (audioUrl == null) {
          for (final Map<String, dynamic> item in muxed) {
            final String? resolved = _resolveProxiedUrl(baseUrl, videoId, item);
            if (resolved != null) {
              audioUrl = resolved;
              isVideoMuxed = true;
              break;
            }
          }
        }

        if (audioUrl == null || audioUrl.isEmpty) continue;

        final List<Map<String, dynamic>> videoPool = adaptive
            .where((Map<String, dynamic> m) =>
                ((m['type'] as String?) ?? '').startsWith('video/') &&
                _extractHeight(m) <= 1080)
            .toList()
          ..sort((Map<String, dynamic> a, Map<String, dynamic> b) {
            final int aAvc =
                ((a['type'] as String?) ?? '').contains('avc1') ? 1 : 0;
            final int bAvc =
                ((b['type'] as String?) ?? '').contains('avc1') ? 1 : 0;
            if (aAvc != bAvc) return bAvc.compareTo(aAvc);
            // Priorizar 720p HD (<=720p) para apertura instantánea y fluida en .exe/.apk.
            final int aH = _extractHeight(a);
            final int bH = _extractHeight(b);
            final int aPrefer720 = (aH > 0 && aH <= 720) ? 1 : 0;
            final int bPrefer720 = (bH > 0 && bH <= 720) ? 1 : 0;
            if (aPrefer720 != bPrefer720) return bPrefer720.compareTo(aPrefer720);
            final int hDiff = bH.compareTo(aH);
            if (hDiff != 0) return hDiff;
            final int aMp4 =
                ((a['type'] as String?) ?? '').contains('video/mp4') ? 1 : 0;
            final int bMp4 =
                ((b['type'] as String?) ?? '').contains('video/mp4') ? 1 : 0;
            if (aMp4 != bMp4) return bMp4.compareTo(aMp4);
            return _parseInt(b['bitrate']).compareTo(_parseInt(a['bitrate']));
          });

        String? videoUrl;
        String? videoQualityLabel;
        final List<ResolvedVideoCandidate> videoFallbacks =
            <ResolvedVideoCandidate>[];
        final Set<int> seenHeights = <int>{};

        for (final Map<String, dynamic> item in videoPool) {
          final String type = ((item['type'] as String?) ?? '').toLowerCase();
          if (type.contains('av01') && videoUrl != null) continue;
          final String? resolved = _resolveProxiedUrl(baseUrl, videoId, item);
          if (resolved != null) {
            final String? q = item['qualityLabel'] as String?;
            final int h = _extractHeight(item);
            final String label = (q != null && q.isNotEmpty)
                ? q
                : (h > 0 ? '${h}p' : 'HD');
            if (videoUrl == null) {
              videoUrl = resolved;
              videoQualityLabel = label;
              isVideoMuxed = false;
              if (h > 0) seenHeights.add(h);
            } else if (h <= 720 &&
                (h == 0 || seenHeights.add(h)) &&
                videoFallbacks.length < 2) {
              videoFallbacks.add(
                ResolvedVideoCandidate(
                  url: resolved,
                  isMuxed: false,
                  qualityLabel: label,
                ),
              );
            }
          }
        }

        if (muxed.isNotEmpty) {
          for (final Map<String, dynamic> item in muxed) {
            final String? resolved = _resolveProxiedUrl(baseUrl, videoId, item);
            if (resolved != null) {
              final String label =
                  (item['qualityLabel'] as String?) ?? '360p';
              if (videoUrl == null) {
                videoUrl = resolved;
                videoQualityLabel = label;
                isVideoMuxed = true;
              } else {
                videoFallbacks.add(
                  ResolvedVideoCandidate(
                    url: resolved,
                    isMuxed: true,
                    qualityLabel: label,
                  ),
                );
              }
              break;
            }
          }
        }

        return ResolvedMediaStreams(
          videoId: videoId,
          audioUrl: audioUrl,
          videoUrl: videoUrl,
          isVideoMuxed: isVideoMuxed,
          videoFallbacks: List<ResolvedVideoCandidate>.unmodifiable(
            videoFallbacks,
          ),
          audioBitrateKbps: audioBitrateKbps,
          videoQualityLabel: videoQualityLabel,
          httpHeaders: proxyHeaders,
          expiresAt: DateTime.now().add(const Duration(minutes: 40)),
        );
      } catch (error) {
        lastError = error;
      }
    }

    throw StateError('Invidious no pudo resolver flujos ($videoId): $lastError');
  }

  static List<Map<String, dynamic>> _extractMapList(Object? raw) {
    if (raw is! List<dynamic>) return <Map<String, dynamic>>[];
    return raw.whereType<Map<String, dynamic>>().toList();
  }

  static String? _resolveProxiedUrl(
    String baseUrl,
    String videoId,
    Map<String, dynamic> item,
  ) {
    final int itag = _parseInt(item['itag']);
    final String? raw = item['url'] as String?;
    if (raw != null && raw.trim().isNotEmpty) {
      final String trimmed = raw.trim();
      // Nunca devolver googlevideo.com crudo desde un servidor Invidious
      // porque está vinculado por IP al servidor y devolvería 403 en el cliente.
      if (trimmed.contains('googlevideo.com')) {
        if (itag > 0) {
          return '$baseUrl/latest_version?id=$videoId&itag=$itag&local=true';
        }
        return null;
      }
      if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
        return trimmed;
      }
      return trimmed.startsWith('/') ? '$baseUrl$trimmed' : '$baseUrl/$trimmed';
    }
    if (itag > 0) {
      return '$baseUrl/latest_version?id=$videoId&itag=$itag&local=true';
    }
    return null;
  }

  static int _parseInt(Object? raw) {
    if (raw is num) return raw.toInt();
    if (raw is String) return int.tryParse(raw.trim()) ?? 0;
    return 0;
  }

  static int _extractHeight(Map<String, dynamic> item) {
    final String? size = item['size'] as String?;
    if (size != null && size.contains('x')) {
      final int? h = int.tryParse(size.split('x').last.trim());
      if (h != null && h > 0) return h;
    }
    final String? q = item['qualityLabel'] as String?;
    if (q != null) {
      final RegExpMatch? m = RegExp(r'(\d{3,4})p').firstMatch(q);
      if (m != null) {
        return int.tryParse(m.group(1)!) ?? 0;
      }
    }
    final String? resolution = item['resolution'] as String?;
    if (resolution != null) {
      final RegExpMatch? m = RegExp(r'(\d{3,4})p').firstMatch(resolution);
      if (m != null) {
        return int.tryParse(m.group(1)!) ?? 0;
      }
    }
    return 0;
  }

  static String? extractYouTubeVideoId(String raw) {
    final String trimmed = raw.trim();
    if (RegExp(r'^[a-zA-Z0-9_-]{11}$').hasMatch(trimmed)) {
      return trimmed;
    }
    final Uri? uri = Uri.tryParse(trimmed);
    if (uri == null) return null;

    final String host = uri.host.toLowerCase();
    if (host.contains('youtu.be') && uri.pathSegments.isNotEmpty) {
      final String id = uri.pathSegments.first;
      if (RegExp(r'^[a-zA-Z0-9_-]{11}$').hasMatch(id)) return id;
    }
    if (host.contains('youtube.com')) {
      final String? v = uri.queryParameters['v'];
      if (v != null && RegExp(r'^[a-zA-Z0-9_-]{11}$').hasMatch(v)) return v;
      if (uri.pathSegments.length >= 2 &&
          (uri.pathSegments.first == 'shorts' ||
              uri.pathSegments.first == 'embed')) {
        final String id = uri.pathSegments[1];
        if (RegExp(r'^[a-zA-Z0-9_-]{11}$').hasMatch(id)) return id;
      }
    }
    return null;
  }
}
