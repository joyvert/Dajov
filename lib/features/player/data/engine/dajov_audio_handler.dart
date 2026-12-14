import 'dart:async';
import 'dart:ui' show Color;

import 'package:audio_service/audio_service.dart';
import 'package:dajov/core/platform/android_background_bridge.dart';
import 'package:dajov/features/player/data/engine/dajov_media_engine.dart';
import 'package:dajov/features/player/domain/entities/dajov_track.dart';
import 'package:flutter/foundation.dart';

class DajovAudioHandler extends BaseAudioHandler with SeekHandler {
  DajovAudioHandler({
    required DajovMediaEngine engine,
    this.isNativeServiceConnected = false,
  }) : _engine = engine {
    _bindEngineStreams();
    _bindAndroidAudioInterruptions();
  }

  final DajovMediaEngine _engine;
  final bool isNativeServiceConnected;
  final List<StreamSubscription<dynamic>> _subscriptions =
      <StreamSubscription<dynamic>>[];

  Duration _lastBroadcastPosition = Duration.zero;
  bool _pausedByTransientFocusLoss = false;
  double? _volumeBeforeDuck;

  Future<void> Function()? onSkipToNext;
  Future<void> Function()? onSkipToPrevious;

  void _bindAndroidAudioInterruptions() {
    AndroidBackgroundBridge.instance.onAudioInterruption = (String action) {
      switch (action) {
        case 'pause':
          _pausedByTransientFocusLoss = false;
          if (_engine.isPlaying) {
            unawaited(pause());
          }
        case 'pause_transient':
          if (_engine.isPlaying) {
            _pausedByTransientFocusLoss = true;
            unawaited(_engine.pause());
            _broadcastState();
          }
        case 'duck':
          if (_engine.isPlaying && _volumeBeforeDuck == null) {
            _volumeBeforeDuck = _engine.normalizedVolume;
            unawaited(
              _engine.setVolume((_volumeBeforeDuck! * 0.28).clamp(0.05, 1.0)),
            );
          }
        case 'gain':
          if (_volumeBeforeDuck != null) {
            final double restored = _volumeBeforeDuck!;
            _volumeBeforeDuck = null;
            unawaited(_engine.setVolume(restored));
          }
          if (_pausedByTransientFocusLoss) {
            _pausedByTransientFocusLoss = false;
            unawaited(play());
          }
      }
    };
  }

  void _bindEngineStreams() {
    _subscriptions.add(
      _engine.playingStream.listen((bool playing) {
        if (playing) {
          unawaited(AndroidBackgroundBridge.instance.setPlaybackActive(true));
        }
        _broadcastState();
      }),
    );
    _subscriptions.add(
      _engine.bufferingStream.listen((_) => _broadcastState()),
    );
    _subscriptions.add(
      _engine.completedStream.listen((bool completed) {
        if (completed) {
          _broadcastState(completed: true);
        }
      }),
    );
    _subscriptions.add(
      _engine.durationStream.listen((Duration duration) {
        final MediaItem? current = mediaItem.valueOrNull;
        if (current != null &&
            duration > Duration.zero &&
            current.duration != duration) {
          mediaItem.add(current.copyWith(duration: duration));
          _broadcastState();
        }
      }),
    );
    _subscriptions.add(
      _engine.positionStream.listen((Duration position) {
        final int jumpMs =
            (position.inMilliseconds - _lastBroadcastPosition.inMilliseconds)
                .abs();
        _lastBroadcastPosition = position;
        // Re-sincronizar la barra de progreso de la notificación si hubo un salto (seek).
        if (jumpMs > 2200) {
          _broadcastState();
        }
      }),
    );
  }

  void updateNowPlaying(DajovTrack track, {Duration? resolvedDuration}) {
    final Uri? artUri =
        track.artworkUrl != null && track.artworkUrl!.isNotEmpty
            ? Uri.tryParse(track.artworkUrl!)
            : null;
    final Duration effectiveDuration =
        (resolvedDuration != null && resolvedDuration > Duration.zero)
            ? resolvedDuration
            : track.duration;

    unawaited(AndroidBackgroundBridge.instance.setPlaybackActive(true));

    mediaItem.add(
      MediaItem(
        id: track.id,
        title: track.title,
        artist: track.artist,
        album: track.album,
        duration: effectiveDuration > Duration.zero ? effectiveDuration : null,
        artUri: artUri,
      ),
    );
    _broadcastState();
  }

  void syncPlaybackState() {
    _broadcastState();
  }

  void _broadcastState({bool completed = false}) {
    final bool playing = _engine.isPlaying;
    final bool buffering = _engine.isBuffering;
    final Duration currentPos = _engine.position;
    _lastBroadcastPosition = currentPos;

    final AudioProcessingState processingState;
    if (completed) {
      processingState = AudioProcessingState.completed;
    } else if (buffering) {
      processingState = AudioProcessingState.buffering;
    } else if (mediaItem.valueOrNull == null) {
      processingState = AudioProcessingState.idle;
    } else {
      processingState = AudioProcessingState.ready;
    }

    playbackState.add(
      playbackState.value.copyWith(
        controls: <MediaControl>[
          MediaControl.skipToPrevious,
          if (playing) MediaControl.pause else MediaControl.play,
          MediaControl.skipToNext,
          MediaControl.stop,
        ],
        systemActions: const <MediaAction>{
          MediaAction.seek,
          MediaAction.seekForward,
          MediaAction.seekBackward,
          MediaAction.playPause,
          MediaAction.skipToNext,
          MediaAction.skipToPrevious,
        },
        androidCompactActionIndices: const <int>[0, 1, 2],
        processingState: processingState,
        playing: playing,
        updatePosition: currentPos,
        bufferedPosition: _engine.buffered,
        speed: playing ? 1.0 : 0.0,
      ),
    );
  }

  @override
  Future<void> play() async {
    _pausedByTransientFocusLoss = false;
    unawaited(AndroidBackgroundBridge.instance.setPlaybackActive(true));
    await _engine.play();
    _broadcastState();
  }

  @override
  Future<void> pause() async {
    _pausedByTransientFocusLoss = false;
    await _engine.pause();
    _broadcastState();
  }

  @override
  Future<void> seek(Duration position) async {
    await _engine.seek(position);
    _broadcastState();
  }

  @override
  Future<void> skipToNext() async {
    final Future<void> Function()? callback = onSkipToNext;
    if (callback != null) {
      await callback();
    }
  }

  @override
  Future<void> skipToPrevious() async {
    final Future<void> Function()? callback = onSkipToPrevious;
    if (callback != null) {
      await callback();
    }
  }

  @override
  Future<void> onTaskRemoved() async {
    // Si la música está pausada y el usuario cierra la tarjeta de apps recientes,
    // limpiar el servicio y quitar la notificación; si está sonando, seguir sonando.
    if (!_engine.isPlaying) {
      await stop();
    }
  }

  @override
  Future<void> stop() async {
    _pausedByTransientFocusLoss = false;
    unawaited(AndroidBackgroundBridge.instance.setPlaybackActive(false));
    await _engine.stop();
    playbackState.add(
      playbackState.value.copyWith(
        playing: false,
        processingState: AudioProcessingState.idle,
      ),
    );
    await super.stop();
  }

  Future<void> dispose() async {
    AndroidBackgroundBridge.instance.onAudioInterruption = null;
    unawaited(AndroidBackgroundBridge.instance.setPlaybackActive(false));
    for (final StreamSubscription<dynamic> sub in _subscriptions) {
      await sub.cancel();
    }
    _subscriptions.clear();
  }
}

/// Inicializa `audio_service` de forma segura en Android/iOS/macOS para controles
/// en pantalla de bloqueo, barra de notificaciones y Bluetooth, manteniendo el
/// servicio en primer plano activo entre cambios de canción con pantalla apagada.
Future<DajovAudioHandler> initDajovAudioHandler(
  DajovMediaEngine engine,
) async {
  final bool supportsNativeService = !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.macOS);

  if (!supportsNativeService) {
    return DajovAudioHandler(engine: engine);
  }

  for (int attempt = 0; attempt < 2; attempt++) {
    try {
      return await AudioService.init<DajovAudioHandler>(
        builder: () => DajovAudioHandler(
          engine: engine,
          isNativeServiceConnected: true,
        ),
        config: const AudioServiceConfig(
          androidNotificationChannelId: 'com.dajov.dajov.channel.playback',
          androidNotificationChannelName: 'Reproductor Dajov',
          androidNotificationChannelDescription:
              'Reproducción en segundo plano y controles en barra de notificaciones',
          androidNotificationIcon: 'drawable/ic_stat_dajov',
          notificationColor: Color(0xFFFF5E00),
          androidNotificationOngoing: false,
          androidStopForegroundOnPause: false,
          androidNotificationClickStartsActivity: true,
          androidResumeOnClick: true,
          artDownscaleWidth: 512,
          artDownscaleHeight: 512,
        ),
      );
    } catch (_) {
      if (attempt == 0) {
        await Future<void>.delayed(const Duration(milliseconds: 350));
      }
    }
  }
  return DajovAudioHandler(engine: engine);
}
