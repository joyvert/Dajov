import 'dart:async';

import 'package:dajov/features/player/data/engine/local_stream_proxy.dart';
import 'package:dajov/features/player/domain/entities/playback_enums.dart';
import 'package:dajov/features/search/domain/entities/search_models.dart';
import 'package:flutter/foundation.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

class DajovMediaEngine {
  DajovMediaEngine()
      : _player = Player(
          configuration: const PlayerConfiguration(
            title: 'Dajov',
            bufferSize: 32 * 1024 * 1024,
          ),
        ) {
    _videoController = VideoController(_player);
  }

  final Player _player;
  late final VideoController _videoController;
  bool _isDisposed = false;
  Future<void> _serialQueue = Future<void>.value();

  VideoController get videoController => _videoController;

  bool get isPlaying => _player.state.playing;
  bool get isBuffering => _player.state.buffering;
  Duration get position => _player.state.position;
  Duration get duration => _player.state.duration;
  Duration get buffered => _player.state.buffer;
  double get normalizedVolume => (_player.state.volume / 100.0).clamp(0.0, 1.0);

  Stream<bool> get playingStream => _player.stream.playing;
  Stream<Duration> get positionStream => _player.stream.position;
  Stream<Duration> get durationStream => _player.stream.duration;
  Stream<Duration> get bufferStream => _player.stream.buffer;
  Stream<bool> get bufferingStream => _player.stream.buffering;
  Stream<bool> get completedStream => _player.stream.completed;
  Stream<String> get errorStream => _player.stream.error;

  Future<void> loadStreams({
    required ResolvedMediaStreams streams,
    required PlaybackMode mode,
    Duration startPosition = Duration.zero,
    bool autoPlay = true,
  }) {
    return _enqueue(() async {
      if (_isDisposed) return;

      final bool useVideo = mode == PlaybackMode.video && streams.hasVideoStream;
      final Map<String, String>? headers =
          streams.httpHeaders.isEmpty ? null : streams.httpHeaders;

      await _applyNativeHttpHeaders(headers);

      // Envolver URLs remotas mediante el micro-proxy HTTP local para que libmpv
      // reciba siempre bloques Range válidos desde 127.0.0.1 sin error 403.
      final String localAudioUrl = await LocalStreamProxy.instance.registerUrl(
        streams.audioUrl,
        headers: streams.httpHeaders,
      );
      final String? localVideoUrl = streams.hasVideoStream
          ? await LocalStreamProxy.instance.registerUrl(
              streams.videoUrl!,
              headers: streams.httpHeaders,
            )
          : null;

      final Media primaryAudioMedia = Media(
        localAudioUrl,
        start: startPosition > Duration.zero ? startPosition : null,
      );

      final Duration? effectiveStart =
          startPosition > Duration.zero ? startPosition : null;

      if (!useVideo) {
        await _setExternalAudioFile(null);
        await _player.open(
          primaryAudioMedia,
          play: autoPlay,
        );
        await _waitForTrackReady(expectVideo: false);
        await _player.setVideoTrack(VideoTrack.no());
        return;
      }

      if (streams.isVideoMuxed) {
        await _setExternalAudioFile(null);
        await _player.open(
          Media(
            localVideoUrl!,
            start: effectiveStart,
          ),
          play: autoPlay,
        );
        await _waitForTrackReady(expectVideo: true);
        await _player.setVideoTrack(VideoTrack.auto());
        await _player.setAudioTrack(AudioTrack.auto());
        return;
      }

      // Flujo separado HD (Video-Only) + Audio HQ:
      // Configurar `audio-files` ANTES de `open()` para que libmpv abra y
      // sincronice ambos demuxers en paralelo sin bloqueo en estado pausado.
      final bool attachedBeforeOpen = await _setExternalAudioFile(localAudioUrl);
      if (attachedBeforeOpen) {
        await _player.open(
          Media(
            localVideoUrl!,
            start: effectiveStart,
          ),
          play: autoPlay,
        );
        await _waitForTrackReady(expectVideo: true);
        await _player.setVideoTrack(VideoTrack.auto());
        await _player.setAudioTrack(AudioTrack.auto());
        return;
      }

      await _player.open(
        Media(
          localVideoUrl!,
          start: effectiveStart,
        ),
        play: false,
      );
      await _waitForTrackReady(expectVideo: true);
      await _player.setVideoTrack(VideoTrack.auto());
      await _player.setAudioTrack(
        AudioTrack.uri(
          localAudioUrl,
          title: 'Dajov HQ Audio',
        ),
      );

      if (startPosition > Duration.zero &&
          (_player.state.position - startPosition).abs() >
              const Duration(seconds: 2)) {
        await _player.seek(startPosition);
      }
      if (autoPlay) {
        await _player.play();
      }
    });
  }

  Future<bool> _setExternalAudioFile(String? audioUrl) async {
    if (kIsWeb || _player.platform is! NativePlayer) return false;
    try {
      final dynamic native = _player.platform;
      await native.setProperty('audio-files', audioUrl ?? '');
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> _applyNativeHttpHeaders(Map<String, String>? headers) async {
    if (kIsWeb || _player.platform is! NativePlayer) return;
    try {
      final dynamic native = _player.platform;
      final String userAgent = headers?['User-Agent'] ??
          headers?['user-agent'] ??
          'com.google.android.youtube/20.10.38 (Linux; U; Android 14) gzip';
      await native.setProperty('user-agent', userAgent);

      final String referer =
          headers?['Referer'] ?? headers?['referer'] ?? '';
      await native.setProperty('referrer', referer);
    } catch (_) {
      // Continuar con httpHeaders por-Media si alguna propiedad no aplica.
    }
  }

  Future<void> _waitForTrackReady({required bool expectVideo}) async {
    if (_isDisposed) return;
    bool hasExpectedTracks(Tracks tracks) {
      return expectVideo ? tracks.video.length > 2 : tracks.audio.length > 2;
    }

    if (hasExpectedTracks(_player.state.tracks)) {
      return;
    }

    final Completer<void> completer = Completer<void>();
    StreamSubscription<Tracks>? tracksSub;
    StreamSubscription<String>? errorSub;

    tracksSub = _player.stream.tracks.listen((Tracks tracks) {
      if (hasExpectedTracks(tracks) && !completer.isCompleted) {
        completer.complete();
      }
    });

    errorSub = _player.stream.error.listen((String err) {
      final String clean = err.trim();
      if (clean.isNotEmpty && !completer.isCompleted) {
        completer.completeError(StateError(clean));
      }
    });

    try {
      await completer.future.timeout(const Duration(seconds: 9));
    } finally {
      await tracksSub.cancel();
      await errorSub.cancel();
    }
  }

  /// Alterna entre Audio HD y Video HD preservando exactamente el mismo instante
  /// y estado de reproducción sin cortes bruscos.
  Future<void> switchModeSeamlessly({
    required ResolvedMediaStreams streams,
    required PlaybackMode targetMode,
    Duration? fallbackPosition,
    bool? fallbackPlaying,
  }) {
    final Duration exactPosition =
        _player.state.position > Duration.zero
            ? _player.state.position
            : (fallbackPosition ?? Duration.zero);
    final bool wasPlaying = fallbackPlaying ?? _player.state.playing;

    return loadStreams(
      streams: streams,
      mode: targetMode,
      startPosition: exactPosition,
      autoPlay: wasPlaying,
    );
  }

  Future<void> play() async {
    if (_isDisposed) return;
    await _player.play();
  }

  Future<void> pause() async {
    if (_isDisposed) return;
    await _player.pause();
  }

  Future<void> seek(Duration position) async {
    if (_isDisposed) return;
    final Duration safe = position.isNegative ? Duration.zero : position;
    await _player.seek(safe);
  }

  Future<void> setVolume(double normalized0to1) async {
    if (_isDisposed) return;
    final double clamped = normalized0to1.clamp(0.0, 1.0);
    await _player.setVolume(clamped * 100.0);
  }

  Future<void> setLoopSingle(bool enabled) async {
    if (_isDisposed) return;
    await _player.setPlaylistMode(
      enabled ? PlaylistMode.single : PlaylistMode.none,
    );
  }

  Future<void> stop() async {
    if (_isDisposed) return;
    await _player.stop();
  }

  Future<void> _enqueue(Future<void> Function() action) {
    final Future<void> next = _serialQueue.then((_) => action());
    _serialQueue = next.catchError((Object _) {});
    return next;
  }

  Future<void> dispose() async {
    if (_isDisposed) return;
    _isDisposed = true;
    await _player.dispose();
    await LocalStreamProxy.instance.dispose();
  }
}
