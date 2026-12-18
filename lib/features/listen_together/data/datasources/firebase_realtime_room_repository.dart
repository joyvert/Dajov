import 'dart:async';
import 'dart:math' as math;

import 'package:dajov/features/listen_together/domain/entities/listen_room_models.dart';
import 'package:dajov/features/listen_together/domain/repositories/listen_together_repository.dart';
import 'package:dajov/features/player/domain/entities/dajov_track.dart';
import 'package:dajov/features/player/domain/entities/playback_enums.dart';
import 'package:firebase_database/firebase_database.dart';

class FirebaseRealtimeRoomRepository implements ListenTogetherRepository {
  FirebaseRealtimeRoomRepository({FirebaseDatabase? database})
      : _databaseOverride = database;

  final FirebaseDatabase? _databaseOverride;
  final math.Random _random = math.Random();

  FirebaseDatabase get _db => _databaseOverride ?? FirebaseDatabase.instance;

  DatabaseReference _roomRef(String code) =>
      _db.ref('rooms/${code.trim().toUpperCase()}');

  String _generateCode() {
    const String chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final String suffix = List<String>.generate(
      4,
      (_) => chars[_random.nextInt(chars.length)],
    ).join();
    return 'DAJOV-$suffix';
  }

  @override
  Future<ListenRoom> createRoom({
    required String hostId,
    required String hostName,
    String? hostEmail,
    String? hostPhotoUrl,
    required DajovTrack initialTrack,
    required bool isPlaying,
    required Duration position,
    required PlaybackMode playbackMode,
  }) async {
    final String code = _generateCode();
    final int nowMs = DateTime.now().millisecondsSinceEpoch;
    final DatabaseReference ref = _roomRef(code);

    final RoomParticipant hostParticipant = RoomParticipant(
      uid: hostId,
      displayName: hostName,
      email: hostEmail,
      photoUrl: hostPhotoUrl,
      isHost: true,
      joinedAtMs: nowMs,
    );

    await ref.set(<String, Object?>{
      'code': code,
      'hostId': hostId,
      'hostName': hostName,
      'track': ListenRoom.encodeTrack(initialTrack),
      'isPlaying': isPlaying,
      'positionMs': position.inMilliseconds,
      'playbackMode': playbackMode.name,
      'lastUpdatedBy': hostId,
      'updatedAtMs': ServerValue.timestamp,
      'participants': <String, Object?>{
        hostId: hostParticipant.toMap(),
      },
    });

    await ref.child('participants/$hostId').onDisconnect().remove();

    return ListenRoom(
      code: code,
      hostId: hostId,
      hostName: hostName,
      track: initialTrack,
      isPlaying: isPlaying,
      positionMs: position.inMilliseconds,
      playbackMode: playbackMode,
      updatedAtMs: nowMs,
      lastUpdatedBy: hostId,
      participants: <RoomParticipant>[hostParticipant],
    );
  }

  @override
  Future<ListenRoom?> joinRoom({
    required String roomCode,
    required String userId,
    required String displayName,
    String? email,
    String? photoUrl,
  }) async {
    final String normalizedCode = roomCode.trim().toUpperCase();
    final DatabaseReference ref = _roomRef(normalizedCode);
    final DataSnapshot snapshot = await ref.get();
    final Object? raw = snapshot.value;
    if (!snapshot.exists || raw is! Map<dynamic, dynamic>) {
      return null;
    }

    final int nowMs = DateTime.now().millisecondsSinceEpoch;
    final RoomParticipant participant = RoomParticipant(
      uid: userId,
      displayName: displayName,
      email: email,
      photoUrl: photoUrl,
      isHost: raw['hostId'] == userId,
      joinedAtMs: nowMs,
    );

    final DatabaseReference participantRef = ref.child('participants/$userId');
    await participantRef.set(participant.toMap());
    await participantRef.onDisconnect().remove();

    final DataSnapshot updatedSnapshot = await ref.get();
    final Object? updatedRaw = updatedSnapshot.value;
    if (updatedRaw is! Map<dynamic, dynamic>) return null;
    return ListenRoom.fromMap(normalizedCode, updatedRaw);
  }

  @override
  Stream<ListenRoom?> watchRoom(String roomCode) {
    final String normalizedCode = roomCode.trim().toUpperCase();
    return _roomRef(normalizedCode).onValue.map((DatabaseEvent event) {
      final Object? raw = event.snapshot.value;
      if (!event.snapshot.exists || raw is! Map<dynamic, dynamic>) {
        return null;
      }
      return ListenRoom.fromMap(normalizedCode, raw);
    });
  }

  @override
  Stream<FloatingReaction> watchReactions(String roomCode) {
    final String normalizedCode = roomCode.trim().toUpperCase();
    final int listeningStartedAt = DateTime.now().millisecondsSinceEpoch - 1500;

    return _roomRef(normalizedCode)
        .child('reactions')
        .limitToLast(12)
        .onChildAdded
        .where((DatabaseEvent event) {
      final Object? raw = event.snapshot.value;
      if (raw is! Map<dynamic, dynamic>) return false;
      final int createdAt = (raw['createdAtMs'] as num?)?.toInt() ?? 0;
      return createdAt >= listeningStartedAt;
    }).map((DatabaseEvent event) {
      final Map<dynamic, dynamic> data =
          event.snapshot.value! as Map<dynamic, dynamic>;
      return FloatingReaction(
        id: event.snapshot.key ??
            DateTime.now().microsecondsSinceEpoch.toString(),
        emoji: (data['emoji'] as String?) ?? '🔥',
        senderName: (data['senderName'] as String?) ?? 'Oyente',
        createdAtMs: (data['createdAtMs'] as num?)?.toInt() ??
            DateTime.now().millisecondsSinceEpoch,
        horizontalAlignment: 0.14 + (_random.nextDouble() * 0.72),
      );
    });
  }

  @override
  Future<void> syncPlayback({
    required String roomCode,
    required DajovTrack track,
    required bool isPlaying,
    required Duration position,
    required PlaybackMode playbackMode,
    required String updatedByUid,
    RoomParticipant? updaterParticipant,
  }) async {
    final Map<String, Object?> payload = <String, Object?>{
      'track': ListenRoom.encodeTrack(track),
      'isPlaying': isPlaying,
      'positionMs': position.inMilliseconds,
      'playbackMode': playbackMode.name,
      'lastUpdatedBy': updatedByUid,
      'updatedAtMs': ServerValue.timestamp,
    };
    if (updaterParticipant != null) {
      payload['participants/${updaterParticipant.uid}'] =
          updaterParticipant.toMap();
    }
    await _roomRef(roomCode).update(payload);
  }

  @override
  Future<void> sendReaction({
    required String roomCode,
    required String emoji,
    required String senderName,
  }) async {
    final DatabaseReference reactionRef =
        _roomRef(roomCode).child('reactions').push();
    await reactionRef.set(<String, Object?>{
      'emoji': emoji,
      'senderName': senderName,
      'createdAtMs': ServerValue.timestamp,
    });
  }

  @override
  Future<void> leaveRoom({
    required String roomCode,
    required String userId,
    required bool isHost,
  }) async {
    final DatabaseReference ref = _roomRef(roomCode);
    await ref.child('participants/$userId').remove();
    if (isHost) {
      await ref.remove();
    }
  }

  @override
  void dispose() {}
}
