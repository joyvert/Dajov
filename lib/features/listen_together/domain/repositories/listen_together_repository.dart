import 'package:dajov/features/listen_together/domain/entities/listen_room_models.dart';
import 'package:dajov/features/player/domain/entities/dajov_track.dart';
import 'package:dajov/features/player/domain/entities/playback_enums.dart';

abstract interface class ListenTogetherRepository {
  Future<ListenRoom> createRoom({
    required String hostId,
    required String hostName,
    required DajovTrack initialTrack,
    required bool isPlaying,
    required Duration position,
    required PlaybackMode playbackMode,
  });

  Future<ListenRoom?> joinRoom({
    required String roomCode,
    required String userId,
    required String displayName,
  });

  Stream<ListenRoom?> watchRoom(String roomCode);

  Stream<FloatingReaction> watchReactions(String roomCode);

  Future<void> syncPlayback({
    required String roomCode,
    required DajovTrack track,
    required bool isPlaying,
    required Duration position,
    required PlaybackMode playbackMode,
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
