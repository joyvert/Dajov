import 'dart:async';

import 'package:dajov/core/platform/android_background_bridge.dart';
import 'package:dajov/features/player/data/engine/local_stream_proxy.dart';
import 'package:dajov/features/player/domain/entities/dajov_eq_preset.dart';
import 'package:dajov/features/player/domain/entities/playback_enums.dart';
import 'package:dajov/features/search/domain/entities/search_models.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

class DajovMediaEngine with WidgetsBindingObserver {
  DajovMediaEngine()
      : _player = Player(
          configuration: const PlayerConfiguration(
            title: 'Dajov',
            bufferSize: 16 * 1024 * 1024,
          ),
        ) {
    _videoController = VideoController(_player);
    _widthSub = _player.stream.width.listen((int? _) => _emitVideoFrameReady());
    _heightSub =
        _player.stream.height.listen((int? _) => _emitVideoFrameReady());
    if (_isMobileNative) {
      WidgetsBinding.instance.addObserver(this);
    }
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      AndroidBackgroundBridge.instance.nativeAudioLimiterActive
          .addListener(_onNativeLimiterChanged);
    }
    unawaited(_applyInitialAudioTuning());
  }

  double _lastRequestedVolume = 1.0;
  DajovAudioEqConfig _eqConfig = const DajovAudioEqConfig();

  void _onNativeLimiterChanged() {
    if (_isDisposed) return;
    unawaited(setVolume(_lastRequestedVolume));
  }

  Future<void> _setNativePropertySafe(
    dynamic native,
    String name,
    String value,
  ) async {
    try {
      await native.setProperty(name, value);
    } catch (_) {
      // Ignorar si la plataforma no soporta esta propiedad.
    }
  }

  Future<void> _applyInitialAudioTuning() async {
    if (kIsWeb || _player.platform is! NativePlayer) return;
    final dynamic native = _player.platform;
    await _setNativePropertySafe(native, 'volume-max', '125');
    // Salida PCM en punto flotante de 32 bits (IEEE 754) para preservar toda la
    // resolución dinámica sin pérdida por redondeo hacia Bluetooth 48 kHz.
    await _setNativePropertySafe(native, 'audio-format', 'float');
    await _setNativePropertySafe(native, 'audio-channels', 'stereo');
    await _setNativePropertySafe(native, 'audio-normalize-downmix', 'yes');
    await _setNativePropertySafe(native, 'audio-pitch-correction', 'yes');
    // Afinación de red y demuxer para evitar bloqueos de buffering/pantalla negra
    // al reproducir Video 720p + Audio HQ simultáneos en Android:
    // - hr-seek-framedrop=yes: evita que AndroidVideoController.widListener()
    //   congele el reproductor al reenganchar la SurfaceTexture a mitad de canción.
    // - network-timeout=15: tolera picos de latencia en Wi-Fi / 4G sin abortar a los 5 s.
    // - demuxer-readahead-secs=14 & back-bytes=8MB: evita que el video sature el ancho
    //   de banda del audio externo.
    await _setNativePropertySafe(native, 'hr-seek-framedrop', 'yes');
    await _setNativePropertySafe(native, 'network-timeout', '15');
    await _setNativePropertySafe(native, 'demuxer-readahead-secs', '14');
    await _setNativePropertySafe(native, 'demuxer-max-back-bytes', '8388608');
    await _setNativePropertySafe(native, 'cache-pause-wait', '1');
    await _setNativePropertySafe(native, 'vd-lavc-fast', 'yes');
    await _setNativePropertySafe(native, 'af', _eqConfig.toMpvLavfiFilter());
  }

  /// Actualiza en vivo el ecualizador paramétrico de 5 bandas (`ff_af_equalizer`).
  Future<void> setEqualizerConfig(DajovAudioEqConfig config) async {
    _eqConfig = config;
    if (_isDisposed || kIsWeb || _player.platform is! NativePlayer) return;
    await _setNativePropertySafe(
      _player.platform,
      'af',
      config.toMpvLavfiFilter(),
    );
    await setVolume(_lastRequestedVolume);
  }

  /// Limpia cualquier filtro de audio de libmpv en caso de error inesperado.
  Future<void> clearAudioFilters() async {
    if (_isDisposed || kIsWeb || _player.platform is! NativePlayer) return;
    await _setNativePropertySafe(_player.platform, 'af', '');
  }

  final Player _player;
  late final VideoController _videoController;
  final StreamController<bool> _hasVideoFrameController =
      StreamController<bool>.broadcast();
  StreamSubscription<int?>? _widthSub;
  StreamSubscription<int?>? _heightSub;
  bool _lastHasVideoFrame = false;
  bool _isDisposed = false;
  bool _isInBackground = false;
  bool _videoTrackDisabled = false;
  Future<void> _serialQueue = Future<void>.value();
  int _loadEpoch = 0;
  bool _desiredPlaying = false;
  String? _loadedVideoId;
  bool _loadedHasVideo = false;

  void _emitVideoFrameReady() {
    if (_isDisposed || _hasVideoFrameController.isClosed) return;
    final bool ready = hasRenderedVideoFrame;
    if (ready != _lastHasVideoFrame) {
      _lastHasVideoFrame = ready;
      _hasVideoFrameController.add(ready);
    }
  }

  static bool get _isMobileNative =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  VideoController get videoController => _videoController;

  bool hasLoadedVideoFor(String? videoId) =>
      videoId != null &&
      videoId.isNotEmpty &&
      _loadedVideoId == videoId &&
      _loadedHasVideo;

  /// Verdadero cuando el decodificador de video ya emitió dimensiones reales
  /// (>1 px) y la textura nativa tiene fotogramas válidos listos para mostrar.
  bool get hasRenderedVideoFrame =>
      _loadedHasVideo &&
      !_videoTrackDisabled &&
      (_player.state.width ?? 0) > 1 &&
      (_player.state.height ?? 0) > 1;

  bool get isPlaying => _player.state.playing;
  bool get isBuffering => _player.state.buffering;
  Duration get position => _player.state.position;
  Duration get duration => _player.state.duration;
  Duration get buffered => _player.state.buffer;
  double get normalizedVolume => (_player.state.volume / 100.0).clamp(0.0, 1.25);

  Stream<bool> get playingStream => _player.stream.playing;
  Stream<Duration> get positionStream => _player.stream.position;
  Stream<Duration> get durationStream => _player.stream.duration;
  Stream<Duration> get bufferStream => _player.stream.buffer;
  Stream<bool> get bufferingStream => _player.stream.buffering;
  Stream<bool> get completedStream => _player.stream.completed;
  Stream<String> get errorStream => _player.stream.error;
  Stream<bool> get hasVideoFrameStream => _hasVideoFrameController.stream;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_isDisposed || !_isMobileNative) return;

    final bool enteringBackground = state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden;
    if (enteringBackground && !_isInBackground) {
      _isInBackground = true;
      // Desactiva únicamente el decodificador de video mientras la pantalla está
      // apagada o Dajov está en segundo plano para evitar bloqueos de SurfaceTexture
      // y ahorrar batería, manteniendo el Audio HQ reproduciéndose sin corte (0 ms).
      if (_loadedHasVideo) {
        _videoTrackDisabled = true;
        _emitVideoFrameReady();
        unawaited(_player.setVideoTrack(VideoTrack.no()));
      }
      return;
    }

    if (state == AppLifecycleState.resumed && _isInBackground) {
      _isInBackground = false;
      if (_loadedHasVideo) {
        unawaited(ensureVideoTrackActive());
      }
    }
  }

  Future<void> ensureVideoTrackActive() async {
    if (_isDisposed || _isInBackground || !_loadedHasVideo) return;
    final bool needsResync = _videoTrackDisabled || !hasRenderedVideoFrame;
    _videoTrackDisabled = false;
    await _player.setVideoTrack(VideoTrack.auto());
    if (_isDisposed) return;
    // Si el decodificador de video estuvo desactivado (p. ej. tras estar en segundo
    // plano) o todavía no emitió un fotograma, resincronizar en el segundo exacto
    // para forzar al demuxer de video a saltar al keyframe actual y pintar la textura.
    if (needsResync) {
      final Duration currentPos = _player.state.position;
      if (currentPos > const Duration(milliseconds: 250)) {
        await _player.seek(currentPos);
      }
    }
    _emitVideoFrameReady();
  }

  Future<void> disableVideoTrack() async {
    if (_isDisposed || !_loadedHasVideo) return;
    _videoTrackDisabled = true;
    _emitVideoFrameReady();
    await _player.setVideoTrack(VideoTrack.no());
  }

  Future<void> loadStreams({
    required ResolvedMediaStreams streams,
    required PlaybackMode mode,
    Duration startPosition = Duration.zero,
    bool autoPlay = true,
  }) {
    final int epoch = ++_loadEpoch;
    _desiredPlaying = autoPlay;

    return _enqueue(() async {
      if (_isDisposed || epoch != _loadEpoch) return;

      final Map<String, String>? headers =
          streams.httpHeaders.isEmpty ? null : streams.httpHeaders;

      await _applyNativeHttpHeaders(headers);
      if (_isDisposed || epoch != _loadEpoch) return;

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

      if (_isDisposed || epoch != _loadEpoch) return;

      final Duration? effectiveStart =
          startPosition > Duration.zero ? startPosition : null;
      final bool startVideoDisabled = _isInBackground;
      final VideoTrack initialVideoTrack =
          startVideoDisabled ? VideoTrack.no() : VideoTrack.auto();

      _loadedHasVideo = false;
      _videoTrackDisabled = startVideoDisabled;
      _emitVideoFrameReady();

      // Precargar Video HD + Audio HQ juntos desde el inicio para que el cambio
      // Audio <-> Video sea instantáneo (0 ms), manteniendo la imagen sincronizada
      // con la música. Si el flujo de video fallara, cae limpio a Audio HQ.
      if (localVideoUrl != null && localVideoUrl.isNotEmpty) {
        try {
          if (streams.isVideoMuxed) {
            await _player.open(
              Media(
                localVideoUrl,
                start: effectiveStart,
              ),
              play: false,
            );
            await _waitForTrackReady(expectVideo: true, epoch: epoch);
            if (_isDisposed || epoch != _loadEpoch) return;
            await _player.setVideoTrack(initialVideoTrack);
            await _player.setAudioTrack(AudioTrack.auto());
          } else {
            await _player.open(
              Media(
                localVideoUrl,
                start: effectiveStart,
              ),
              play: false,
            );
            await _waitForTrackReady(expectVideo: true, epoch: epoch);
            if (_isDisposed || epoch != _loadEpoch) return;
            await _player.setVideoTrack(initialVideoTrack);
            await _player.setAudioTrack(
              AudioTrack.uri(
                localAudioUrl,
                title: 'Dajov HQ Audio',
              ),
            );
            await _waitForTrackReady(expectVideo: false, epoch: epoch);
            if (_isDisposed || epoch != _loadEpoch) return;
            if (startPosition > Duration.zero) {
              await _player.seek(startPosition);
            }
          }

          if (_isDisposed || epoch != _loadEpoch) return;
          _loadedVideoId = streams.videoId;
          _loadedHasVideo = true;
          _videoTrackDisabled = startVideoDisabled;
          _emitVideoFrameReady();
          if (_desiredPlaying) {
            await _player.play();
          }
          return;
        } catch (_) {
          if (_isDisposed || epoch != _loadEpoch) return;
          // Si el flujo de video fallara o expirara, caer limpiamente a Audio HQ
          // para que la reproducción nunca se quede colgada cargando.
        }
      }

      if (_isDisposed || epoch != _loadEpoch) return;
      await _player.open(
        Media(
          localAudioUrl,
          start: effectiveStart,
        ),
        play: false,
      );
      await _waitForTrackReady(expectVideo: false, epoch: epoch);
      if (_isDisposed || epoch != _loadEpoch) return;
      await _player.setVideoTrack(VideoTrack.no());
      _loadedVideoId = streams.videoId;
      _loadedHasVideo = false;
      _videoTrackDisabled = true;
      _emitVideoFrameReady();
      if (_desiredPlaying) {
        await _player.play();
      }
    });
  }

  /// Reproduce un archivo de audio descargado localmente sin usar internet.
  Future<void> loadLocalAudioFile({
    required String filePath,
    required String mediaId,
    Duration startPosition = Duration.zero,
    bool autoPlay = true,
  }) {
    final int epoch = ++_loadEpoch;
    _desiredPlaying = autoPlay;

    return _enqueue(() async {
      if (_isDisposed || epoch != _loadEpoch) return;

      final Duration? effectiveStart =
          startPosition > Duration.zero ? startPosition : null;

      await _player.open(
        Media(
          filePath,
          start: effectiveStart,
        ),
        play: false,
      );
      await _waitForTrackReady(expectVideo: false, epoch: epoch);
      if (_isDisposed || epoch != _loadEpoch) return;
      await _player.setVideoTrack(VideoTrack.no());
      _loadedVideoId = mediaId;
      _loadedHasVideo = false;
      _videoTrackDisabled = true;
      _emitVideoFrameReady();
      if (_desiredPlaying) {
        await _player.play();
      }
    });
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

  Future<void> _waitForTrackReady({
    required bool expectVideo,
    required int epoch,
  }) async {
    if (_isDisposed || epoch != _loadEpoch) return;

    bool hasExpectedTracks(Tracks tracks) {
      return expectVideo ? tracks.video.length > 2 : tracks.audio.length > 2;
    }

    if (hasExpectedTracks(_player.state.tracks)) {
      return;
    }

    final Completer<void> completer = Completer<void>();
    StreamSubscription<Tracks>? tracksSub;
    StreamSubscription<String>? errorSub;
    Timer? cancelPoller;

    void cancelIfSuperseded() {
      if ((_isDisposed || epoch != _loadEpoch) && !completer.isCompleted) {
        completer.complete();
      }
    }

    tracksSub = _player.stream.tracks.listen((Tracks tracks) {
      cancelIfSuperseded();
      if (hasExpectedTracks(tracks) && !completer.isCompleted) {
        completer.complete();
      }
    });

    errorSub = _player.stream.error.listen((String err) {
      cancelIfSuperseded();
      final String clean = err.trim();
      if (clean.isEmpty) return;
      if (clean.toLowerCase().contains('audio filter')) {
        unawaited(clearAudioFilters());
        return;
      }
      if (!completer.isCompleted) {
        completer.completeError(StateError(clean));
      }
    });

    cancelPoller = Timer.periodic(
      const Duration(milliseconds: 120),
      (_) => cancelIfSuperseded(),
    );

    try {
      await completer.future.timeout(const Duration(seconds: 7));
    } finally {
      cancelPoller.cancel();
      await tracksSub.cancel();
      await errorSub.cancel();
    }
  }

  /// Alterna entre Audio HD y Video HD en 0 ms si el video ya está precargado
  /// en segundo plano, o recarga sin perder el segundo exacto si es necesario.
  Future<void> switchModeSeamlessly({
    required ResolvedMediaStreams streams,
    required PlaybackMode targetMode,
    Duration? fallbackPosition,
    bool? fallbackPlaying,
    bool forceReload = false,
  }) async {
    if (!forceReload && hasLoadedVideoFor(streams.videoId)) {
      if (targetMode == PlaybackMode.video) {
        await ensureVideoTrackActive();
      }
      // En Audio mantenemos el decodificador de video activo en segundo plano
      // (oculto tras la portada) para que volver a Video sea 0 ms sin pantalla negra.
      return;
    }

    final Duration exactPosition =
        _player.state.position > Duration.zero
            ? _player.state.position
            : (fallbackPosition ?? Duration.zero);
    final bool wasPlaying = fallbackPlaying ?? _desiredPlaying;

    return loadStreams(
      streams: streams,
      mode: targetMode,
      startPosition: exactPosition,
      autoPlay: wasPlaying,
    );
  }

  Future<void> play() async {
    if (_isDisposed) return;
    _desiredPlaying = true;
    await _player.play();
  }

  Future<void> pause() async {
    if (_isDisposed) return;
    _desiredPlaying = false;
    await _player.pause();
  }

  Future<void> seek(Duration position) async {
    if (_isDisposed) return;
    final Duration safe = position.isNegative ? Duration.zero : position;
    await _player.seek(safe);
  }

  Future<void> setVolume(double normalized0to1) async {
    final double clamped = normalized0to1.clamp(0.0, 1.0);
    _lastRequestedVolume = clamped;
    if (_isDisposed) return;
    final bool hasNativeLimiter = !kIsWeb &&
        defaultTargetPlatform == TargetPlatform.android &&
        AndroidBackgroundBridge.instance.nativeAudioLimiterActive.value;
    // Con DynamicsProcessing (MBC 3 bandas + Limitador) activo en Android,
    // mpv entrega 100 % float32 limpio sin recorte. Sin limitador nativo
    // (Windows/otros), aplica compensación automática de headroom del EQ.
    final double headroom =
        hasNativeLimiter ? 1.0 : _eqConfig.softwareHeadroomMultiplier;
    final double effectivePercent = kIsWeb
        ? clamped * 100.0
        : (hasNativeLimiter
            ? clamped * 100.0
            : (clamped * 118.0 * headroom).clamp(0.0, 125.0));
    await _player.setVolume(effectivePercent);
  }

  Future<void> setLoopSingle(bool enabled) async {
    if (_isDisposed) return;
    await _player.setPlaylistMode(
      enabled ? PlaylistMode.single : PlaylistMode.none,
    );
  }

  Future<void> stop() async {
    if (_isDisposed) return;
    _loadEpoch++;
    _desiredPlaying = false;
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
    _loadEpoch++;
    await _widthSub?.cancel();
    await _heightSub?.cancel();
    await _hasVideoFrameController.close();
    if (_isMobileNative) {
      WidgetsBinding.instance.removeObserver(this);
    }
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      AndroidBackgroundBridge.instance.nativeAudioLimiterActive
          .removeListener(_onNativeLimiterChanged);
    }
    await _player.dispose();
    await LocalStreamProxy.instance.dispose();
  }
}
