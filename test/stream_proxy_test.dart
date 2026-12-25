import 'dart:io';
import 'dart:typed_data';

import 'package:dajov/features/player/data/engine/dajov_media_engine.dart';
import 'package:dajov/features/player/data/engine/local_stream_proxy.dart';
import 'package:dajov/features/search/domain/entities/search_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('LocalStreamProxy range integrity & retry resilience', () {
    late HttpServer upstream;
    late Uint8List payload;

    setUp(() async {
      // 1.2 MB deterministic payload (spans initial 256 KB + multiple 512 KB chunks)
      payload = Uint8List.fromList(
        List<int>.generate(1200 * 1024, (int i) => i & 0xFF),
      );
    });

    tearDown(() async {
      await upstream.close(force: true);
    });

    test('streams full multi-chunk payload identically via 206 Range requests',
        () async {
      int transientFailuresLeft = 1;
      upstream = await HttpServer.bind(InternetAddress.loopbackIPv6, 0);
      upstream.listen((HttpRequest req) async {
        final String? range = req.headers.value(HttpHeaders.rangeHeader);
        expect(range, isNotNull);
        final RegExpMatch m = RegExp(r'bytes=(\d+)-(\d+)').firstMatch(range!)!;
        final int start = int.parse(m.group(1)!);
        final int requestedEnd = int.parse(m.group(2)!);
        final int end =
            requestedEnd >= payload.length ? payload.length - 1 : requestedEnd;

        // Simulate one transient 503 on the second chunk (past 256 KB)
        if (start > 0 && transientFailuresLeft > 0) {
          transientFailuresLeft--;
          req.response.statusCode = HttpStatus.serviceUnavailable;
          await req.response.close();
          return;
        }

        final Uint8List slice = Uint8List.sublistView(payload, start, end + 1);
        req.response.statusCode = HttpStatus.partialContent;
        req.response.headers.set(HttpHeaders.contentTypeHeader, 'audio/mp4');
        req.response.headers.set(
          HttpHeaders.contentRangeHeader,
          'bytes $start-$end/${payload.length}',
        );
        req.response.headers.contentLength = slice.length;
        req.response.add(slice);
        await req.response.close();
      });

      final String proxied = await LocalStreamProxy.instance.registerUrl(
        'http://[::1]:${upstream.port}/audio.m4a',
      );

      final HttpClient client = HttpClient();
      addTearDown(() => client.close(force: true));
      final HttpClientRequest getReq = await client.getUrl(Uri.parse(proxied));
      final HttpClientResponse getRes = await getReq.close();

      expect(getRes.statusCode, HttpStatus.ok);
      final BytesBuilder received = BytesBuilder(copy: false);
      await for (final List<int> chunk in getRes) {
        received.add(chunk);
      }

      final Uint8List out = received.takeBytes();
      expect(out.length, payload.length);
      expect(out, equals(payload));
    });

    test(
        'rejects offset>0 when upstream ignores Range with 200 OK instead of corrupting stream',
        () async {
      upstream = await HttpServer.bind(InternetAddress.loopbackIPv6, 0);
      upstream.listen((HttpRequest req) async {
        // Upstream ignores Range header and sends 200 OK from byte 0
        final Uint8List tiny = Uint8List.sublistView(payload, 0, 4096);
        req.response.statusCode = HttpStatus.ok;
        req.response.headers.set(HttpHeaders.contentTypeHeader, 'audio/mp4');
        req.response.headers.contentLength = tiny.length;
        req.response.add(tiny);
        await req.response.close();
      });

      final String proxied = await LocalStreamProxy.instance.registerUrl(
        'http://[::1]:${upstream.port}/non_range.m4a',
      );

      final HttpClient client = HttpClient();
      addTearDown(() => client.close(force: true));
      final HttpClientRequest rangeReq =
          await client.getUrl(Uri.parse(proxied));
      rangeReq.headers.set(HttpHeaders.rangeHeader, 'bytes=262144-');
      final HttpClientResponse rangeRes = await rangeReq.close();
      await rangeRes.drain<void>();

      expect(
        rangeRes.statusCode,
        HttpStatus.requestedRangeNotSatisfiable,
      );
    });

    test(
        'serves concurrent video + audio streams and mid-stream seeks cleanly with backpressure',
        () async {
      final Uint8List videoPayload = Uint8List.fromList(
        List<int>.generate(1500 * 1024, (int i) => (i * 7) & 0xFF),
      );
      final Uint8List audioPayload = Uint8List.fromList(
        List<int>.generate(900 * 1024, (int i) => (i * 13) & 0xFF),
      );

      upstream = await HttpServer.bind(InternetAddress.loopbackIPv6, 0);
      upstream.listen((HttpRequest req) async {
        final Uint8List data =
            req.uri.path.contains('video') ? videoPayload : audioPayload;
        final String? range = req.headers.value(HttpHeaders.rangeHeader);
        final RegExpMatch m = RegExp(r'bytes=(\d+)-(\d+)').firstMatch(range!)!;
        final int start = int.parse(m.group(1)!);
        final int requestedEnd = int.parse(m.group(2)!);
        final int end =
            requestedEnd >= data.length ? data.length - 1 : requestedEnd;
        final Uint8List slice = Uint8List.sublistView(data, start, end + 1);

        req.response.statusCode = HttpStatus.partialContent;
        req.response.headers.set(
          HttpHeaders.contentTypeHeader,
          req.uri.path.contains('video') ? 'video/mp4' : 'audio/webm',
        );
        req.response.headers.set(
          HttpHeaders.contentRangeHeader,
          'bytes $start-$end/${data.length}',
        );
        req.response.headers.contentLength = slice.length;
        req.response.add(slice);
        await req.response.close();
      });

      final String proxiedVideo = await LocalStreamProxy.instance.registerUrl(
        'http://[::1]:${upstream.port}/video.mp4',
      );
      final String proxiedAudio = await LocalStreamProxy.instance.registerUrl(
        'http://[::1]:${upstream.port}/audio.webm',
      );

      final HttpClient client = HttpClient();
      addTearDown(() => client.close(force: true));

      Future<Uint8List> download(String url, {int? fromByte}) async {
        final HttpClientRequest req = await client.getUrl(Uri.parse(url));
        if (fromByte != null) {
          req.headers.set(HttpHeaders.rangeHeader, 'bytes=$fromByte-');
        }
        final HttpClientResponse res = await req.close();
        expect(
          res.statusCode,
          fromByte != null ? HttpStatus.partialContent : HttpStatus.ok,
        );
        final BytesBuilder builder = BytesBuilder(copy: false);
        await for (final List<int> chunk in res) {
          builder.add(chunk);
        }
        return builder.takeBytes();
      }

      final List<Uint8List> results = await Future.wait<Uint8List>(<Future<Uint8List>>[
        download(proxiedVideo),
        download(proxiedAudio),
        download(proxiedVideo, fromByte: 524288),
        download(proxiedAudio, fromByte: 262144),
      ]);

      expect(results[0], equals(videoPayload));
      expect(results[1], equals(audioPayload));
      expect(results[2], equals(Uint8List.sublistView(videoPayload, 524288)));
      expect(results[3], equals(Uint8List.sublistView(audioPayload, 262144)));
    });

    test('deduplicates repeated URL registrations and preserves ordered video fallbacks',
        () async {
      upstream = await HttpServer.bind(InternetAddress.loopbackIPv6, 0);
      final String target = 'http://[::1]:${upstream.port}/track_720p.mp4';
      final String first = await LocalStreamProxy.instance.registerUrl(target);
      final String second = await LocalStreamProxy.instance.registerUrl(target);
      expect(second, equals(first));

      final ResolvedMediaStreams streams = ResolvedMediaStreams(
        videoId: 'abc123xyz00',
        audioUrl: 'https://cdn.example/audio.webm',
        videoUrl: 'https://cdn.example/v720.mp4',
        videoQualityLabel: '720p',
        videoFallbacks: const <ResolvedVideoCandidate>[
          ResolvedVideoCandidate(
            url: 'https://cdn.example/v720.mp4',
            qualityLabel: '720p',
          ),
          ResolvedVideoCandidate(
            url: 'https://cdn.example/v480.mp4',
            qualityLabel: '480p',
          ),
          ResolvedVideoCandidate(
            url: 'https://cdn.example/mux360.mp4',
            isMuxed: true,
            qualityLabel: '360p',
          ),
        ],
        expiresAt: DateTime.now().add(const Duration(hours: 1)),
      );

      final List<ResolvedVideoCandidate> cascade = streams.allVideoCandidates;
      expect(cascade.length, 3);
      expect(cascade[0].qualityLabel, '720p');
      expect(cascade[1].qualityLabel, '480p');
      expect(cascade[2].isMuxed, isTrue);

      expect(
        DajovMediaEngine.isNonFatalEngineNotice(
          'Hardware decoding failed, falling back to software decoding.',
        ),
        isTrue,
      );
      expect(
        DajovMediaEngine.isNonFatalEngineNotice(
          'mediacodec: codec profile rejected',
        ),
        isTrue,
      );
      expect(
        DajovMediaEngine.isNonFatalEngineNotice(
          'Failed to open http://127.0.0.1:5000/stream/s1: 403 Forbidden',
        ),
        isFalse,
      );
    });
  });
}
