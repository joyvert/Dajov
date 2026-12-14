import 'package:dajov/features/player/data/engine/dajov_audio_handler.dart';
import 'package:dajov/features/player/data/engine/dajov_media_engine.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:media_kit_video/media_kit_video.dart';

/// Inyectado en `main.dart` tras `MediaKit.ensureInitialized()`.
/// Puede ser `null` en entornos de pruebas de widgets sin binarios nativos.
final Provider<DajovMediaEngine?> mediaEngineProvider =
    Provider<DajovMediaEngine?>((Ref ref) => null);

final Provider<DajovAudioHandler?> audioHandlerProvider =
    Provider<DajovAudioHandler?>((Ref ref) => null);

final Provider<VideoController?> videoControllerProvider =
    Provider<VideoController?>((Ref ref) {
  final DajovMediaEngine? engine = ref.watch(mediaEngineProvider);
  return engine?.videoController;
});
