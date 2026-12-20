import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:math';

import 'package:web/web.dart' as web;

const String _kGoogleWebClientId =
    '973118652726-d76e7123su5a2611lkn6fmjqkcntscso.apps.googleusercontent.com';

bool shouldUseDirectGoogleOAuthWeb() {
  final String host = web.window.location.hostname.toLowerCase();
  if (host.endsWith('.web.app') || host.endsWith('.firebaseapp.com')) {
    return false;
  }
  return true;
}

String _resolveBasePath() {
  try {
    final String baseUri = web.document.baseURI;
    final String path = Uri.parse(baseUri).path;
    if (path.isEmpty) return '/';
    return path.endsWith('/') ? path : '$path/';
  } catch (_) {
    return '/';
  }
}

String _randomHex(int byteCount) {
  final Random rng = Random.secure();
  final StringBuffer sb = StringBuffer();
  for (int i = 0; i < byteCount; i++) {
    sb.write(rng.nextInt(256).toRadixString(16).padLeft(2, '0'));
  }
  return sb.toString();
}

String _encodeState(Map<String, String> payload) {
  return base64UrlEncode(utf8.encode(jsonEncode(payload))).replaceAll('=', '');
}

Uri _buildGoogleOAuthUri({
  required String mode,
  required String appState,
}) {
  final String origin = web.window.location.origin;
  final String basePath = _resolveBasePath();
  final String redirectUri = '$origin${basePath}desktop-auth.html';
  final String encodedState = _encodeState(<String, String>{
    'mode': mode,
    'appState': appState,
    'basePath': basePath,
  });

  return Uri.https(
    'accounts.google.com',
    '/o/oauth2/v2/auth',
    <String, String>{
      'client_id': _kGoogleWebClientId,
      'redirect_uri': redirectUri,
      'response_type': 'id_token token',
      'scope': 'openid email profile',
      'prompt': 'select_account',
      'nonce': _randomHex(16),
      'state': encodedState,
    },
  );
}

({String idToken, String? accessToken})? consumePendingWebOAuthResult() {
  final String rawHash = web.window.location.hash;
  if (!rawHash.contains('dajov_oauth=1')) return null;

  final String cleanHash =
      rawHash.startsWith('#') ? rawHash.substring(1) : rawHash;
  final Map<String, String> params = Uri.splitQueryString(cleanHash);
  final String idToken = (params['id_token'] ?? '').trim();
  final String accessToken = (params['access_token'] ?? '').trim();

  final String cleanUrl =
      '${web.window.location.pathname}${web.window.location.search}';
  web.window.history.replaceState(null, '', cleanUrl);

  if (idToken.isEmpty) return null;
  return (
    idToken: idToken,
    accessToken: accessToken.isEmpty ? null : accessToken,
  );
}

extension type _OAuthMessageData._(JSObject _) implements JSObject {
  external JSString? get type;
  external JSString? get idToken;
  external JSString? get accessToken;
  external JSString? get error;
  external JSString? get state;
}

Future<({String idToken, String? accessToken})?>
    signInWithGoogleDirectWeb() async {
  final String appState = _randomHex(12);
  final String origin = web.window.location.origin;
  final Uri popupAuthUri = _buildGoogleOAuthUri(
    mode: 'web-popup',
    appState: appState,
  );

  final web.Window? popup = web.window.open(
    popupAuthUri.toString(),
    'dajov_google_auth',
    'width=520,height=660,menubar=no,toolbar=no,location=yes,resizable=yes,scrollbars=yes',
  );

  if (popup == null) {
    // Si el navegador bloqueó el popup, redirigir en la misma pestaña sin
    // depender de sessionStorage ni de *.firebaseapp.com.
    final Uri redirectAuthUri = _buildGoogleOAuthUri(
      mode: 'web-redirect',
      appState: appState,
    );
    web.window.location.assign(redirectAuthUri.toString());
    return null;
  }

  final Completer<({String idToken, String? accessToken})?> completer =
      Completer<({String idToken, String? accessToken})?>();
  Timer? pollClosedTimer;

  late final JSFunction messageListener;
  messageListener = ((web.Event event) {
    if (!event.isA<web.MessageEvent>()) return;
    final web.MessageEvent messageEvent = event as web.MessageEvent;
    if (messageEvent.origin != origin) return;
    final JSAny? rawData = messageEvent.data;
    if (rawData == null || !rawData.isA<JSObject>()) return;

    final _OAuthMessageData data = _OAuthMessageData._(rawData as JSObject);
    if (data.type?.toDart != 'dajov-google-oauth') return;
    final String msgState = data.state?.toDart ?? '';
    if (msgState.isNotEmpty && msgState != appState) return;

    if (!completer.isCompleted) {
      final String idToken = data.idToken?.toDart.trim() ?? '';
      final String accessToken = data.accessToken?.toDart.trim() ?? '';
      if (idToken.isNotEmpty) {
        completer.complete((
          idToken: idToken,
          accessToken: accessToken.isEmpty ? null : accessToken,
        ));
      } else {
        completer.complete(null);
      }
    }
  }).toJS;

  web.window.addEventListener('message', messageListener);

  pollClosedTimer = Timer.periodic(
    const Duration(milliseconds: 500),
    (Timer timer) {
      if (completer.isCompleted) {
        timer.cancel();
        return;
      }
      if (popup.closed) {
        timer.cancel();
        // Pequeña espera por si postMessage llegó justo antes de cerrarse.
        Future<void>.delayed(const Duration(milliseconds: 400), () {
          if (!completer.isCompleted) {
            completer.complete(null);
          }
        });
      }
    },
  );

  try {
    return await completer.future.timeout(
      const Duration(minutes: 3),
      onTimeout: () => null,
    );
  } finally {
    pollClosedTimer.cancel();
    web.window.removeEventListener('message', messageListener);
    try {
      if (!popup.closed) popup.close();
    } catch (_) {}
  }
}
