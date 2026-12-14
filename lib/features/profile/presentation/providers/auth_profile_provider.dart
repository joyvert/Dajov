import 'dart:async';

import 'package:dajov/core/firebase/firebase_bootstrap.dart';
import 'package:dajov/features/library/domain/entities/dajov_album.dart';
import 'package:dajov/features/library/presentation/providers/albums_provider.dart';
import 'package:dajov/features/player/presentation/providers/player_ui_provider.dart';
import 'package:dajov/features/profile/data/datasources/firestore_library_sync_service.dart';
import 'package:dajov/features/profile/domain/entities/dajov_user_profile.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final Provider<FirestoreLibrarySyncService> firestoreLibrarySyncProvider =
    Provider<FirestoreLibrarySyncService>(
  (Ref ref) => FirestoreLibrarySyncService(),
);

@immutable
class AuthProfileState {
  const AuthProfileState({
    required this.profile,
    required this.isFirebaseConfigured,
    this.hasResolvedInitialAuth = true,
    this.isAuthenticating = false,
    this.isSyncingCloud = false,
    this.lastSyncedAt,
    this.statusMessage,
    this.errorMessage,
  });

  final DajovUserProfile profile;
  final bool isFirebaseConfigured;
  final bool hasResolvedInitialAuth;
  final bool isAuthenticating;
  final bool isSyncingCloud;
  final DateTime? lastSyncedAt;
  final String? statusMessage;
  final String? errorMessage;

  bool get isSignedInToCloud =>
      isFirebaseConfigured && profile.isCloudConnected;

  AuthProfileState copyWith({
    DajovUserProfile? profile,
    bool? isFirebaseConfigured,
    bool? hasResolvedInitialAuth,
    bool? isAuthenticating,
    bool? isSyncingCloud,
    DateTime? lastSyncedAt,
    String? statusMessage,
    String? errorMessage,
    bool clearMessages = false,
  }) {
    return AuthProfileState(
      profile: profile ?? this.profile,
      isFirebaseConfigured: isFirebaseConfigured ?? this.isFirebaseConfigured,
      hasResolvedInitialAuth:
          hasResolvedInitialAuth ?? this.hasResolvedInitialAuth,
      isAuthenticating: isAuthenticating ?? this.isAuthenticating,
      isSyncingCloud: isSyncingCloud ?? this.isSyncingCloud,
      lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
      statusMessage:
          clearMessages ? null : (statusMessage ?? this.statusMessage),
      errorMessage: clearMessages ? null : (errorMessage ?? this.errorMessage),
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AuthProfileState &&
        other.profile == profile &&
        other.isFirebaseConfigured == isFirebaseConfigured &&
        other.hasResolvedInitialAuth == hasResolvedInitialAuth &&
        other.isAuthenticating == isAuthenticating &&
        other.isSyncingCloud == isSyncingCloud &&
        other.lastSyncedAt == lastSyncedAt &&
        other.statusMessage == statusMessage &&
        other.errorMessage == errorMessage;
  }

  @override
  int get hashCode => Object.hash(
        profile,
        isFirebaseConfigured,
        hasResolvedInitialAuth,
        isAuthenticating,
        isSyncingCloud,
        lastSyncedAt,
        statusMessage,
        errorMessage,
      );
}

class AuthProfileNotifier extends Notifier<AuthProfileState> {
  StreamSubscription<User?>? _authSubscription;

  @override
  AuthProfileState build() {
    final bool isReady = ref.watch(firebaseReadyProvider);

    ref.onDispose(() {
      unawaited(_authSubscription?.cancel());
    });

    if (isReady) {
      _bindFirebaseAuth();
      final User? currentUser = FirebaseAuth.instance.currentUser;
      if (currentUser != null) {
        return AuthProfileState(
          profile: _mapFirebaseUser(currentUser),
          isFirebaseConfigured: true,
          hasResolvedInitialAuth: true,
        );
      }
      Future<void>.delayed(const Duration(milliseconds: 2200), () {
        if (ref.mounted && !state.hasResolvedInitialAuth) {
          state = state.copyWith(hasResolvedInitialAuth: true);
        }
      });
      return const AuthProfileState(
        profile: DajovUserProfile.localDefault,
        isFirebaseConfigured: true,
        hasResolvedInitialAuth: false,
      );
    }

    return const AuthProfileState(
      profile: DajovUserProfile.localDefault,
      isFirebaseConfigured: false,
      hasResolvedInitialAuth: true,
    );
  }

  void _bindFirebaseAuth() {
    unawaited(_authSubscription?.cancel());
    _authSubscription = FirebaseAuth.instance.authStateChanges().listen(
      (User? user) {
        if (!ref.mounted) return;
        if (user == null) {
          state = state.copyWith(
            profile: DajovUserProfile.localDefault,
            hasResolvedInitialAuth: true,
            isAuthenticating: false,
          );
          return;
        }
        final DajovUserProfile mapped = _mapFirebaseUser(user);
        state = state.copyWith(
          profile: mapped,
          hasResolvedInitialAuth: true,
          isAuthenticating: false,
          clearMessages: true,
        );
        unawaited(syncLibraryNow());
      },
    );
  }

  Future<void> signInWithGoogle() async {
    if (!state.isFirebaseConfigured) {
      state = state.copyWith(
        statusMessage:
            'Firebase no está activo en este entorno; usando perfil local.',
        errorMessage: null,
      );
      return;
    }

    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.windows) {
      state = state.copyWith(
        errorMessage:
            'En Windows de escritorio inicia sesión con tu correo y contraseña o como invitado.',
      );
      return;
    }

    state = state.copyWith(isAuthenticating: true, clearMessages: true);
    try {
      final GoogleAuthProvider provider = GoogleAuthProvider()
        ..setCustomParameters(
          const <String, String>{'prompt': 'select_account'},
        );

      final UserCredential credential;
      if (kIsWeb) {
        try {
          credential = await FirebaseAuth.instance.signInWithPopup(provider);
        } on FirebaseAuthException catch (e) {
          if (e.code == 'popup-blocked') {
            await FirebaseAuth.instance.signInWithRedirect(provider);
            return;
          }
          rethrow;
        }
      } else {
        credential = await FirebaseAuth.instance.signInWithProvider(provider);
      }

      final User? user = credential.user;
      if (!ref.mounted) return;
      if (user != null) {
        final DajovUserProfile mapped = _mapFirebaseUser(user);
        try {
          await ref.read(firestoreLibrarySyncProvider).upsertProfile(mapped);
        } catch (_) {
          // Continuar aunque Firestore falle temporalmente.
        }
        if (!ref.mounted) return;
        state = state.copyWith(
          profile: mapped,
          hasResolvedInitialAuth: true,
          isAuthenticating: false,
          statusMessage: 'Conectado con Google.',
        );
        await syncLibraryNow();
      } else {
        state = state.copyWith(isAuthenticating: false);
      }
    } on FirebaseAuthException catch (e) {
      if (!ref.mounted) return;
      state = state.copyWith(
        isAuthenticating: false,
        errorMessage: _friendlyAuthError(e),
      );
    } catch (_) {
      if (!ref.mounted) return;
      state = state.copyWith(
        isAuthenticating: false,
        errorMessage: 'No se pudo completar el inicio de sesión con Google.',
      );
    }
  }

  Future<void> signInWithEmail({
    required String email,
    required String password,
  }) async {
    final String cleanEmail = email.trim();
    if (cleanEmail.isEmpty || password.isEmpty) {
      state = state.copyWith(
        errorMessage: 'Ingresa correo y contraseña válidos.',
      );
      return;
    }

    if (!state.isFirebaseConfigured) {
      state = state.copyWith(
        profile: state.profile.copyWith(
          email: cleanEmail,
          displayName: _nameFromEmail(cleanEmail),
        ),
        statusMessage:
            'Perfil local actualizado ($cleanEmail). Enlaza Firebase para sincronizar en la nube.',
        errorMessage: null,
      );
      return;
    }

    state = state.copyWith(isAuthenticating: true, clearMessages: true);
    try {
      final UserCredential credential =
          await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: cleanEmail,
        password: password,
      );
      final User? user = credential.user;
      if (!ref.mounted) return;
      if (user != null) {
        final DajovUserProfile mapped = _mapFirebaseUser(user);
        await ref.read(firestoreLibrarySyncProvider).upsertProfile(mapped);
        if (!ref.mounted) return;
        state = state.copyWith(
          profile: mapped,
          isAuthenticating: false,
          statusMessage: 'Sesión iniciada en Firebase Cloud.',
        );
        await syncLibraryNow();
      }
    } on FirebaseAuthException catch (e) {
      if (!ref.mounted) return;
      state = state.copyWith(
        isAuthenticating: false,
        errorMessage: _friendlyAuthError(e),
      );
    } catch (_) {
      if (!ref.mounted) return;
      state = state.copyWith(
        isAuthenticating: false,
        errorMessage: 'No se pudo iniciar sesión en Firebase.',
      );
    }
  }

  Future<void> registerWithEmail({
    required String email,
    required String password,
    required String displayName,
  }) async {
    final String cleanEmail = email.trim();
    final String cleanName =
        displayName.trim().isEmpty ? _nameFromEmail(cleanEmail) : displayName.trim();

    if (cleanEmail.isEmpty || password.length < 6) {
      state = state.copyWith(
        errorMessage: 'Usa un correo válido y una contraseña de 6+ caracteres.',
      );
      return;
    }

    if (!state.isFirebaseConfigured) {
      state = state.copyWith(
        profile: state.profile.copyWith(
          email: cleanEmail,
          displayName: cleanName,
        ),
        statusMessage: 'Perfil local guardado para $cleanName ($cleanEmail).',
        errorMessage: null,
      );
      return;
    }

    state = state.copyWith(isAuthenticating: true, clearMessages: true);
    try {
      final UserCredential credential =
          await FirebaseAuth.instance.createUserWithEmailAndPassword(
        email: cleanEmail,
        password: password,
      );
      final User? user = credential.user;
      if (user != null) {
        await user.updateDisplayName(cleanName);
        final DajovUserProfile profile = DajovUserProfile(
          uid: user.uid,
          email: cleanEmail,
          displayName: cleanName,
          isAnonymous: false,
          isCloudConnected: true,
        );
        await ref.read(firestoreLibrarySyncProvider).upsertProfile(profile);
        if (!ref.mounted) return;
        state = state.copyWith(
          profile: profile,
          isAuthenticating: false,
          statusMessage: 'Cuenta creada y sincronizada en Firestore.',
        );
        await syncLibraryNow();
      }
    } on FirebaseAuthException catch (e) {
      if (!ref.mounted) return;
      state = state.copyWith(
        isAuthenticating: false,
        errorMessage: _friendlyAuthError(e),
      );
    } catch (_) {
      if (!ref.mounted) return;
      state = state.copyWith(
        isAuthenticating: false,
        errorMessage: 'No se pudo registrar la cuenta.',
      );
    }
  }

  Future<void> signInAsGuest() async {
    if (!state.isFirebaseConfigured) {
      state = state.copyWith(
        profile: DajovUserProfile.localDefault,
        statusMessage: 'Usando sesión local de Dajov ($kDajovDefaultAccountEmail).',
        errorMessage: null,
      );
      return;
    }

    state = state.copyWith(isAuthenticating: true, clearMessages: true);
    try {
      final UserCredential credential =
          await FirebaseAuth.instance.signInAnonymously();
      final User? user = credential.user;
      if (!ref.mounted || user == null) return;
      state = state.copyWith(
        profile: _mapFirebaseUser(user),
        isAuthenticating: false,
        statusMessage: 'Conectado como invitado en Firebase.',
      );
    } catch (_) {
      if (!ref.mounted) return;
      state = state.copyWith(
        isAuthenticating: false,
        errorMessage: 'No se pudo conectar la sesión anónima.',
      );
    }
  }

  Future<void> signOut() async {
    if (state.isFirebaseConfigured) {
      await FirebaseAuth.instance.signOut();
    }
    if (!ref.mounted) return;
    state = state.copyWith(
      profile: DajovUserProfile.localDefault,
      statusMessage: 'Sesión cerrada.',
      errorMessage: null,
    );
  }

  Future<void> updateDisplayName(String displayName) async {
    final String clean = displayName.trim();
    if (clean.length < 2) {
      state = state.copyWith(
        errorMessage: 'El nombre de usuario debe tener al menos 2 caracteres.',
      );
      return;
    }

    final DajovUserProfile updated = state.profile.copyWith(displayName: clean);
    if (state.isSignedInToCloud) {
      try {
        await FirebaseAuth.instance.currentUser?.updateDisplayName(clean);
        await ref.read(firestoreLibrarySyncProvider).upsertProfile(updated);
      } catch (_) {
        // Conservar actualización en memoria si la red está offline.
      }
    }

    if (!ref.mounted) return;
    state = state.copyWith(
      profile: updated,
      statusMessage: 'Nombre actualizado a $clean.',
      errorMessage: null,
    );
  }

  void updateLocalDisplayName(String displayName) {
    unawaited(updateDisplayName(displayName));
  }

  Future<void> syncLibraryNow() async {
    if (!state.isSignedInToCloud || state.isSyncingCloud) return;

    state = state.copyWith(isSyncingCloud: true, clearMessages: true);
    try {
      final FirestoreLibrarySyncService syncService =
          ref.read(firestoreLibrarySyncProvider);
      final String uid = state.profile.uid;

      // 1. Sincronizar favoritos (fusión local + nube)
      final Set<String> localFavorites = ref.read(playerUiProvider).favoriteIds;
      final Set<String> remoteFavorites =
          await syncService.fetchFavorites(uid);
      final Set<String> mergedFavorites = <String>{
        ...localFavorites,
        ...remoteFavorites,
      };
      await syncService.saveFavorites(uid: uid, favoriteIds: mergedFavorites);

      // 2. Sincronizar álbumes propios con Firestore
      final List<DajovAlbum> localAlbums = ref.read(albumsProvider).userAlbums;
      for (final DajovAlbum album in localAlbums) {
        await syncService.upsertAlbum(uid: uid, album: album);
      }

      if (!ref.mounted) return;
      state = state.copyWith(
        isSyncingCloud: false,
        lastSyncedAt: DateTime.now(),
        statusMessage: 'Biblioteca sincronizada con Firestore.',
      );
    } catch (_) {
      if (!ref.mounted) return;
      state = state.copyWith(
        isSyncingCloud: false,
        errorMessage: 'Error al sincronizar con Cloud Firestore.',
      );
    }
  }

  DajovUserProfile _mapFirebaseUser(User user) {
    final String email = user.email ?? kDajovDefaultAccountEmail;
    final String name = (user.displayName != null &&
            user.displayName!.trim().isNotEmpty)
        ? user.displayName!.trim()
        : (user.isAnonymous ? 'Invitado Dajov' : _nameFromEmail(email));

    return DajovUserProfile(
      uid: user.uid,
      email: email,
      displayName: name,
      isAnonymous: user.isAnonymous,
      isCloudConnected: true,
    );
  }

  String _nameFromEmail(String email) {
    final String prefix = email.split('@').first.trim();
    if (prefix.isEmpty) return 'Joyver';
    return prefix[0].toUpperCase() + prefix.substring(1);
  }

  String _friendlyAuthError(FirebaseAuthException e) {
    return switch (e.code) {
      'user-not-found' => 'No existe una cuenta registrada con ese correo.',
      'wrong-password' || 'invalid-credential' => 'Contraseña incorrecta.',
      'email-already-in-use' => 'Ese correo ya está registrado en Dajov.',
      'weak-password' => 'La contraseña debe tener al menos 6 caracteres.',
      'invalid-email' => 'El formato del correo electrónico no es válido.',
      'operation-not-allowed' =>
        'Habilita el proveedor Google en Firebase Console (Authentication → Método de acceso → Google).',
      'popup-closed-by-user' || 'cancelled-popup-request' =>
        'Se cerró la ventana de Google antes de completar el inicio de sesión.',
      'popup-blocked' =>
        'El navegador bloqueó la ventana emergente de Google. Permítela e inténtalo de nuevo.',
      'unauthorized-domain' =>
        'Este dominio no está autorizado en Firebase Authentication → Configuración → Dominios autorizados.',
      _ => e.message ?? 'Error de autenticación (${e.code}).',
    };
  }
}

final NotifierProvider<AuthProfileNotifier, AuthProfileState>
    authProfileProvider =
    NotifierProvider<AuthProfileNotifier, AuthProfileState>(
  AuthProfileNotifier.new,
);
