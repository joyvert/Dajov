import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';

const MethodChannel _nativeChannel = MethodChannel('com.dajov/updater');

Future<String> _resolveReachableAuthHost() async {
  const List<String> candidates = <String>[
    'dajov-f86d5.web.app',
    'dajov-f86d5.firebaseapp.com',
  ];
  for (final String host in candidates) {
    final HttpClient client = HttpClient()
      ..connectionTimeout = const Duration(milliseconds: 2400);
    try {
      final HttpClientRequest req = await client
          .headUrl(Uri.https(host, '/desktop-auth.html'))
          .timeout(const Duration(milliseconds: 2600));
      final HttpClientResponse res =
          await req.close().timeout(const Duration(milliseconds: 2600));
      await res.drain<void>();
      if (res.statusCode >= 200 && res.statusCode < 400) {
        return host;
      }
    } catch (_) {
      // Probar dominio alterno si el ISP bloqueó este host.
    } finally {
      client.close(force: true);
    }
  }
  return 'dajov-f86d5.firebaseapp.com';
}

/// Inicia sesión con Google en Windows y Android mediante un servidor loopback
/// local (`127.0.0.1`) y la página autorizada en Firebase Hosting (`desktop-auth.html`),
/// con respaldo automático a `firebaseapp.com` si el ISP bloquea `.web.app`.
Future<({String idToken, String? accessToken})?> signInWithGoogleDesktop() async {
  final String authHost = await _resolveReachableAuthHost();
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
      final String allowedOrigin = (origin == 'https://dajov-f86d5.web.app' ||
              origin == 'https://dajov-f86d5.firebaseapp.com')
          ? origin!
          : 'https://$authHost';
      request.response.headers.set('Access-Control-Allow-Origin', allowedOrigin);
      request.response.headers.set('Access-Control-Allow-Methods', 'GET, OPTIONS');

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
      final String? idToken = request.uri.queryParameters['idToken'];
      final String? accessToken = request.uri.queryParameters['accessToken'];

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
    <p>Ya puedes cerrar esta pestaña y volver a Dajov.</p>
  </div>
  <script>setTimeout(function(){ window.close(); }, 900);</script>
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
      authHost,
      '/desktop-auth.html',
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
