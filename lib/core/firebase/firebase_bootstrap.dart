import 'package:dajov/firebase_options.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Correo de cuenta principal configurada para el proyecto Dajov.
const String kDajovDefaultAccountEmail = 'joyvertr@gmail.com';

/// Indica si Firebase quedó inicializado y listo para sincronizar en la nube.
/// Se sobreescribe en `main.dart` tras `DajovFirebaseBootstrap.initialize()`.
final Provider<bool> firebaseReadyProvider = Provider<bool>((Ref ref) => false);

abstract final class DajovFirebaseBootstrap {
  static Future<bool> initialize() async {
    if (Firebase.apps.isNotEmpty) {
      return true;
    }

    try {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
      return true;
    } catch (_) {
      return false;
    }
  }
}
