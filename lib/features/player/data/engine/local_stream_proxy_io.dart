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
/// las peticiones de `libmpv` / `ffmpeg` en descargas por bloques `Range`
/// con timeouts estrictos y reintento automático de bloques para evitar bloqueos.
class LocalStreamProxy {
  LocalStreamProxy._();

  static final LocalStreamProxy instance = LocalStreamProxy._();

  static const int _initialChunkSize = 256 * 1024;
  static const int _chunkSize = 512 * 1024;
  static const int _flushThresholdBytes = 64 * 1024;
  static const int _maxRegisteredEntries = 240;
  static const Duration _chunkTimeout = Duration(seconds: 12);

  HttpServer? _server;
  Future<void>? _startingFuture;
  final HttpClient _httpClient = HttpClient()
    ..connectionTimeout = const Duration(seconds: 10)
    ..idleTimeout = const Duration(seconds: 15)
    ..maxConnectionsPerHost = 16
    ..userAgent = null;

  final Map<String, _ProxiedSource> _sources = <String, _ProxiedSource>{};
  final Map<String, String> _urlToToken = <String, String>{};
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

    final String? existingToken = _urlToToken[remoteUrl];
    if (existingToken != null && _sources.containsKey(existingToken)) {
      final _ProxiedSource existing = _sources.remove(existingToken)!;
      _sources[existingToken] = existing;
      return 'http://127.0.0.1:${server.port}/stream/$existingToken';
    }

    if (_sources.length >= _maxRegisteredEntries) {
      final String evictedToken = _sources.keys.first;
      final _ProxiedSource? evicted = _sources.remove(evictedToken);
      if (evicted != null && _urlToToken[evicted.remoteUrl] == evictedToken) {
        _urlToToken.remove(evicted.remoteUrl);
      }
    }

    final String token = 's${++_counter}_${DateTime.now().microsecondsSinceEpoch}';
    _sources[token] = _ProxiedSource(
      remoteUrl: remoteUrl,
      headers: Map<String, String>.unmodifiable(headers),
    );
    _urlToToken[remoteUrl] = token;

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
      final _ProxiedSource? source = _sources.remove(token);
      if (source == null) {
        request.response.statusCode = HttpStatus.notFound;
        await request.response.close();
        return;
      }
      // Refrescar orden LRU para que los flujos activos de Video + Audio jamás se expulsen.
      _sources[token] = source;

      final String? rangeHeader = request.headers.value(HttpHeaders.rangeHeader);
      final ({int start, int? end}) parsedRange = _parseRangeHeader(rangeHeader);
      final bool isRangeRequest = rangeHeader != null && rangeHeader.trim().isNotEmpty;
      final bool isHead = request.method.toUpperCase() == 'HEAD';

      final int firstStart = parsedRange.start;
      // Mantener siempre 256 KB en el primer bloque de cada solicitud (incluyendo seeks)
      // para arranque instantáneo y compatibilidad 100% sin 403 en streams Opus 48 kHz (VISIONOS).
      const int targetInitialSize = _initialChunkSize;
      final int firstChunkEnd = parsedRange.end != null
          ? (parsedRange.end! < firstStart + targetInitialSize - 1
              ? parsedRange.end!
              : firstStart + targetInitialSize - 1)
          : firstStart + targetInitialSize - 1;

      final HttpClientResponse firstRes = await _fetchChunkWithRetry(
        source,
        start: firstStart,
        end: isHead ? firstStart : firstChunkEnd,
      );

      if (firstRes.statusCode != HttpStatus.ok &&
          firstRes.statusCode != HttpStatus.partialContent) {
        final String? upstreamRange =
            firstRes.headers.value(HttpHeaders.contentRangeHeader);
        await firstRes.drain<void>();
        request.response.statusCode = firstRes.statusCode;
        if (upstreamRange != null && upstreamRange.isNotEmpty) {
          request.response.headers
              .set(HttpHeaders.contentRangeHeader, upstreamRange);
        }
        await request.response.close();
        return;
      }

      final bool upstreamHonoredRange =
          firstRes.statusCode == HttpStatus.partialContent;

      // Si libmpv pidió un desplazamiento intermedio (bytes=offset-) pero un
      // servidor externo ignoró Range y devolvió 200 OK desde el byte 0, no se
      // debe disfrazar como 206 Partial Content porque corrompería el frame AAC/Opus.
      if (firstStart > 0 && !upstreamHonoredRange) {
        await firstRes.drain<void>();
        request.response.statusCode = HttpStatus.requestedRangeNotSatisfiable;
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

      final int responseLength = (upstreamHonoredRange && totalLength != null)
          ? (effectiveEnd - firstStart + 1)
          : (!upstreamHonoredRange && firstRes.contentLength > 0
              ? firstRes.contentLength
              : -1);

      request.response.bufferOutput = false;
      request.response.statusCode = (isRangeRequest && upstreamHonoredRange)
          ? HttpStatus.partialContent
          : HttpStatus.ok;
      request.response.headers.set(
        HttpHeaders.acceptRangesHeader,
        upstreamHonoredRange ? 'bytes' : 'none',
      );
      if (contentType != null && contentType.isNotEmpty) {
        request.response.headers.set(HttpHeaders.contentTypeHeader, contentType);
      }
      if (responseLength >= 0) {
        request.response.headers.contentLength = responseLength;
      }
      if (isRangeRequest && upstreamHonoredRange && totalLength != null) {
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

      int unflushedBytes = 0;

      Future<bool> flushPendingSafe() async {
        if (clientClosed || unflushedBytes == 0) return !clientClosed;
        try {
          unflushedBytes = 0;
          await request.response.flush();
          return !clientClosed;
        } catch (_) {
          clientClosed = true;
          return false;
        }
      }

      Future<bool> writeChunkSafe(List<int> chunk) async {
        if (clientClosed) return false;
        try {
          request.response.add(chunk);
          unflushedBytes += chunk.length;
          // Backpressure coalescido cada 64 KB: mantiene RAM <= 64 KB y detecta
          // desconexiones tras un seek sin bloquear Video 720p + Audio HQ con
          // decenas de micro-flushes por bloque en celulares.
          if (unflushedBytes >= _flushThresholdBytes) {
            return await flushPendingSafe();
          }
          return !clientClosed;
        } catch (_) {
          clientClosed = true;
          return false;
        }
      }

      int cursor = firstStart;
      final ({int bytesWritten, bool completed}) firstPipe = await _pipeResponse(
        firstRes,
        onChunk: writeChunkSafe,
      );
      await flushPendingSafe();
      cursor += firstPipe.bytesWritten;

      // Si el servidor origen devolvió 200 OK (flujo completo sin Range), ya
      // entregó todo el archivo en firstPipe: no pedir rangos adicionales.
      if (!upstreamHonoredRange) {
        if (!clientClosed) {
          await request.response.flush();
        }
        await request.response.close();
        return;
      }

      // Continuar transmitiendo en bloques de 512 KB hasta completar el rango solicitado,
      // con timeout por bloque y reintentos con backoff ante microcortes de red móvil.
      while (!clientClosed &&
          (totalLength == null || cursor <= effectiveEnd)) {
        final int nextEnd = totalLength != null
            ? ((cursor + _chunkSize - 1) > effectiveEnd
                ? effectiveEnd
                : (cursor + _chunkSize - 1))
            : (cursor + _chunkSize - 1);

        if (nextEnd < cursor) break;

        HttpClientResponse? nextRes;
        try {
          nextRes = await _fetchChunkWithRetry(
            source,
            start: cursor,
            end: nextEnd,
          );
        } catch (_) {
          break;
        }

        // En bloques con cursor > 0 exigir 206 Partial Content para jamás inyectar
        // cabeceras desde el byte 0 en mitad de la pista de audio.
        if (nextRes.statusCode != HttpStatus.partialContent) {
          await nextRes.drain<void>();
          break;
        }

        final ({int bytesWritten, bool completed}) piped = await _pipeResponse(
          nextRes,
          onChunk: writeChunkSafe,
        );
        await flushPendingSafe();
        if (piped.bytesWritten == 0) break;
        cursor += piped.bytesWritten;

        if (!piped.completed && !clientClosed) {
          // Intentar reanudar desde el último offset recibido si hubo timeout parcial.
          continue;
        }

        if (nextRes.statusCode == HttpStatus.ok && totalLength == null) {
          break;
        }
      }

      if (!clientClosed) {
        await request.response.flush();
      }
      await request.response.close();
    } catch (_) {
      try {
        await request.response.close();
      } catch (_) {}
    }
  }

  Future<({int bytesWritten, bool completed})> _pipeResponse(
    HttpClientResponse response, {
    required Future<bool> Function(List<int> chunk) onChunk,
  }) async {
    int written = 0;
    final StreamIterator<List<int>> iterator =
        StreamIterator<List<int>>(response);
    try {
      while (await iterator.moveNext().timeout(_chunkTimeout)) {
        final List<int> chunk = iterator.current;
        if (!await onChunk(chunk)) {
          return (bytesWritten: written, completed: false);
        }
        written += chunk.length;
      }
      return (bytesWritten: written, completed: true);
    } catch (_) {
      return (bytesWritten: written, completed: false);
    } finally {
      unawaited(iterator.cancel());
    }
  }

  static bool _isRetryableStatus(int statusCode) {
    return statusCode == HttpStatus.tooManyRequests ||
        statusCode == HttpStatus.requestTimeout ||
        statusCode == HttpStatus.internalServerError ||
        statusCode == HttpStatus.badGateway ||
        statusCode == HttpStatus.serviceUnavailable ||
        statusCode == HttpStatus.gatewayTimeout;
  }

  Future<HttpClientResponse> _fetchChunkWithRetry(
    _ProxiedSource source, {
    required int start,
    required int end,
  }) async {
    const List<Duration> retryDelays = <Duration>[
      Duration(milliseconds: 220),
      Duration(milliseconds: 600),
    ];

    for (int attempt = 0; attempt <= retryDelays.length; attempt++) {
      try {
        final HttpClientResponse res =
            await _fetchChunk(source, start: start, end: end);
        if (_isRetryableStatus(res.statusCode) &&
            attempt < retryDelays.length) {
          await res.drain<void>();
          await Future<void>.delayed(retryDelays[attempt]);
          continue;
        }
        return res;
      } catch (_) {
        if (attempt >= retryDelays.length) rethrow;
        await Future<void>.delayed(retryDelays[attempt]);
      }
    }

    return _fetchChunk(source, start: start, end: end);
  }

  Future<HttpClientResponse> _fetchChunk(
    _ProxiedSource source, {
    required int start,
    required int end,
  }) async {
    final Uri uri = Uri.parse(source.remoteUrl);
    final HttpClientRequest req =
        await _httpClient.getUrl(uri).timeout(_chunkTimeout);
    source.headers.forEach((String k, String v) {
      req.headers.set(k, v);
    });
    req.headers.set(HttpHeaders.rangeHeader, 'bytes=$start-$end');
    return req.close().timeout(_chunkTimeout);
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
    _urlToToken.clear();
    _httpClient.close(force: true);
    await _server?.close(force: true);
    _server = null;
  }
}
