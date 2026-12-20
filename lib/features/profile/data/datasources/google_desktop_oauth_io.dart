import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';

const MethodChannel _nativeChannel = MethodChannel('com.dajov/updater');

const Set<String> _allowedAuthOrigins = <String>{
  'https://joyvert.github.io',
  'https://dajov-f86d5.web.app',
  'https://dajov-f86d5.firebaseapp.com',
};

typedef _AuthEndpoint = ({String host, String path});

Future<_AuthEndpoint?> _resolveReachableAuthEndpoint() async {
  // Priorizar GitHub Pages (185.199.x.x) porque muchos ISPs bloquean
  // la IP de Firebase Hosting 199.36.158.100 (*.web.app y *.firebaseapp.com).
  const List<_AuthEndpoint> candidates = <_AuthEndpoint>[
    (host: 'joyvert.github.io', path: '/Dajov/desktop-auth.html'),
    (host: 'dajov-f86d5.web.app', path: '/desktop-auth.html'),
    (host: 'dajov-f86d5.firebaseapp.com', path: '/desktop-auth.html'),
  ];
  for (final _AuthEndpoint endpoint in candidates) {
    final HttpClient client = HttpClient()
      ..connectionTimeout = const Duration(milliseconds: 2200);
    try {
      final HttpClientRequest req = await client
          .headUrl(Uri.https(endpoint.host, endpoint.path))
          .timeout(const Duration(milliseconds: 2400));
      final HttpClientResponse res =
          await req.close().timeout(const Duration(milliseconds: 2400));
      await res.drain<void>();
      if (res.statusCode >= 200 && res.statusCode < 400) {
        return endpoint;
      }
    } catch (_) {
      // Probar siguiente host disponible.
    } finally {
      client.close(force: true);
    }
  }
  return null;
}

/// Inicia sesión con Google en Windows y Android mediante un servidor loopback
/// local (`127.0.0.1`) y `desktop-auth.html`, priorizando GitHub Pages para no
/// depender de Firebase Hosting (`199.36.158.100`, bloqueado en varios ISPs).
Future<({String idToken, String? accessToken})?> signInWithGoogleDesktop() async {
  final _AuthEndpoint? endpoint = await _resolveReachableAuthEndpoint();
  if (endpoint == null) {
    throw StateError(
      'No se pudo conectar al portal de Google (tu red bloquea *.web.app / *.firebaseapp.com y joyvert.github.io aún no responde).',
    );
  }

  final HttpServer server = await HttpServer.bind(
    InternetAddress.loopbackIPv4,
    0,
  );
  final String state = '${DateTime.now().microsecondsSinceEpoch}';
  final Completer<({String idToken, String? accessToken})?> completer =
      Completer<({String idToken, String? accessToken})?>();

  final StreamSubscription<HttpRequest> sub = server.listen(
    (HttpRequest request) async {
      final String? origin = request.headers.value('origin');
      final String allowedOrigin =
          (origin != null && _allowedAuthOrigins.contains(origin))
              ? origin
              : 'https://${endpoint.host}';
      request.response.headers.set('Access-Control-Allow-Origin', allowedOrigin);
      request.response.headers
          .set('Access-Control-Allow-Methods', 'GET, OPTIONS');
      request.response.headers
          .set('Access-Control-Allow-Headers', 'Content-Type');
      request.response.headers
          .set('Access-Control-Allow-Private-Network', 'true');

      if (request.method.toUpperCase() == 'OPTIONS') {
        request.response.statusCode = HttpStatus.noContent;
        await request.response.close();
        return;
      }

      if (request.uri.path != '/callback') {
        request.response.statusCode = HttpStatus.notFound;
        await request.response.close();
        return;
      }

      final String? reqState = request.uri.queryParameters['state'];
      final String? reqPlatform = request.uri.queryParameters['platform'];
      final String? idToken = request.uri.queryParameters['idToken'];
      final String? accessToken = request.uri.queryParameters['accessToken'];
      final bool isAndroidReturn =
          Platform.isAndroid || reqPlatform == 'android';

      request.response.statusCode = HttpStatus.ok;
      request.response.headers.contentType = ContentType.html;
      request.response.write('''
<!DOCTYPE html>
<html lang="es">
<head>
  <meta charset="UTF-8">
  <title>Dajov — Sesión iniciada</title>
  <style>
    body { margin:0; min-height:100vh; display:flex; align-items:center; justify-content:center;
      background:#030304; color:#FAF8F6; font-family:system-ui,sans-serif; text-align:center; }
    .box { padding:28px 34px; border-radius:20px; background:#101013; border:1px solid rgba(255,94,0,0.4); }
    h2 { color:#FF5E00; margin:0 0 8px; }
    p { color:#B3AAA4; margin:0; }
  </style>
</head>
<body>
  <div class="box">
    <h2>¡Sesión iniciada con Google!</h2>
    <p>${isAndroidReturn ? 'Volviendo a la app de Dajov...' : 'Ya puedes cerrar esta pestaña y volver a Dajov.'}</p>
  </div>
  <script>
    setTimeout(function(){
      ${isAndroidReturn ? "window.location.href = 'dajov://auth-done';" : 'window.close();'}
    }, 250);
  </script>
</body>
</html>
''');
      await request.response.close();

      if (!completer.isCompleted) {
        if (reqState == state && idToken != null && idToken.isNotEmpty) {
          completer.complete((idToken: idToken, accessToken: accessToken));
        } else {
          completer.complete(null);
        }
      }
    },
    onError: (Object _) {
      if (!completer.isCompleted) completer.complete(null);
    },
  );

  try {
    final Uri authUri = Uri.https(
      endpoint.host,
      endpoint.path,
      <String, String>{
        'port': '${server.port}',
        'state': state,
        'platform': Platform.isAndroid ? 'android' : 'desktop',
      },
    );

    if (Platform.isAndroid) {
      await _nativeChannel.invokeMethod<String>(
        'openAuthUrl',
        <String, Object?>{'url': authUri.toString()},
      );
    } else if (Platform.isWindows) {
      await Process.run(
        'rundll32',
        <String>['url.dll,FileProtocolHandler', authUri.toString()],
      );
    } else {
      return null;
    }

    return await completer.future.timeout(
      const Duration(minutes: 3),
      onTimeout: () => null,
    );
  } finally {
    await sub.cancel();
    await server.close(force: true);
  }
}
