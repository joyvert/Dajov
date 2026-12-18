import 'dart:async';

import 'package:dajov/core/firebase/firebase_bootstrap.dart';
import 'package:dajov/features/listen_together/data/datasources/firebase_realtime_room_repository.dart';
import 'package:dajov/features/listen_together/data/datasources/local_room_repository.dart';
import 'package:dajov/features/listen_together/domain/entities/listen_room_models.dart';
import 'package:dajov/features/listen_together/domain/repositories/listen_together_repository.dart';
import 'package:dajov/features/player/domain/entities/dajov_track.dart';
import 'package:dajov/features/player/presentation/providers/player_ui_provider.dart';
import 'package:dajov/features/profile/domain/entities/dajov_user_profile.dart';
import 'package:dajov/features/profile/presentation/providers/auth_profile_provider.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final Provider<ListenTogetherRepository> listenTogetherRepositoryProvider =
    Provider<ListenTogetherRepository>((Ref ref) {
  final bool isFirebaseReady = ref.watch(firebaseReadyProvider);
  final ListenTogetherRepository repository = isFirebaseReady
      ? FirebaseRealtimeRoomRepository()
      : LocalRoomRepository();
  ref.onDispose(repository.dispose);
  return repository;
});

@immutable
class ListenTogetherState {
  const ListenTogetherState({
    this.activeRoom,
    this.isHost = false,
    this.isConnecting = false,
    this.isRealtimeCloud = false,
    this.floatingReactions = const <FloatingReaction>[],
    this.errorMessage,
  });

  final ListenRoom? activeRoom;
  final bool isHost;
  final bool isConnecting;
  final bool isRealtimeCloud;
  final List<FloatingReaction> floatingReactions;
  final String? errorMessage;

  bool get isInRoom => activeRoom != null;

  ListenTogetherState copyWith({
    ListenRoom? activeRoom,
    bool? isHost,
    bool? isConnecting,
    bool? isRealtimeCloud,
    List<FloatingReaction>? floatingReactions,
    String? errorMessage,
    bool clearRoom = false,
    bool clearError = false,
  }) {
    return ListenTogetherState(
      activeRoom: clearRoom ? null : (activeRoom ?? this.activeRoom),
      isHost: clearRoom ? false : (isHost ?? this.isHost),
      isConnecting: isConnecting ?? this.isConnecting,
      isRealtimeCloud: isRealtimeCloud ?? this.isRealtimeCloud,
      floatingReactions: floatingReactions ?? this.floatingReactions,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ListenTogetherState &&
        other.activeRoom == activeRoom &&
        other.isHost == isHost &&
        other.isConnecting == isConnecting &&
        other.isRealtimeCloud == isRealtimeCloud &&
        listEquals(other.floatingReactions, floatingReactions) &&
        other.errorMessage == errorMessage;
  }

  @override
  int get hashCode => Object.hash(
        activeRoom,
        isHost,
        isConnecting,
        isRealtimeCloud,
        Object.hashAll(floatingReactions),
        errorMessage,
      );
}

class ListenTogetherNotifier extends Notifier<ListenTogetherState> {
  static const int _driftThresholdMs = 1600;

  StreamSubscription<ListenRoom?>? _roomSubscription;
  StreamSubscription<FloatingReaction>? _reactionsSubscription;
  final List<Timer> _reactionCleanupTimers = <Timer>[];
  bool _isApplyingRemoteSync = false;
  int _lastLocalBroadcastAtMs = 0;

  @override
  ListenTogetherState build() {
    final bool isCloud = ref.watch(firebaseReadyProvider);

    ref.onDispose(() {
      unawaited(_cancelRoomStreams());
      for (final Timer timer in _reactionCleanupTimers) {
        timer.cancel();
      }
      _reactionCleanupTimers.clear();
    });

    return ListenTogetherState(isRealtimeCloud: isCloud);
  }

  Future<void> createRoom() async {
    if (state.isConnecting) return;

    state = state.copyWith(isConnecting: true, clearError: true);
    try {
      final DajovUserProfile profile = ref.read(authProfileProvider).profile;
      final PlayerUiState player = ref.read(playerUiProvider);

      final ListenRoom room =
          await ref.read(listenTogetherRepositoryProvider).createRoom(
                hostId: profile.uid,
                hostName: profile.displayName,
                hostEmail: profile.email,
                hostPhotoUrl: profile.photoUrl,
                initialTrack: player.currentTrack,
                isPlaying: player.isPlaying,
                position: player.position,
                playbackMode: player.mode,
              );

      if (!ref.mounted) return;
      state = state.copyWith(
        activeRoom: room,
        isHost: true,
        isConnecting: false,
      );
      _subscribeToRoom(room.code);
    } catch (_) {
      if (!ref.mounted) return;
      state = state.copyWith(
        isConnecting: false,
        errorMessage: 'No se pudo crear la sala sincronizada.',
      );
    }
  }

  Future<void> joinRoom(String rawCode) async {
    final String code = rawCode.trim().toUpperCase();
    if (code.isEmpty || state.isConnecting) return;

    state = state.copyWith(isConnecting: true, clearError: true);
    try {
      final DajovUserProfile profile = ref.read(authProfileProvider).profile;
      final ListenRoom? joined =
          await ref.read(listenTogetherRepositoryProvider).joinRoom(
                roomCode: code,
                userId: profile.uid,
                displayName: profile.displayName,
                email: profile.email,
                photoUrl: profile.photoUrl,
              );

      if (!ref.mounted) return;
      if (joined == null) {
        state = state.copyWith(
          isConnecting: false,
          errorMessage: 'No se encontró ninguna sala activa con el código "$code".',
        );
        return;
      }

      final bool isHost = joined.hostId == profile.uid;
      state = state.copyWith(
        activeRoom: joined,
        isHost: isHost,
        isConnecting: false,
      );
      _subscribeToRoom(joined.code);
      if (!isHost) {
        await _applyRemoteStateToLocalPlayer(joined);
      }
    } catch (_) {
      if (!ref.mounted) return;
      state = state.copyWith(
        isConnecting: false,
        errorMessage: 'Error al unirse a la sala "$code".',
      );
    }
  }

  Future<void> leaveRoom() async {
    final ListenRoom? room = state.activeRoom;
    if (room == null) return;

    final DajovUserProfile profile = ref.read(authProfileProvider).profile;
    final bool wasHost = state.isHost;

    await _cancelRoomStreams();
    state = state.copyWith(
      clearRoom: true,
      floatingReactions: const <FloatingReaction>[],
      clearError: true,
    );

    try {
      await ref.read(listenTogetherRepositoryProvider).leaveRoom(
            roomCode: room.code,
            userId: profile.uid,
            isHost: wasHost,
          );
    } catch (_) {
      // Ignorar fallo de red al salir.
    }
  }

  /// Llamado desde `PlayerUiNotifier` cuando cualquier participante de la sala
  /// colaborativa cambia pista, reproduce, pausa, hace seek o alterna Audio/Video.
  Future<void> broadcastHostPlayback({
    required DajovTrack track,
    required bool isPlaying,
    required Duration position,
    required PlaybackMode mode,
  }) async {
    final ListenRoom? room = state.activeRoom;
    if (room == null || _isApplyingRemoteSync) return;

    final DajovUserProfile profile = ref.read(authProfileProvider).profile;
    _lastLocalBroadcastAtMs = DateTime.now().millisecondsSinceEpoch;

    final RoomParticipant me = RoomParticipant(
      uid: profile.uid,
      displayName: profile.displayName,
      email: profile.email,
      photoUrl: profile.photoUrl,
      isHost: room.hostId == profile.uid,
      joinedAtMs: _lastLocalBroadcastAtMs,
    );

    try {
      await ref.read(listenTogetherRepositoryProvider).syncPlayback(
            roomCode: room.code,
            track: track,
            isPlaying: isPlaying,
            position: position,
            playbackMode: mode,
            updatedByUid: profile.uid,
            updaterParticipant: me,
          );
    } catch (_) {
      // Mantener reproducción local fluida ante microcortes de red.
    }
  }

  Future<void> sendReaction(String emoji) async {
    final ListenRoom? room = state.activeRoom;
    if (room == null) return;

    final DajovUserProfile profile = ref.read(authProfileProvider).profile;
    try {
      await ref.read(listenTogetherRepositoryProvider).sendReaction(
            roomCode: room.code,
            emoji: emoji,
            senderName: profile.displayName,
          );
    } catch (_) {
      // Silencioso en caso de desconexión momentánea.
    }
  }

  void _subscribeToRoom(String roomCode) {
    unawaited(_cancelRoomStreams());
    final ListenTogetherRepository repository =
        ref.read(listenTogetherRepositoryProvider);

    _roomSubscription = repository.watchRoom(roomCode).listen(
      (ListenRoom? room) {
        if (!ref.mounted) return;
        if (room == null) {
          unawaited(_cancelRoomStreams());
          state = state.copyWith(
            clearRoom: true,
            floatingReactions: const <FloatingReaction>[],
            errorMessage: 'El anfitrión cerró la sala.',
          );
          return;
        }
        state = state.copyWith(activeRoom: room);

        final String myUid = ref.read(authProfileProvider).profile.uid;
        final int nowMs = DateTime.now().millisecondsSinceEpoch;
        final bool isOwnRecentEcho = room.lastUpdatedBy == myUid &&
            (nowMs - _lastLocalBroadcastAtMs) < 2800;
        if (!isOwnRecentEcho && room.lastUpdatedBy != myUid) {
          unawaited(_applyRemoteStateToLocalPlayer(room));
        }
      },
    );

    _reactionsSubscription = repository.watchReactions(roomCode).listen(
      (FloatingReaction reaction) {
        if (!ref.mounted) return;
        final List<FloatingReaction> updated = <FloatingReaction>[
          ...state.floatingReactions,
          reaction,
        ];
        state = state.copyWith(floatingReactions: updated);

        late final Timer cleanupTimer;
        cleanupTimer = Timer(const Duration(milliseconds: 2600), () {
          _reactionCleanupTimers.remove(cleanupTimer);
          if (!ref.mounted) return;
          state = state.copyWith(
            floatingReactions: state.floatingReactions
                .where((FloatingReaction r) => r.id != reaction.id)
                .toList(growable: false),
          );
        });
        _reactionCleanupTimers.add(cleanupTimer);
      },
    );
  }

  Future<void> _applyRemoteStateToLocalPlayer(ListenRoom room) async {
    if (_isApplyingRemoteSync) return;
    _isApplyingRemoteSync = true;

    try {
      final PlayerUiState localPlayer = ref.read(playerUiProvider);
      final PlayerUiNotifier playerNotifier =
          ref.read(playerUiProvider.notifier);
      final Duration targetPosition = room.computeSyncedPosition();

      // 1. Cambio de pista sincronizado (o primera carga si aún no hay stream activo)
      if (localPlayer.currentTrack.id != room.track.id ||
          !localPlayer.hasActiveStream) {
        await playerNotifier.selectTrack(
          room.track,
          preferredMode: room.playbackMode,
        );
        final Duration syncedPos = room.computeSyncedPosition();
        if (syncedPos > const Duration(milliseconds: 800)) {
          playerNotifier.seekTo(syncedPos);
        }
        if (!room.isPlaying) {
          await playerNotifier.setPlayingState(false);
        }
        return;
      }

      // 2. Modo Audio/Video sincronizado
      if (localPlayer.mode != room.playbackMode) {
        await playerNotifier.togglePlaybackMode();
      }

      // 3. Compensación de deriva (solo busca si difiere > 1.6s)
      final int driftMs =
          (ref.read(playerUiProvider).position - targetPosition)
              .abs()
              .inMilliseconds;
      if (driftMs > _driftThresholdMs) {
        playerNotifier.seekTo(targetPosition);
      }

      // 4. Estado Play/Pause sincronizado de forma explícita (nunca toggle ciego)
      if (ref.read(playerUiProvider).isPlaying != room.isPlaying) {
        await playerNotifier.setPlayingState(room.isPlaying);
      }
    } finally {
      _isApplyingRemoteSync = false;
    }
  }

  Future<void> _cancelRoomStreams() async {
    final StreamSubscription<ListenRoom?>? oldRoom = _roomSubscription;
    final StreamSubscription<FloatingReaction>? oldReactions =
        _reactionsSubscription;
    _roomSubscription = null;
    _reactionsSubscription = null;
    await oldRoom?.cancel();
    await oldReactions?.cancel();
  }
}

final NotifierProvider<ListenTogetherNotifier, ListenTogetherState>
    listenTogetherProvider =
    NotifierProvider<ListenTogetherNotifier, ListenTogetherState>(
  ListenTogetherNotifier.new,
);
