import 'package:dajov/app/dajov_app.dart';
import 'package:dajov/core/firebase/firebase_bootstrap.dart';
import 'package:dajov/features/player/data/engine/dajov_audio_handler.dart';
import 'package:dajov/features/player/data/engine/dajov_media_engine.dart';
import 'package:dajov/features/player/presentation/providers/player_engine_providers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:media_kit/media_kit.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (!kIsWeb) {
    MediaKit.ensureInitialized();
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarIconBrightness: Brightness.light,
      ),
    );
  }

  final bool firebaseReady = await DajovFirebaseBootstrap.initialize();
  final DajovMediaEngine? mediaEngine = kIsWeb ? null : DajovMediaEngine();
  final DajovAudioHandler? audioHandler =
      mediaEngine != null ? await initDajovAudioHandler(mediaEngine) : null;

  runApp(
    ProviderScope(
      overrides: [
        firebaseReadyProvider.overrideWithValue(firebaseReady),
        mediaEngineProvider.overrideWithValue(mediaEngine),
        audioHandlerProvider.overrideWithValue(audioHandler),
      ],
      child: const DajovApp(),
    ),
  );
}
