import 'dart:async';
import 'dart:io';

class _ProxiedSource {
  const _ProxiedSource({
    required this.remoteUrl,
    required this.headers,
  });

  final String remoteUrl;
  final Map<String, String> headers;
}

/// Micro-proxy HTTP local (`127.0.0.1`) para plataformas nativas (Windows/Android/iOS).
///
/// YouTube (`googlevideo.com`) rechaza peticiones `GET` completas sin `Range`
/// en clientes móviles (`ANDROID` / `IOS`) con `403 Forbidden`. Este proxy traduce
/// las peticiones de `libmpv` / `ffmpeg` en descargas por bloques `Range` de
/// 512 KB directamente contra el CDN de Google desde la IP del usuario.
class LocalStreamProxy {
  LocalStreamProxy._();

  static final LocalStreamProxy instance = LocalStreamProxy._();

  static const int _initialChunkSize = 256 * 1024;
  static const int _chunkSize = 1024 * 1024;
  static const int _maxRegisteredEntries = 40;

  HttpServer? _server;
  Future<void>? _startingFuture;
  final HttpClient _httpClient = HttpClient()
    ..connectionTimeout = const Duration(seconds: 12);

  final Map<String, _ProxiedSource> _sources = <String, _ProxiedSource>{};
  int _counter = 0;

  Future<void> _ensureStarted() async {
    if (_server != null) return;
    if (_startingFuture != null) {
      await _startingFuture;
      return;
    }

    final Completer<void> completer = Completer<void>();
    _startingFuture = completer.future;

    try {
      final HttpServer server = await HttpServer.bind(
        InternetAddress.loopbackIPv4,
        0,
        shared: true,
      );
      _server = server;
      server.listen(
        _handleRequest,
        onError: (Object _) {},
      );
      completer.complete();
    } catch (error, stackTrace) {
      _startingFuture = null;
      completer.completeError(error, stackTrace);
    }
  }

  Future<String> registerUrl(
    String remoteUrl, {
    Map<String, String> headers = const <String, String>{},
  }) async {
    if (!remoteUrl.startsWith('http://') && !remoteUrl.startsWith('https://')) {
      return remoteUrl;
    }
    if (remoteUrl.startsWith('http://127.0.0.1:') ||
        remoteUrl.startsWith('http://localhost:')) {
      return remoteUrl;
    }

    await _ensureStarted();
    final HttpServer? server = _server;
    if (server == null) return remoteUrl;

    if (_sources.length >= _maxRegisteredEntries) {
      _sources.remove(_sources.keys.first);
    }

    final String token = 's${++_counter}_${DateTime.now().microsecondsSinceEpoch}';
    _sources[token] = _ProxiedSource(
      remoteUrl: remoteUrl,
      headers: Map<String, String>.unmodifiable(headers),
    );

    return 'http://127.0.0.1:${server.port}/stream/$token';
  }

  Future<void> _handleRequest(HttpRequest request) async {
    try {
      final List<String> segments = request.uri.pathSegments;
      if (segments.length < 2 || segments.first != 'stream') {
        request.response.statusCode = HttpStatus.notFound;
        await request.response.close();
        return;
      }

      final String token = segments[1];
      final _ProxiedSource? source = _sources[token];
      if (source == null) {
        request.response.statusCode = HttpStatus.notFound;
        await request.response.close();
        return;
      }

      final String? rangeHeader = request.headers.value(HttpHeaders.rangeHeader);
      final ({int start, int? end}) parsedRange = _parseRangeHeader(rangeHeader);
      final bool isRangeRequest = rangeHeader != null && rangeHeader.trim().isNotEmpty;
      final bool isHead = request.method.toUpperCase() == 'HEAD';

      // Primer bloque ligero (256 KB al inicio) para entregar el primer audio casi al instante.
      final int firstStart = parsedRange.start;
      final int targetInitialSize =
          firstStart == 0 ? _initialChunkSize : _chunkSize;
      final int firstChunkEnd = parsedRange.end != null
          ? (parsedRange.end! < firstStart + targetInitialSize - 1
              ? parsedRange.end!
              : firstStart + targetInitialSize - 1)
          : firstStart + targetInitialSize - 1;

      final HttpClientResponse firstRes = await _fetchChunk(
        source,
        start: firstStart,
        end: isHead ? firstStart : firstChunkEnd,
      );

      if (firstRes.statusCode != HttpStatus.ok &&
          firstRes.statusCode != HttpStatus.partialContent) {
        await firstRes.drain<void>();
        request.response.statusCode = firstRes.statusCode;
        await request.response.close();
        return;
      }

      final int? totalLength = _extractTotalLength(firstRes);
      final String? contentType = firstRes.headers.value(HttpHeaders.contentTypeHeader);

      int effectiveEnd;
      if (parsedRange.end != null) {
        effectiveEnd = totalLength != null && parsedRange.end! >= totalLength
            ? totalLength - 1
            : parsedRange.end!;
      } else if (totalLength != null && totalLength > 0) {
        effectiveEnd = totalLength - 1;
      } else {
        effectiveEnd = firstChunkEnd;
      }

      final int responseLength =
          totalLength != null ? (effectiveEnd - firstStart + 1) : -1;

      request.response.statusCode =
          isRangeRequest ? HttpStatus.partialContent : HttpStatus.ok;
      request.response.headers.set(HttpHeaders.acceptRangesHeader, 'bytes');
      if (contentType != null && contentType.isNotEmpty) {
        request.response.headers.set(HttpHeaders.contentTypeHeader, contentType);
      }
      if (responseLength >= 0) {
        request.response.headers.contentLength = responseLength;
      }
      if (isRangeRequest && totalLength != null) {
        request.response.headers.set(
          HttpHeaders.contentRangeHeader,
          'bytes $firstStart-$effectiveEnd/$totalLength',
        );
      }

      if (isHead) {
        await firstRes.drain<void>();
        await request.response.close();
        return;
      }

      bool clientClosed = false;
      unawaited(
        request.response.done.catchError((Object _) {
          clientClosed = true;
        }),
      );

      int cursor = firstStart;
      await for (final List<int> chunk in firstRes) {
        if (clientClosed) break;
        request.response.add(chunk);
        cursor += chunk.length;
      }

      // Continuar transmitiendo en bloques de 512 KB hasta completar el rango solicitado.
      while (!clientClosed &&
          (totalLength == null || cursor <= effectiveEnd)) {
        final int nextEnd = totalLength != null
            ? ((cursor + _chunkSize - 1) > effectiveEnd
                ? effectiveEnd
                : (cursor + _chunkSize - 1))
            : (cursor + _chunkSize - 1);

        if (nextEnd < cursor) break;

        final HttpClientResponse nextRes = await _fetchChunk(
          source,
          start: cursor,
          end: nextEnd,
        );

        if (nextRes.statusCode != HttpStatus.ok &&
            nextRes.statusCode != HttpStatus.partialContent) {
          await nextRes.drain<void>();
          break;
        }

        int received = 0;
        await for (final List<int> chunk in nextRes) {
          if (clientClosed) break;
          request.response.add(chunk);
          received += chunk.length;
        }

        if (received == 0) break;
        cursor += received;

        if (nextRes.statusCode == HttpStatus.ok && totalLength == null) {
          break;
        }
      }

      await request.response.flush();
      await request.response.close();
    } catch (_) {
      try {
        await request.response.close();
      } catch (_) {}
    }
  }

  Future<HttpClientResponse> _fetchChunk(
    _ProxiedSource source, {
    required int start,
    required int end,
  }) async {
    final Uri uri = Uri.parse(source.remoteUrl);
    final HttpClientRequest req = await _httpClient.getUrl(uri);
    source.headers.forEach((String k, String v) {
      req.headers.set(k, v);
    });
    req.headers.set(HttpHeaders.rangeHeader, 'bytes=$start-$end');
    return req.close();
  }

  static ({int start, int? end}) _parseRangeHeader(String? header) {
    if (header == null || header.isEmpty) {
      return (start: 0, end: null);
    }
    final RegExpMatch? match =
        RegExp(r'bytes=(\d+)-(\d*)').firstMatch(header.trim());
    if (match == null) {
      return (start: 0, end: null);
    }
    final int start = int.tryParse(match.group(1) ?? '') ?? 0;
    final String? endStr = match.group(2);
    final int? end =
        (endStr != null && endStr.isNotEmpty) ? int.tryParse(endStr) : null;
    return (start: start, end: end);
  }

  static int? _extractTotalLength(HttpClientResponse res) {
    final String? contentRange =
        res.headers.value(HttpHeaders.contentRangeHeader);
    if (contentRange != null) {
      final RegExpMatch? match =
          RegExp(r'bytes\s+\d+-\d+/(\d+)').firstMatch(contentRange);
      if (match != null) {
        return int.tryParse(match.group(1)!);
      }
    }
    if (res.statusCode == HttpStatus.ok && res.contentLength > 0) {
      return res.contentLength;
    }
    return null;
  }

  Future<void> dispose() async {
    _sources.clear();
    _httpClient.close(force: true);
    await _server?.close(force: true);
    _server = null;
  }
}
