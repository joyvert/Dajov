import 'package:dajov/features/player/data/engine/web_youtube_snapshot.dart';
import 'package:material_ui/material_ui.dart';

class WebYouTubeBridge {
  const WebYouTubeBridge._();

  static const WebYouTubeBridge instance = WebYouTubeBridge._();

  bool get isAvailable => false;

  void loadVideo({
    required String videoId,
    double startSeconds = 0,
    bool autoPlay = true,
  }) {}

  void play() {}

  void pause() {}

  void seekTo(double seconds) {}

  void setVolume(double normalized0to1) {}

  void attachWebAudioStream({
    required String audioUrl,
    required String videoId,
  }) {}

  void setHighVolumeMode(bool enabled) {}

  void setEqBands({
    required bool enabled,
    required List<double> bandsDb,
  }) {}

  void setStageRect(Rect? rect, {required bool visible}) {}

  void setBackdropVisible(bool visible) {}

  void stop() {}

  void nudgePlayback() {}

  WebYouTubeSnapshot getSnapshot() => const WebYouTubeSnapshot();
}
