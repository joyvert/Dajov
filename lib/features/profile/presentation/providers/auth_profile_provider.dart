import 'dart:async';

import 'package:dajov/core/firebase/firebase_bootstrap.dart';
import 'package:dajov/features/dedications/presentation/providers/dedications_provider.dart';
import 'package:dajov/features/library/presentation/providers/albums_provider.dart';
import 'package:dajov/features/player/presentation/providers/player_ui_provider.dart';
import 'package:dajov/features/profile/data/datasources/firestore_library_sync_service.dart';
import 'package:dajov/features/profile/data/datasources/google_desktop_oauth.dart';
import 'package:dajov/features/profile/data/datasources/offline_account_cache.dart';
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
  bool _explicitSignOut = false;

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
        final DajovUserProfile mapped = _mapFirebaseUser(currentUser);
        unawaited(_persistAndHydrateLocal(mapped));
        return AuthProfileState(
          profile: mapped,
          isFirebaseConfigured: true,
          hasResolvedInitialAuth: true,
        );
      }
      // Restaurar de inmediato el perfil guardado en caché local si el dispositivo
      // está sin internet o FirebaseAuth aún está iniciando.
      unawaited(_restoreCachedOfflineProfile(isFirebaseReady: true));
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

    unawaited(_restoreCachedOfflineProfile(isFirebaseReady: false));
    return const AuthProfileState(
      profile: DajovUserProfile.localDefault,
      isFirebaseConfigured: false,
      hasResolvedInitialAuth: true,
    );
  }

  Future<void> _restoreCachedOfflineProfile({
    required bool isFirebaseReady,
  }) async {
    final DajovUserProfile? cached =
        await ref.read(offlineAccountCacheProvider).loadCachedProfile();
    if (!ref.mounted || _explicitSignOut || cached == null) return;

    // Solo aplicar el caché si FirebaseAuth no ha autenticado ya una cuenta en vivo.
    if (!state.profile.isCloudConnected) {
      state = state.copyWith(
        profile: cached,
        isFirebaseConfigured: isFirebaseReady || state.isFirebaseConfigured,
        hasResolvedInitialAuth: true,
      );
    }
    await _hydrateLocalLibraryForUid(cached.uid);
  }

  Future<void> _persistAndHydrateLocal(DajovUserProfile profile) async {
    await ref.read(offlineAccountCacheProvider).saveCachedProfile(profile);
    if (!ref.mounted) return;
    await _hydrateLocalLibraryForUid(profile.uid);
  }

  Future<void> _hydrateLocalLibraryForUid(String uid) async {
    await ref.read(albumsProvider.notifier).loadLocalForUser(uid);
    if (!ref.mounted) return;
    await ref.read(playerUiProvider.notifier).loadLocalFavoritesForUser(uid);
  }

  void _bindFirebaseAuth() {
    unawaited(_authSubscription?.cancel());
    _authSubscription = FirebaseAuth.instance.authStateChanges().listen(
      (User? user) {
        if (!ref.mounted) return;
        if (user == null) {
          // Si el usuario NO cerró sesión manualmente y existe sesión cacheada
          // (p. ej. al abrir la app sin internet), conservar la sesión offline.
          if (!_explicitSignOut && state.profile.isCloudConnected) {
            state = state.copyWith(
              hasResolvedInitialAuth: true,
              isAuthenticating: false,
            );
            return;
          }
          state = state.copyWith(
            profile: DajovUserProfile.localDefault,
            hasResolvedInitialAuth: true,
            isAuthenticating: false,
          );
          return;
        }
        _explicitSignOut = false;
        final DajovUserProfile mapped = _mapFirebaseUser(user);
        state = state.copyWith(
          profile: mapped,
          hasResolvedInitialAuth: true,
          isAuthenticating: false,
          clearMessages: true,
        );
        unawaited(_persistAndHydrateLocal(mapped));
        unawaited(syncLibraryNow());
      },
    );
  }

  Future<void> signInWithGoogle() async {
    if (!state.isFirebaseConfigured) {
      state = state.copyWith(
        errorMessage: 'Firebase no está configurado en este entorno.',
      );
      return;
    }

    state = state.copyWith(isAuthenticating: true, clearMessages: true);
    try {
      final UserCredential credential;
      if (kIsWeb) {
        final GoogleAuthProvider provider = GoogleAuthProvider()
          ..setCustomParameters(
            const <String, String>{'prompt': 'select_account'},
          );
        try {
          credential = await FirebaseAuth.instance.signInWithPopup(provider);
        } on FirebaseAuthException catch (e) {
          if (e.code == 'popup-blocked') {
            await FirebaseAuth.instance.signInWithRedirect(provider);
            return;
          }
          rethrow;
        }
      } else if (defaultTargetPlatform == TargetPlatform.windows ||
          defaultTargetPlatform == TargetPlatform.android) {
        final ({String idToken, String? accessToken})? tokens =
            await signInWithGoogleDesktop();
        if (!ref.mounted) return;
        if (tokens == null) {
          state = state.copyWith(
            isAuthenticating: false,
            errorMessage:
                'Se canceló o no se completó el inicio de sesión con Google.',
          );
          return;
        }
        final OAuthCredential oauthCred = GoogleAuthProvider.credential(
          idToken: tokens.idToken,
          accessToken: tokens.accessToken,
        );
        credential = await FirebaseAuth.instance.signInWithCredential(oauthCred);
      } else {
        final GoogleAuthProvider provider = GoogleAuthProvider()
          ..setCustomParameters(
            const <String, String>{'prompt': 'select_account'},
          );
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
    _explicitSignOut = true;
    await ref.read(offlineAccountCacheProvider).clearCachedProfile();
    if (state.isFirebaseConfigured) {
      try {
        await FirebaseAuth.instance.signOut();
      } catch (_) {
        // Permitir cerrar sesión localmente incluso sin conexión.
      }
    }
    if (!ref.mounted) return;
    ref.read(playerUiProvider.notifier).replaceFavorites(const <String>{});
    ref.read(dedicationsProvider.notifier).resetForGuest();
    ref.read(albumsProvider.notifier).resetForGuest();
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
    unawaited(
      ref.read(offlineAccountCacheProvider).saveCachedProfile(updated),
    );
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

  Future<void> updateProfilePhoto(String? photoUrl) async {
    final DajovUserProfile updated = (photoUrl == null || photoUrl.isEmpty)
        ? state.profile.copyWith(clearPhoto: true)
        : state.profile.copyWith(photoUrl: photoUrl);

    unawaited(
      ref.read(offlineAccountCacheProvider).saveCachedProfile(updated),
    );
    if (state.isSignedInToCloud) {
      try {
        await ref.read(firestoreLibrarySyncProvider).upsertProfile(updated);
      } catch (_) {
        // Conservar en caché local si está offline.
      }
    }

    if (!ref.mounted) return;
    state = state.copyWith(
      profile: updated,
      statusMessage: photoUrl == null
          ? 'Foto de perfil restaurada.'
          : 'Foto de perfil actualizada.',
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

      // 0. Restaurar foto y nombre personalizados guardados en Firestore
      final ({String? displayName, String? photoUrl}) remoteProfile =
          await syncService.fetchProfileExtras(uid);
      if (ref.mounted &&
          (remoteProfile.photoUrl != null ||
              remoteProfile.displayName != null)) {
        final DajovUserProfile mergedProfile = state.profile.copyWith(
          displayName: remoteProfile.displayName ?? state.profile.displayName,
          photoUrl: remoteProfile.photoUrl ?? state.profile.photoUrl,
        );
        if (mergedProfile != state.profile) {
          state = state.copyWith(profile: mergedProfile);
          unawaited(
            ref.read(offlineAccountCacheProvider).saveCachedProfile(
                  mergedProfile,
                ),
          );
        }
      }

      // 1. Sincronizar favoritos de la cuenta del usuario en Firestore
      final CloudFavoritesSnapshot remoteFavorites =
          await syncService.fetchFavoritesSnapshot(uid);
      final PlayerUiState localPlayer = ref.read(playerUiProvider);
      final Set<String> mergedFavorites = <String>{
        ...remoteFavorites.favoriteIds,
        ...localPlayer.favoriteIds,
      };
      final Map<String, dynamic> mergedTracksDynamic = <String, dynamic>{
        ...remoteFavorites.tracksById,
        ...localPlayer.favoriteTracksById,
      };
      ref.read(playerUiProvider.notifier).replaceFavorites(
            mergedFavorites,
            favoriteTracksById: mergedTracksDynamic.cast(),
          );
      final PlayerUiState resolvedPlayer = ref.read(playerUiProvider);
      await ref.read(offlineAccountCacheProvider).saveFavoritesForUser(
            uid,
            favoriteIds: resolvedPlayer.favoriteIds,
            tracksById: resolvedPlayer.favoriteTracksById,
          );
      await syncService.saveFavorites(
        uid: uid,
        favoriteIds: resolvedPlayer.favoriteIds,
        favoriteTracksById: resolvedPlayer.favoriteTracksById,
      );

      // 2. Sincronizar álbumes y dedicatorias de la cuenta del usuario
      await ref.read(albumsProvider.notifier).syncWithCloudUser(uid);
      await ref.read(dedicationsProvider.notifier).reloadForUser(uid);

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
      photoUrl: (user.photoURL != null && user.photoURL!.trim().isNotEmpty)
          ? user.photoURL!.trim()
          : null,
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
