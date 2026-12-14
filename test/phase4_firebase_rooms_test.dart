import 'package:dajov/core/firebase/firebase_bootstrap.dart';
import 'package:dajov/features/listen_together/domain/entities/listen_room_models.dart';
import 'package:dajov/features/listen_together/presentation/providers/listen_together_provider.dart';
import 'package:dajov/features/player/domain/entities/dajov_track.dart';
import 'package:dajov/features/player/presentation/providers/player_ui_provider.dart';
import 'package:dajov/features/profile/presentation/providers/auth_profile_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AuthProfileNotifier default account', () {
    test('preconfigures joyvertr@gmail.com as primary account', () {
      final ProviderContainer container = ProviderContainer();
      addTearDown(container.dispose);

      final AuthProfileState auth = container.read(authProfileProvider);
      expect(auth.profile.email, kDajovDefaultAccountEmail);
      expect(auth.profile.email, 'joyvertr@gmail.com');
    });
  });

  group('ListenRoom drift compensation', () {
    test('projects live position while playing and holds steady when paused',
        () {
      final DajovTrack track = DajovFeaturedCatalog.showcase.first;
      final ListenRoom playingRoom = ListenRoom(
        code: 'DAJOV-TEST',
        hostId: 'u1',
        hostName: 'Joyver',
        track: track,
        isPlaying: true,
        positionMs: 30000,
        playbackMode: PlaybackMode.audio,
        updatedAtMs: 1000000,
        participants: const <RoomParticipant>[],
      );

      expect(
        playingRoom.computeSyncedPosition(nowEpochMs: 1004500),
        const Duration(milliseconds: 34500),
      );

      final ListenRoom pausedRoom = playingRoom.copyWith(isPlaying: false);
      expect(
        pausedRoom.computeSyncedPosition(nowEpochMs: 1009000),
        const Duration(milliseconds: 30000),
      );
    });
  });

  group('ListenTogetherNotifier synchronized room flow', () {
    test('creates room, syncs host playback, emits reaction, and leaves cleanly',
        () async {
      final ProviderContainer container = ProviderContainer();
      addTearDown(container.dispose);

      final ListenTogetherNotifier roomNotifier =
          container.read(listenTogetherProvider.notifier);
      final PlayerUiNotifier playerNotifier =
          container.read(playerUiProvider.notifier);

      await roomNotifier.createRoom();
      final ListenTogetherState created =
          container.read(listenTogetherProvider);
      expect(created.isInRoom, isTrue);
      expect(created.isHost, isTrue);
      expect(created.activeRoom!.code, startsWith('DAJOV-'));

      // Host cambia de pista y busca a 0:45 -> la sala debe sincronizarse automáticamente
      final DajovTrack nextTrack = DajovFeaturedCatalog.showcase[1];
      await playerNotifier.selectTrack(nextTrack);
      playerNotifier.seekTo(const Duration(seconds: 45));
      await Future<void>.delayed(const Duration(milliseconds: 20));

      final ListenRoom updatedRoom =
          container.read(listenTogetherProvider).activeRoom!;
      expect(updatedRoom.track.id, nextTrack.id);
      expect(updatedRoom.positionMs, 45000);

      // Reacción flotante
      await roomNotifier.sendReaction('🔥');
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(
        container.read(listenTogetherProvider).floatingReactions.length,
        1,
      );
      expect(
        container.read(listenTogetherProvider).floatingReactions.first.emoji,
        '🔥',
      );

      await roomNotifier.leaveRoom();
      expect(container.read(listenTogetherProvider).isInRoom, isFalse);
    });
  });
}
