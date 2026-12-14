import 'dart:async';
import 'dart:io' show Platform;

import 'package:audio_service/audio_service.dart';
import 'package:dajov/features/player/data/engine/dajov_media_engine.dart';
import 'package:dajov/features/player/domain/entities/dajov_track.dart';
import 'package:flutter/foundation.dart';

class DajovAudioHandler extends BaseAudioHandler with SeekHandler {
  DajovAudioHandler({required DajovMediaEngine engine}) : _engine = engine {
    _bindEngineStreams();
  }

  final DajovMediaEngine _engine;
  final List<StreamSubscription<dynamic>> _subscriptions =
      <StreamSubscription<dynamic>>[];

  Future<void> Function()? onSkipToNext;
  Future<void> Function()? onSkipToPrevious;

  void _bindEngineStreams() {
    _subscriptions.add(
      _engine.playingStream.listen((_) => _broadcastState()),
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
        if (current != null && duration > Duration.zero) {
          mediaItem.add(current.copyWith(duration: duration));
        }
      }),
    );
  }

  void updateNowPlaying(DajovTrack track) {
    final Uri? artUri =
        track.artworkUrl != null && track.artworkUrl!.isNotEmpty
            ? Uri.tryParse(track.artworkUrl!)
            : null;

    mediaItem.add(
      MediaItem(
        id: track.id,
        title: track.title,
        artist: track.artist,
        album: track.album,
        duration: track.duration > Duration.zero ? track.duration : null,
        artUri: artUri,
      ),
    );
    _broadcastState();
  }

  void _broadcastState({bool completed = false}) {
    final bool playing = _engine.isPlaying;
    final bool buffering = _engine.isBuffering;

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
        updatePosition: _engine.position,
        bufferedPosition: _engine.buffered,
        speed: playing ? 1.0 : 0.0,
      ),
    );
  }

  @override
  Future<void> play() async {
    await _engine.play();
    _broadcastState();
  }

  @override
  Future<void> pause() async {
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
  Future<void> stop() async {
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
    for (final StreamSubscription<dynamic> sub in _subscriptions) {
      await sub.cancel();
    }
    _subscriptions.clear();
  }
}

/// Inicializa `audio_service` de forma segura en Android/iOS/macOS para controles
/// en pantalla de bloqueo, notificaciones y Bluetooth, usando el handler directo
/// en plataformas de escritorio sin implementación nativa registrada.
Future<DajovAudioHandler> initDajovAudioHandler(
  DajovMediaEngine engine,
) async {
  final bool supportsNativeService =
      !kIsWeb && (Platform.isAndroid || Platform.isIOS || Platform.isMacOS);

  if (!supportsNativeService) {
    return DajovAudioHandler(engine: engine);
  }

  try {
    return await AudioService.init<DajovAudioHandler>(
      builder: () => DajovAudioHandler(engine: engine),
      config: const AudioServiceConfig(
        androidNotificationChannelId: 'com.dajov.dajov.channel.audio',
        androidNotificationChannelName: 'Reproducción Dajov',
        androidNotificationChannelDescription:
            'Controles de reproducción de audio y video HD de Dajov',
        androidNotificationOngoing: true,
        androidStopForegroundOnPause: true,
      ),
    );
  } catch (_) {
    return DajovAudioHandler(engine: engine);
  }
}
