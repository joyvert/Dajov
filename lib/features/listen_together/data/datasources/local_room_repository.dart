import 'dart:async';
import 'dart:math' as math;

import 'package:dajov/features/listen_together/domain/entities/listen_room_models.dart';
import 'package:dajov/features/listen_together/domain/repositories/listen_together_repository.dart';
import 'package:dajov/features/player/domain/entities/dajov_track.dart';
import 'package:dajov/features/player/domain/entities/playback_enums.dart';

/// Repositorio en memoria usado automáticamente cuando Firebase aún no está
/// enlazado en el dispositivo, permitiendo probar el flujo completo de salas y
/// reacciones flotantes sin bloqueos.
class LocalRoomRepository implements ListenTogetherRepository {
  final math.Random _random = math.Random();
  final Map<String, ListenRoom> _rooms = <String, ListenRoom>{};
  final Map<String, StreamController<ListenRoom?>> _roomStreams =
      <String, StreamController<ListenRoom?>>{};
  final Map<String, StreamController<FloatingReaction>> _reactionStreams =
      <String, StreamController<FloatingReaction>>{};

  String _generateCode() {
    const String chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final String suffix = List<String>.generate(
      4,
      (_) => chars[_random.nextInt(chars.length)],
    ).join();
    return 'DAJOV-$suffix';
  }

  StreamController<ListenRoom?> _roomController(String code) {
    return _roomStreams.putIfAbsent(
      code,
      StreamController<ListenRoom?>.broadcast,
    );
  }

  StreamController<FloatingReaction> _reactionController(String code) {
    return _reactionStreams.putIfAbsent(
      code,
      StreamController<FloatingReaction>.broadcast,
    );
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
    final int now = DateTime.now().millisecondsSinceEpoch;
    final ListenRoom room = ListenRoom(
      code: code,
      hostId: hostId,
      hostName: hostName,
      track: initialTrack,
      isPlaying: isPlaying,
      positionMs: position.inMilliseconds,
      playbackMode: playbackMode,
      updatedAtMs: now,
      lastUpdatedBy: hostId,
      participants: <RoomParticipant>[
        RoomParticipant(
          uid: hostId,
          displayName: hostName,
          email: hostEmail,
          photoUrl: hostPhotoUrl,
          isHost: true,
          joinedAtMs: now,
        ),
      ],
    );
    _rooms[code] = room;
    _roomController(code).add(room);
    return room;
  }

  @override
  Future<ListenRoom?> joinRoom({
    required String roomCode,
    required String userId,
    required String displayName,
    String? email,
    String? photoUrl,
  }) async {
    final String normalized = roomCode.trim().toUpperCase();
    final ListenRoom? existing = _rooms[normalized];
    if (existing == null) return null;

    final int now = DateTime.now().millisecondsSinceEpoch;
    final List<RoomParticipant> updatedParticipants = <RoomParticipant>[
      ...existing.participants.where((RoomParticipant p) => p.uid != userId),
      RoomParticipant(
        uid: userId,
        displayName: displayName,
        email: email,
        photoUrl: photoUrl,
        isHost: existing.hostId == userId,
        joinedAtMs: now,
      ),
    ];

    final ListenRoom updated =
        existing.copyWith(participants: updatedParticipants);
    _rooms[normalized] = updated;
    _roomController(normalized).add(updated);
    return updated;
  }

  @override
  Stream<ListenRoom?> watchRoom(String roomCode) {
    final String normalized = roomCode.trim().toUpperCase();
    return _roomController(normalized).stream;
  }

  @override
  Stream<FloatingReaction> watchReactions(String roomCode) {
    final String normalized = roomCode.trim().toUpperCase();
    return _reactionController(normalized).stream;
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
    final String normalized = roomCode.trim().toUpperCase();
    final ListenRoom? current = _rooms[normalized];
    if (current == null) return;

    final List<RoomParticipant> nextParticipants = updaterParticipant == null
        ? current.participants
        : <RoomParticipant>[
            ...current.participants
                .where((RoomParticipant p) => p.uid != updaterParticipant.uid),
            updaterParticipant,
          ];

    final ListenRoom updated = current.copyWith(
      track: track,
      isPlaying: isPlaying,
      positionMs: position.inMilliseconds,
      playbackMode: playbackMode,
      lastUpdatedBy: updatedByUid,
      participants: nextParticipants,
      updatedAtMs: DateTime.now().millisecondsSinceEpoch,
    );
    _rooms[normalized] = updated;
    _roomController(normalized).add(updated);
  }

  @override
  Future<void> sendReaction({
    required String roomCode,
    required String emoji,
    required String senderName,
  }) async {
    final String normalized = roomCode.trim().toUpperCase();
    if (!_rooms.containsKey(normalized)) return;

    final int now = DateTime.now().millisecondsSinceEpoch;
    _reactionController(normalized).add(
      FloatingReaction(
        id: 'rx-$now-${_random.nextInt(9999)}',
        emoji: emoji,
        senderName: senderName,
        createdAtMs: now,
        horizontalAlignment: 0.14 + (_random.nextDouble() * 0.72),
      ),
    );
  }

  @override
  Future<void> leaveRoom({
    required String roomCode,
    required String userId,
    required bool isHost,
  }) async {
    final String normalized = roomCode.trim().toUpperCase();
    final ListenRoom? current = _rooms[normalized];
    if (current == null) return;

    if (isHost) {
      _rooms.remove(normalized);
      _roomController(normalized).add(null);
      return;
    }

    final List<RoomParticipant> remaining = current.participants
        .where((RoomParticipant p) => p.uid != userId)
        .toList(growable: false);
    final ListenRoom updated = current.copyWith(participants: remaining);
    _rooms[normalized] = updated;
    _roomController(normalized).add(updated);
  }

  @override
  void dispose() {
    for (final StreamController<ListenRoom?> c in _roomStreams.values) {
      unawaited(c.close());
    }
    for (final StreamController<FloatingReaction> c
        in _reactionStreams.values) {
      unawaited(c.close());
    }
    _roomStreams.clear();
    _reactionStreams.clear();
    _rooms.clear();
  }
}
