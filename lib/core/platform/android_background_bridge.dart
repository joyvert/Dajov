import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

typedef AudioInterruptionCallback = void Function(String action);

/// Puente ligero hacia `MainActivity.kt` en Android para gestionar
/// `AudioFocus`, `WifiLock`, permiso de notificaciones (Android 13+) y
/// minimizar la tarea en segundo plano sin destruir el motor multimedia.
class AndroidBackgroundBridge {
  AndroidBackgroundBridge._() {
    if (_isAndroid) {
      _channel.setMethodCallHandler(_handleMethodCall);
    }
  }

  static final AndroidBackgroundBridge instance = AndroidBackgroundBridge._();

  static const MethodChannel _channel = MethodChannel('com.dajov/background');

  AudioInterruptionCallback? onAudioInterruption;

  static bool get _isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Future<Object?> _handleMethodCall(MethodCall call) async {
    if (call.method == 'onAudioInterruption') {
      final String? action = call.arguments as String?;
      if (action != null && action.isNotEmpty) {
        onAudioInterruption?.call(action);
      }
    }
    return null;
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
