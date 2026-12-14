import 'dart:async';

import 'package:dajov/features/player/domain/entities/playback_enums.dart';
import 'package:dajov/features/search/domain/entities/search_models.dart';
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

      final Duration? effectiveStart =
          startPosition > Duration.zero ? startPosition : null;

      if (!useVideo) {
        await _player.open(
          Media(
            streams.audioUrl,
            start: effectiveStart,
            httpHeaders: headers,
          ),
          play: autoPlay,
        );
        await _player.setVideoTrack(VideoTrack.no());
        return;
      }

      if (streams.isVideoMuxed) {
        await _player.open(
          Media(
            streams.videoUrl!,
            start: effectiveStart,
            httpHeaders: headers,
          ),
          play: autoPlay,
        );
        await _player.setVideoTrack(VideoTrack.auto());
        await _player.setAudioTrack(AudioTrack.auto());
        return;
      }

      // Flujo separado 1080p HD (Video-Only) + Audio HQ sincronizados por libmpv.
      await _player.open(
        Media(
          streams.videoUrl!,
          start: effectiveStart,
          httpHeaders: headers,
        ),
        play: false,
      );
      await _player.setVideoTrack(VideoTrack.auto());
      await _player.setAudioTrack(
        AudioTrack.uri(
          streams.audioUrl,
          title: 'Dajov HQ Audio',
        ),
      );

      if (startPosition > Duration.zero) {
        await _player.seek(startPosition);
      }
      if (autoPlay) {
        await _player.play();
      }
    });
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
  }
}
