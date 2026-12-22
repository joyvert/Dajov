import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

typedef AudioInterruptionCallback = void Function(String action);
typedef MediaNotificationActionCallback = void Function(
  String action,
  int positionMs,
);

/// Puente nativo hacia `MainActivity.kt` y `DajovMediaPlaybackService.kt` en Android
/// para gestionar `MediaSession`, la tarjeta multimedia en la barra de notificaciones
/// y pantalla de bloqueo, `AudioFocus`, `WifiLock`, permiso de notificaciones y
/// minimizado a segundo plano sin destruir el motor multimedia.
class AndroidBackgroundBridge {
  AndroidBackgroundBridge._() {
    if (_isAndroid) {
      _channel.setMethodCallHandler(_handleMethodCall);
      unawaited(refreshHeadphonesConnected());
    }
  }

  static final AndroidBackgroundBridge instance = AndroidBackgroundBridge._();

  static const MethodChannel _channel = MethodChannel('com.dajov/background');

  final ValueNotifier<bool> headphonesConnected = ValueNotifier<bool>(false);
  final ValueNotifier<bool> nativeAudioLimiterActive =
      ValueNotifier<bool>(false);
  AudioInterruptionCallback? onAudioInterruption;
  MediaNotificationActionCallback? onMediaAction;

  static bool get _isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Future<Object?> _handleMethodCall(MethodCall call) async {
    if (call.method == 'onAudioInterruption') {
      final String? action = call.arguments as String?;
      if (action != null && action.isNotEmpty) {
        onAudioInterruption?.call(action);
      }
      return null;
    }

    if (call.method == 'onMediaAction') {
      final Object? args = call.arguments;
      if (args is Map<Object?, Object?>) {
        final String? action = args['action'] as String?;
        final int posMs = (args['positionMs'] as num?)?.toInt() ?? -1;
        if (action != null && action.isNotEmpty) {
          onMediaAction?.call(action, posMs);
        }
      }
      return null;
    }

    if (call.method == 'onHeadphonesChanged') {
      final bool connected = (call.arguments as bool?) ?? false;
      if (headphonesConnected.value != connected) {
        headphonesConnected.value = connected;
      }
      return null;
    }

    if (call.method == 'onNativeLimiterChanged') {
      final bool active = (call.arguments as bool?) ?? false;
      if (nativeAudioLimiterActive.value != active) {
        nativeAudioLimiterActive.value = active;
      }
      return null;
    }

    return null;
  }

  Future<bool> isMeteredNetwork() async {
    if (!_isAndroid) return false;
    try {
      final bool? metered =
          await _channel.invokeMethod<bool>('isMeteredNetwork');
      return metered ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> refreshHeadphonesConnected() async {
    if (!_isAndroid) return false;
    try {
      final bool? connected =
          await _channel.invokeMethod<bool>('areHeadphonesConnected');
      final bool value = connected ?? false;
      if (headphonesConnected.value != value) {
        headphonesConnected.value = value;
      }
      return value;
    } catch (_) {
      return false;
    }
  }

  Future<bool> moveToBackground() async {
    if (!_isAndroid) return false;
    try {
      final bool? moved = await _channel.invokeMethod<bool>('moveToBackground');
      return moved ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> setHighVolumeMode(bool enabled) async {
    if (!_isAndroid) return;
    try {
      await _channel.invokeMethod<bool>(
        'setHighVolumeMode',
        <String, Object>{'enabled': enabled},
      );
    } catch (_) {
      // Ignorar si el canal aún no está adjunto a una Activity visible.
    }
  }

  Future<void> setPlaybackActive(bool active) async {
    if (!_isAndroid) return;
    try {
      await _channel.invokeMethod<bool>(
        'setPlaybackActive',
        <String, Object>{'active': active},
      );
    } catch (_) {
      // Ignorar si el canal aún no está adjunto a una Activity visible.
    }
  }

  Future<void> updateMediaNotification({
    required String title,
    required String artist,
    required String album,
    String? artworkUrl,
    required int durationMs,
    required int positionMs,
    required bool isPlaying,
    required bool isBuffering,
  }) async {
    if (!_isAndroid) return;
    try {
      await _channel.invokeMethod<bool>(
        'updateMediaNotification',
        <String, Object?>{
          'title': title,
          'artist': artist,
          'album': album,
          'artworkUrl': artworkUrl,
          'durationMs': durationMs,
          'positionMs': positionMs,
          'isPlaying': isPlaying,
          'isBuffering': isBuffering,
        },
      );
    } catch (_) {
      // Ignorar si la Activity aún está inicializando el canal.
    }
  }

  Future<void> stopMediaNotification() async {
    if (!_isAndroid) return;
    try {
      await _channel.invokeMethod<bool>('stopMediaNotification');
    } catch (_) {
      // Ignorar si ya fue detenido.
    }
  }

  Future<bool> requestNotificationPermission() async {
    if (!_isAndroid) return true;
    try {
      final bool? enabled =
          await _channel.invokeMethod<bool>('requestNotificationPermission');
      return enabled ?? true;
    } catch (_) {
      return true;
    }
  }

  Future<bool> areNotificationsEnabled() async {
    if (!_isAndroid) return true;
    try {
      final bool? enabled =
          await _channel.invokeMethod<bool>('areNotificationsEnabled');
      return enabled ?? true;
    } catch (_) {
      return true;
    }
  }

  Future<void> openNotificationSettings() async {
    if (!_isAndroid) return;
    try {
      await _channel.invokeMethod<bool>('openNotificationSettings');
    } catch (_) {
      // Ignorar si no se pudo abrir configuración.
    }
  }
}
