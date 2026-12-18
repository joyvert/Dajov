import 'package:dajov/features/listen_together/domain/entities/listen_room_models.dart';
import 'package:dajov/features/player/domain/entities/dajov_track.dart';
import 'package:dajov/features/player/domain/entities/playback_enums.dart';

abstract interface class ListenTogetherRepository {
  Future<ListenRoom> createRoom({
    required String hostId,
    required String hostName,
    String? hostEmail,
    String? hostPhotoUrl,
    required DajovTrack initialTrack,
    required bool isPlaying,
    required Duration position,
    required PlaybackMode playbackMode,
  });

  Future<ListenRoom?> joinRoom({
    required String roomCode,
    required String userId,
    required String displayName,
    String? email,
    String? photoUrl,
  });

  Stream<ListenRoom?> watchRoom(String roomCode);

  Stream<FloatingReaction> watchReactions(String roomCode);

  Future<void> syncPlayback({
    required String roomCode,
    required DajovTrack track,
    required bool isPlaying,
    required Duration position,
    required PlaybackMode playbackMode,
    required String updatedByUid,
    RoomParticipant? updaterParticipant,
  });

  Future<void> sendReaction({
    required String roomCode,
    required String emoji,
    required String senderName,
  });

  Future<void> leaveRoom({
    required String roomCode,
    required String userId,
    required bool isHost,
  });

  void dispose();
}
