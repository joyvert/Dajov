import 'package:flutter/foundation.dart';

@immutable
class WebYouTubeSnapshot {
  const WebYouTubeSnapshot({
    this.videoId = '',
    this.state = -1,
    this.positionMs = 0,
    this.durationMs = 0,
    this.errorCode = 0,
  });

  final String videoId;
  /// Códigos estándar de YouTube IFrame API:
  /// -1 = sin iniciar, 0 = terminado, 1 = reproduciendo, 2 = pausado, 3 = cargando, 5 = en cola.
  final int state;
  final int positionMs;
  final int durationMs;
  final int errorCode;

  bool get isPlaying => state == 1;
  bool get isBuffering => state == 3;
  bool get isCompleted => state == 0;
  bool get hasError => errorCode != 0;
}
