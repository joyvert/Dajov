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
  static const String _playerUrl =
      'https://www.youtube.com/youtubei/v1/player?prettyPrint=false';
  static const String _swJsDataUrl = 'https://www.youtube.com/sw.js_data';

  // Parámetros InnerTube WEB_REMIX oficiales para filtrar por categoría en YT Music.
  static const String _paramsSongs = 'EgWKAQIIAWoMEAMQBBAJEAoQBRAV';
  static const String _paramsVideos = 'EgWKAQIQAWoMEAMQBBAJEAoQBRAV';

  String? _cachedVisitorData;
  DateTime? _visitorDataExpiresAt;

  static const List<_InnerTubeNativeClientSpec> _streamClients =
      <_InnerTubeNativeClientSpec>[
    // VISIONOS 1.02 con visitorData entrega Opus ~140-165 kbps a 48 kHz nativos
    // (+31 dB de aire/agudos sobre 15.8 kHz sin pérdida de remuestreo Bluetooth)
    // además de escalera completa H.264 (avc1 720p/480p/360p) sin corte 403.
    _InnerTubeNativeClientSpec(
      clientIdHeader: '101',
      clientVersion: '1.02',
      userAgent:
          'Mozilla/5.0 (Macintosh; Intel Mac OS X 15_7_3) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/26.0 Safari/605.1.15',
      requiresVisitorData: true,
      clientContext: <String, Object?>{
        'clientName': 'VISIONOS',
        'clientVersion': '1.02',
        'deviceMake': 'Apple',
        'deviceModel': 'RealityDevice17,1',
        'userAgent':
            'Mozilla/5.0 (Macintosh; Intel Mac OS X 15_7_3) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/26.0 Safari/605.1.15',
        'osName': 'visionOS',
        'osVersion': '26.5.23O471',
        'hl': 'es',
        'gl': 'US',
      },
    ),
    // ANDROID 20.10.38 con visitorData sirve como segundo cliente oficial verificado
    // (Opus 48 kHz + H.264 avc1 + MP4 muxed itag=18) cuando se requiere cliente alterno.
    _InnerTubeNativeClientSpec(
      clientIdHeader: '3',
      clientVersion: '20.10.38',
      userAgent:
          'com.google.android.youtube/20.10.38 (Linux; U; Android 14) gzip',
      requiresVisitorData: true,
      clientContext: <String, Object?>{
        'clientName': 'ANDROID',
        'clientVersion': '20.10.38',
        'androidSdkVersion': 34,
        'userAgent':
            'com.google.android.youtube/20.10.38 (Linux; U; Android 14) gzip',
        'osName': 'Android',
        'osVersion': '14',
        'hl': 'es',
        'gl': 'US',
      },
    ),
    // IOS 20.10.4 con visitorData entrega flujos MP4/AAC + H.264 universales.
    _InnerTubeNativeClientSpec(
      clientIdHeader: '5',
      clientVersion: '20.10.4',
      userAgent:
          'com.google.ios.youtube/20.10.4 (iPhone16,2; U; CPU iOS 18_3_2 like Mac OS X;)',
      requiresVisitorData: true,
      clientContext: <String, Object?>{
        'clientName': 'IOS',
        'clientVersion': '20.10.4',
        'deviceMake': 'Apple',
        'deviceModel': 'iPhone16,2',
        'userAgent':
            'com.google.ios.youtube/20.10.4 (iPhone16,2; U; CPU iOS 18_3_2 like Mac OS X;)',
        'osName': 'iPhone',
        'osVersion': '18.3.2.22D82',
        'hl': 'es',
        'gl': 'US',
      },
    ),
    // IOS_PRODUCER sirve como respaldo adicional sin requisito de visitorData.
    _InnerTubeNativeClientSpec(
      clientIdHeader: '92',
      clientVersion: '0.147.945',
      userAgent:
          'com.google.ios.youtubeproducer/0.147.945 (iPhone16,2; U; CPU iOS 18_3_2 like Mac OS X;)',
      requiresVisitorData: false,
      clientContext: <String, Object?>{
        'clientName': 'IOS_PRODUCER',
        'clientVersion': '0.147.945',
        'deviceMake': 'Apple',
        'deviceModel': 'iPhone16,2',
        'userAgent':
            'com.google.ios.youtubeproducer/0.147.945 (iPhone16,2; U; CPU iOS 18_3_2 like Mac OS X;)',
        'osName': 'iPhone',
        'osVersion': '18.3.2.22D82',
        'hl': 'es',
        'gl': 'US',
      },
    ),
  ];

  static Map<String, Object?> _webRemixContext() {
    return const <String, Object?>{
      'client': <String, Object?>{
        'clientName': 'WEB_REMIX',
        'clientVersion': '1.20260707.12.00',
        'hl': 'es',
        'gl': 'US',
      },
    };
  }

  Future<String?> _ensureVisitorData({bool forceRefresh = false}) async {
    final DateTime now = DateTime.now();
    if (!forceRefresh &&
        _cachedVisitorData != null &&
        _visitorDataExpiresAt != null &&
        now.isBefore(_visitorDataExpiresAt!)) {
      return _cachedVisitorData;
    }

    try {
      final Response<String> response = await _dio.get<String>(
        _swJsDataUrl,
        options: Options(
          responseType: ResponseType.plain,
          headers: const <String, String>{
            'User-Agent':
                'Mozilla/5.0 (Macintosh; Intel Mac OS X 15_7_3) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/26.0 Safari/605.1.15',
            'Accept': '*/*',
          },
          receiveTimeout: const Duration(seconds: 6),
        ),
      );
      final String body = response.data ?? '';
      final RegExpMatch? match =
          RegExp(r'"(Cg[a-zA-Z0-9_%-]+)"').firstMatch(body);
      if (match != null) {
        final String token = match.group(1)!;
        _cachedVisitorData = token;
        _visitorDataExpiresAt = now.add(const Duration(minutes: 45));
        return token;
      }
    } catch (_) {
      // Continuar sin visitorData si no pudo obtenerse.
    }
    return _cachedVisitorData;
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

  /// Resuelve flujos directos firmados para la IP del dispositivo nativo
  /// (Windows .exe / Android .apk / iOS) mediante clientes sin bloqueo GVS PO Token.
  Future<ResolvedMediaStreams> resolveStreams(
    String videoId, {
    bool preferAlternateClient = false,
  }) async {
    Object? lastError;
    bool refreshedVisitorOnce = false;

    final List<_InnerTubeNativeClientSpec> orderedSpecs = preferAlternateClient
        ? <_InnerTubeNativeClientSpec>[
            _streamClients[1], // ANDROID
            _streamClients[2], // IOS
            _streamClients[0], // VISIONOS
            _streamClients[3], // IOS_PRODUCER
          ]
        : _streamClients;

    for (int specIdx = 0; specIdx < orderedSpecs.length; specIdx++) {
      final _InnerTubeNativeClientSpec spec = orderedSpecs[specIdx];
      try {
        String? visitorData;
        if (spec.requiresVisitorData) {
          visitorData = await _ensureVisitorData();
        }

        final Map<String, Object?> clientPayload = <String, Object?>{
          ...spec.clientContext,
          if (visitorData != null && visitorData.isNotEmpty)
            'visitorData': visitorData,
        };

        final Response<dynamic> response = await _dio.post<dynamic>(
          _playerUrl,
          data: <String, Object?>{
            'videoId': videoId,
            'context': <String, Object?>{
              'client': clientPayload,
            },
            'contentCheckOk': true,
            'racyCheckOk': true,
          },
          options: Options(
            headers: <String, String>{
              'Content-Type': 'application/json',
              'User-Agent': spec.userAgent,
              'X-YouTube-Client-Name': spec.clientIdHeader,
              'X-YouTube-Client-Version': spec.clientVersion,
              if (visitorData != null && visitorData.isNotEmpty)
                'X-Goog-Visitor-Id': visitorData,
            },
            receiveTimeout: const Duration(seconds: 9),
          ),
        );

        if (response.data is! Map<String, dynamic>) continue;
        final Map<String, dynamic> data =
            response.data as Map<String, dynamic>;

        final Object? playability = data['playabilityStatus'];
        if (playability is Map<String, dynamic>) {
          final String? status = playability['status'] as String?;
          if (status != 'OK') {
            if (spec.requiresVisitorData && !refreshedVisitorOnce) {
              refreshedVisitorOnce = true;
              _cachedVisitorData = null;
              _visitorDataExpiresAt = null;
              await _ensureVisitorData(forceRefresh: true);
              specIdx--; // Reintentar este mismo cliente con visitorData fresco.
              continue;
            }
            lastError = playability['reason'] ?? status;
            continue;
          }
        }

        final Object? streamingRaw = data['streamingData'];
        if (streamingRaw is! Map<String, dynamic>) continue;

        final List<Map<String, dynamic>> adaptive =
            _asMapList(streamingRaw['adaptiveFormats']);
        final List<Map<String, dynamic>> muxed =
            _asMapList(streamingRaw['formats']);

        final List<Map<String, dynamic>> audioCandidates = adaptive
            .where((Map<String, dynamic> f) {
              final String mime = (f['mimeType'] as String?) ?? '';
              final String? url = f['url'] as String?;
              return mime.startsWith('audio/') &&
                  url != null &&
                  url.isNotEmpty;
            })
            .toList()
          ..sort((Map<String, dynamic> a, Map<String, dynamic> b) {
            // Priorizar Opus de alta tasa (>=110 kbps, 48 kHz nativo, espectro completo 20 kHz)
            // sobre AAC 128 kbps (44.1 kHz, corte a 15.5 kHz) para máxima nitidez en libmpv.
            final String aMime = ((a['mimeType'] as String?) ?? '').toLowerCase();
            final String bMime = ((b['mimeType'] as String?) ?? '').toLowerCase();
            final int aBps = _asInt(a['bitrate']);
            final int bBps = _asInt(b['bitrate']);
            final int aHqOpus =
                (aMime.contains('opus') && aBps >= 110000) ? 1 : 0;
            final int bHqOpus =
                (bMime.contains('opus') && bBps >= 110000) ? 1 : 0;
            if (aHqOpus != bHqOpus) return bHqOpus.compareTo(aHqOpus);
            return bBps.compareTo(aBps);
          });

        String? audioUrl;
        int? audioBitrateKbps;
        bool isVideoMuxed = false;

        if (audioCandidates.isNotEmpty) {
          final Map<String, dynamic> bestAudio = audioCandidates.first;
          audioUrl = bestAudio['url'] as String?;
          final int bps = _asInt(bestAudio['bitrate']);
          if (bps > 0) {
            audioBitrateKbps = (bps / 1000).round();
          }
        } else if (muxed.isNotEmpty) {
          for (final Map<String, dynamic> item in muxed) {
            final String? url = item['url'] as String?;
            if (url != null && url.isNotEmpty) {
              audioUrl = url;
              isVideoMuxed = true;
              break;
            }
          }
        }

        if (audioUrl == null || audioUrl.isEmpty) continue;

        final List<Map<String, dynamic>> videoCandidates = adaptive
            .where((Map<String, dynamic> f) {
              final String mime = (f['mimeType'] as String?) ?? '';
              final String? url = f['url'] as String?;
              final int height = _asInt(f['height']);
              return mime.startsWith('video/') &&
                  url != null &&
                  url.isNotEmpty &&
                  height >= 240 &&
                  height <= 1080;
            })
            .toList()
          ..sort((Map<String, dynamic> a, Map<String, dynamic> b) {
            final String aMime = ((a['mimeType'] as String?) ?? '').toLowerCase();
            final String bMime = ((b['mimeType'] as String?) ?? '').toLowerCase();

            // 1) Evitar AV1 (av01) salvo que no exista ningún otro códec, porque
            // muchos decodificadores MediaCodec en celulares fallan o congelan AV1.
            final int aNotAv1 = aMime.contains('av01') ? 0 : 1;
            final int bNotAv1 = bMime.contains('av01') ? 0 : 1;
            if (aNotAv1 != bNotAv1) return bNotAv1.compareTo(aNotAv1);

            // 2) Priorizar H.264 (avc1) en MP4 para decodificación por hardware 100% universal.
            final int aAvc = aMime.contains('avc1') ? 1 : 0;
            final int bAvc = bMime.contains('avc1') ? 1 : 0;
            if (aAvc != bAvc) return bAvc.compareTo(aAvc);

            // 3) Priorizar 720p HD (360..720p) para inicio instantáneo y cero stalls en segundo plano.
            final int aH = _asInt(a['height']);
            final int bH = _asInt(b['height']);
            final int aSweetSpot = (aH >= 360 && aH <= 720) ? 1 : 0;
            final int bSweetSpot = (bH >= 360 && bH <= 720) ? 1 : 0;
            if (aSweetSpot != bSweetSpot) {
              return bSweetSpot.compareTo(aSweetSpot);
            }

            // 4) Preferir <=30 fps sobre 60 fps (720p60 consume 2.5x más ancho de banda en móvil).
            final int aFps = _asInt(a['fps']);
            final int bFps = _asInt(b['fps']);
            final int aStdFps = (aFps == 0 || aFps <= 31) ? 1 : 0;
            final int bStdFps = (bFps == 0 || bFps <= 31) ? 1 : 0;
            if (aH == bH && aStdFps != bStdFps) {
              return bStdFps.compareTo(aStdFps);
            }

            final int hDiff = bH.compareTo(aH);
            if (hDiff != 0) return hDiff;

            final int aMp4 = aMime.startsWith('video/mp4') ? 1 : 0;
            final int bMp4 = bMime.startsWith('video/mp4') ? 1 : 0;
            if (aMp4 != bMp4) return bMp4.compareTo(aMp4);

            return _asInt(b['bitrate']).compareTo(_asInt(a['bitrate']));
          });

        String? videoUrl;
        String? videoQualityLabel;
        final List<ResolvedVideoCandidate> videoFallbacks =
            <ResolvedVideoCandidate>[];

        if (videoCandidates.isNotEmpty) {
          final Map<String, dynamic> bestVideo = videoCandidates.first;
          videoUrl = bestVideo['url'] as String?;
          final String? q = bestVideo['qualityLabel'] as String?;
          final int primaryH = _asInt(bestVideo['height']);
          videoQualityLabel = (q != null && q.isNotEmpty)
              ? q
              : (primaryH > 0 ? '${primaryH}p' : 'HD');
          isVideoMuxed = false;

          // Construir escalera de respaldo (ej. 480p avc1 -> 360p avc1 -> muxed MP4)
          // para que si 720p falla o tarda en el celular, el motor baje en milisegundos
          // a 480p/360p H.264 sin quedarse cargando jamás.
          final Set<int> addedHeights = <int>{primaryH};
          for (final Map<String, dynamic> alt in videoCandidates.skip(1)) {
            final String? altUrl = alt['url'] as String?;
            if (altUrl == null || altUrl.isEmpty || altUrl == videoUrl) {
              continue;
            }
            final String altMime =
                ((alt['mimeType'] as String?) ?? '').toLowerCase();
            if (altMime.contains('av01')) continue;
            final int altH = _asInt(alt['height']);
            if (altH > 720 || !addedHeights.add(altH)) continue;
            final String? altQ = alt['qualityLabel'] as String?;
            videoFallbacks.add(
              ResolvedVideoCandidate(
                url: altUrl,
                isMuxed: false,
                qualityLabel: (altQ != null && altQ.isNotEmpty)
                    ? altQ
                    : (altH > 0 ? '${altH}p' : 'SD'),
              ),
            );
            if (videoFallbacks.length >= 2) break;
          }

          for (final Map<String, dynamic> item in muxed) {
            final String? muxUrl = item['url'] as String?;
            if (muxUrl != null && muxUrl.isNotEmpty) {
              videoFallbacks.add(
                ResolvedVideoCandidate(
                  url: muxUrl,
                  isMuxed: true,
                  qualityLabel: (item['qualityLabel'] as String?) ?? '360p',
                ),
              );
              break;
            }
          }
        } else if (muxed.isNotEmpty) {
          for (final Map<String, dynamic> item in muxed) {
            final String? url = item['url'] as String?;
            if (url != null && url.isNotEmpty) {
              videoUrl = url;
              videoQualityLabel = (item['qualityLabel'] as String?) ?? 'HD';
              isVideoMuxed = true;
              break;
            }
          }
        }

        final int expiresSec =
            int.tryParse('${streamingRaw['expiresInSeconds'] ?? ''}') ?? 18000;
        final int safeTtlMinutes = ((expiresSec ~/ 60) - 15).clamp(20, 240);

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
          httpHeaders: <String, String>{
            'User-Agent': spec.userAgent,
          },
          expiresAt: DateTime.now().add(Duration(minutes: safeTtlMinutes)),
        );
      } catch (error) {
        lastError = error;
      }
    }

    throw StateError(
      'InnerTube nativo no pudo resolver flujos para $videoId: $lastError',
    );
  }

  static List<Map<String, dynamic>> _asMapList(Object? raw) {
    if (raw is! List<dynamic>) return <Map<String, dynamic>>[];
    return raw.whereType<Map<String, dynamic>>().toList();
  }

  static int _asInt(Object? raw) {
    if (raw is num) return raw.toInt();
    if (raw is String) return int.tryParse(raw.trim()) ?? 0;
    return 0;
  }
}

class _InnerTubeNativeClientSpec {
  const _InnerTubeNativeClientSpec({
    required this.clientIdHeader,
    required this.clientVersion,
    required this.userAgent,
    required this.clientContext,
    this.requiresVisitorData = false,
  });

  final String clientIdHeader;
  final String clientVersion;
  final String userAgent;
  final Map<String, Object?> clientContext;
  final bool requiresVisitorData;
}
