import 'dart:convert';
import 'dart:js_interop';

import 'package:dajov/features/player/data/engine/web_youtube_snapshot.dart';
import 'package:material_ui/material_ui.dart';

@JS('dajovYT')
external _DajovYtJs? get _dajovYT;

extension type _DajovYtJs(JSObject _) implements JSObject {
  external void loadVideo(String videoId, double startSeconds, bool autoPlay);
  external void play();
  external void pause();
  external void seekTo(double seconds);
  external void setVolume(double volume0to100);
  external void attachWebAudioStream(String audioUrl, String videoId);
  external void setHighVolumeMode(bool enabled);
  external void setEqBands(
    bool enabled,
    double b0,
    double b1,
    double b2,
    double b3,
    double b4,
  );
  external void setStageRect(
    double left,
    double top,
    double width,
    double height,
    bool visible,
  );
  external void setBackdropVisible(bool visible);
  external void stop();
  external void nudgePlayback();
  external String getSnapshot();
}

class WebYouTubeBridge {
  WebYouTubeBridge._();

  static final WebYouTubeBridge instance = WebYouTubeBridge._();

  bool get isAvailable => _dajovYT != null;

  void loadVideo({
    required String videoId,
    double startSeconds = 0,
    bool autoPlay = true,
  }) {
    _dajovYT?.loadVideo(videoId, startSeconds, autoPlay);
  }

  void play() {
    _dajovYT?.play();
  }

  void pause() {
    _dajovYT?.pause();
  }

  void seekTo(double seconds) {
    _dajovYT?.seekTo(seconds);
  }

  void setVolume(double normalized0to1) {
    _dajovYT?.setVolume((normalized0to1.clamp(0.0, 1.0)) * 100.0);
  }

  void attachWebAudioStream({
    required String audioUrl,
    required String videoId,
  }) {
    _dajovYT?.attachWebAudioStream(audioUrl, videoId);
  }

  void setHighVolumeMode(bool enabled) {
    _dajovYT?.setHighVolumeMode(enabled);
  }

  void setEqBands({
    required bool enabled,
    required List<double> bandsDb,
  }) {
    if (bandsDb.length < 5) return;
    _dajovYT?.setEqBands(
      enabled,
      bandsDb[0],
      bandsDb[1],
      bandsDb[2],
      bandsDb[3],
      bandsDb[4],
    );
  }

  void setStageRect(Rect? rect, {required bool visible}) {
    if (!visible || rect == null) {
      _dajovYT?.setStageRect(0, 0, 0, 0, false);
      return;
    }
    _dajovYT?.setStageRect(
      rect.left,
      rect.top,
      rect.width,
      rect.height,
      true,
    );
  }

  /// Muestra u oculta el fondo dinámico (video silenciado, desenfocado y
  /// fusionado) detrás de los controles del reproductor expandido.
  void setBackdropVisible(bool visible) {
    _dajovYT?.setBackdropVisible(visible);
  }

  void stop() {
    _dajovYT?.stop();
  }

  void nudgePlayback() {
    _dajovYT?.nudgePlayback();
  }

  WebYouTubeSnapshot getSnapshot() {
    final _DajovYtJs? js = _dajovYT;
    if (js == null) return const WebYouTubeSnapshot();
    try {
      final dynamic decoded = jsonDecode(js.getSnapshot());
      if (decoded is! Map<String, dynamic>) {
        return const WebYouTubeSnapshot();
      }
      return WebYouTubeSnapshot(
        videoId: (decoded['videoId'] as String?) ?? '',
        state: (decoded['state'] as num?)?.toInt() ?? -1,
        positionMs: (decoded['positionMs'] as num?)?.toInt() ?? 0,
        durationMs: (decoded['durationMs'] as num?)?.toInt() ?? 0,
        errorCode: (decoded['errorCode'] as num?)?.toInt() ?? 0,
      );
    } catch (_) {
      return const WebYouTubeSnapshot();
    }
  }
}
