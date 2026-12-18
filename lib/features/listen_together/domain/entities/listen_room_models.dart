import 'package:dajov/features/player/domain/entities/dajov_track.dart';
import 'package:dajov/features/player/domain/entities/playback_enums.dart';
import 'package:flutter/foundation.dart';

@immutable
class RoomParticipant {
  const RoomParticipant({
    required this.uid,
    required this.displayName,
    required this.isHost,
    required this.joinedAtMs,
    this.email,
    this.photoUrl,
  });

  final String uid;
  final String displayName;
  final bool isHost;
  final int joinedAtMs;
  final String? email;
  final String? photoUrl;

  String get initials {
    final String src = displayName.trim();
    if (src.isEmpty) return 'D';
    return src[0].toUpperCase();
  }

  Map<String, Object?> toMap() => <String, Object?>{
        'uid': uid,
        'displayName': displayName,
        'isHost': isHost,
        'joinedAtMs': joinedAtMs,
        if (email != null && email!.isNotEmpty) 'email': email,
        if (photoUrl != null && photoUrl!.isNotEmpty) 'photoUrl': photoUrl,
      };

  factory RoomParticipant.fromMap(String key, Map<dynamic, dynamic> map) {
    return RoomParticipant(
      uid: (map['uid'] as String?) ?? key,
      displayName: (map['displayName'] as String?) ?? 'Oyente',
      isHost: (map['isHost'] as bool?) ?? false,
      joinedAtMs: (map['joinedAtMs'] as num?)?.toInt() ?? 0,
      email: map['email'] as String?,
      photoUrl: map['photoUrl'] as String?,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is RoomParticipant &&
        other.uid == uid &&
        other.displayName == displayName &&
        other.isHost == isHost &&
        other.joinedAtMs == joinedAtMs &&
        other.email == email &&
        other.photoUrl == photoUrl;
  }

  @override
  int get hashCode =>
      Object.hash(uid, displayName, isHost, joinedAtMs, email, photoUrl);
}

@immutable
class FloatingReaction {
  const FloatingReaction({
    required this.id,
    required this.emoji,
    required this.senderName,
    required this.createdAtMs,
    required this.horizontalAlignment,
  });

  final String id;
  final String emoji;
  final String senderName;
  final int createdAtMs;

  /// Posición horizontal normalizada entre 0.12 y 0.88 para distribuir partículas.
  final double horizontalAlignment;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is FloatingReaction &&
        other.id == id &&
        other.emoji == emoji &&
        other.senderName == senderName &&
        other.createdAtMs == createdAtMs &&
        other.horizontalAlignment == horizontalAlignment;
  }

  @override
  int get hashCode =>
      Object.hash(id, emoji, senderName, createdAtMs, horizontalAlignment);
}

@immutable
class ListenRoom {
  const ListenRoom({
    required this.code,
    required this.hostId,
    required this.hostName,
    required this.track,
    required this.isPlaying,
    required this.positionMs,
    required this.playbackMode,
    required this.updatedAtMs,
    required this.participants,
    this.lastUpdatedBy,
  });

  final String code;
  final String hostId;
  final String hostName;
  final DajovTrack track;
  final bool isPlaying;
  final int positionMs;
  final PlaybackMode playbackMode;
  final int updatedAtMs;
  final List<RoomParticipant> participants;
  final String? lastUpdatedBy;

  /// Calcula la posición exacta compensando el tiempo transcurrido desde
  /// la última actualización del servidor cuando la sala está reproduciendo.
  Duration computeSyncedPosition({int? nowEpochMs}) {
    final int now = nowEpochMs ?? DateTime.now().millisecondsSinceEpoch;
    int projectedMs = positionMs;
    if (isPlaying && updatedAtMs > 0) {
      final int elapsed = (now - updatedAtMs).clamp(0, 600000);
      projectedMs += elapsed;
    }
    final int maxMs = track.duration.inMilliseconds;
    if (maxMs > 0) {
      projectedMs = projectedMs.clamp(0, maxMs);
    } else if (projectedMs < 0) {
      projectedMs = 0;
    }
    return Duration(milliseconds: projectedMs);
  }

  ListenRoom copyWith({
    String? code,
    String? hostId,
    String? hostName,
    DajovTrack? track,
    bool? isPlaying,
    int? positionMs,
    PlaybackMode? playbackMode,
    int? updatedAtMs,
    List<RoomParticipant>? participants,
    String? lastUpdatedBy,
  }) {
    return ListenRoom(
      code: code ?? this.code,
      hostId: hostId ?? this.hostId,
      hostName: hostName ?? this.hostName,
      track: track ?? this.track,
      isPlaying: isPlaying ?? this.isPlaying,
      positionMs: positionMs ?? this.positionMs,
      playbackMode: playbackMode ?? this.playbackMode,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
      participants: participants ?? this.participants,
      lastUpdatedBy: lastUpdatedBy ?? this.lastUpdatedBy,
    );
  }

  static Map<String, Object?> encodeTrack(DajovTrack track) {
    return <String, Object?>{
      'id': track.id,
      'videoId': track.videoId,
      'title': track.title,
      'artist': track.artist,
      'album': track.album,
      'durationMs': track.duration.inMilliseconds,
      'artworkUrl': track.artworkUrl,
      'hasOfficialVideo': track.hasOfficialVideo,
      'dominantColorValue': track.dominantColorValue,
      'accentColorValue': track.accentColorValue,
    };
  }

  static DajovTrack decodeTrack(Map<dynamic, dynamic> map) {
    return DajovTrack(
      id: (map['id'] as String?) ?? 'synced-track',
      videoId: map['videoId'] as String?,
      title: (map['title'] as String?) ?? 'Pista sincronizada',
      artist: (map['artist'] as String?) ?? 'Artista',
      album: (map['album'] as String?) ?? 'Escuchar Juntos',
      duration: Duration(
        milliseconds: (map['durationMs'] as num?)?.toInt() ?? 0,
      ),
      artworkUrl: map['artworkUrl'] as String?,
      hasOfficialVideo: (map['hasOfficialVideo'] as bool?) ?? true,
      dominantColorValue:
          (map['dominantColorValue'] as num?)?.toInt() ?? 0xFF160C07,
      accentColorValue:
          (map['accentColorValue'] as num?)?.toInt() ?? 0xFFFF5E00,
    );
  }

  factory ListenRoom.fromMap(String code, Map<dynamic, dynamic> map) {
    final Object? rawTrack = map['track'];
    final DajovTrack parsedTrack = rawTrack is Map<dynamic, dynamic>
        ? decodeTrack(rawTrack)
        : DajovFeaturedCatalog.showcase.first;

    final String modeName =
        (map['playbackMode'] as String?) ?? PlaybackMode.audio.name;
    final PlaybackMode parsedMode = PlaybackMode.values.firstWhere(
      (PlaybackMode m) => m.name == modeName,
      orElse: () => PlaybackMode.audio,
    );

    final List<RoomParticipant> parsedParticipants = <RoomParticipant>[];
    final Object? rawParticipants = map['participants'];
    if (rawParticipants is Map<dynamic, dynamic>) {
      rawParticipants.forEach((dynamic key, dynamic value) {
        if (value is Map<dynamic, dynamic>) {
          parsedParticipants.add(
            RoomParticipant.fromMap(key.toString(), value),
          );
        }
      });
    }
    parsedParticipants.sort(
      (RoomParticipant a, RoomParticipant b) =>
          (b.isHost ? 1 : 0).compareTo(a.isHost ? 1 : 0),
    );

    return ListenRoom(
      code: code,
      hostId: (map['hostId'] as String?) ?? '',
      hostName: (map['hostName'] as String?) ?? 'Anfitrión',
      track: parsedTrack,
      isPlaying: (map['isPlaying'] as bool?) ?? false,
      positionMs: (map['positionMs'] as num?)?.toInt() ?? 0,
      playbackMode: parsedMode,
      updatedAtMs: (map['updatedAtMs'] as num?)?.toInt() ?? 0,
      participants: List<RoomParticipant>.unmodifiable(parsedParticipants),
      lastUpdatedBy: map['lastUpdatedBy'] as String?,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ListenRoom &&
        other.code == code &&
        other.hostId == hostId &&
        other.hostName == hostName &&
        other.track == track &&
        other.isPlaying == isPlaying &&
        other.positionMs == positionMs &&
        other.playbackMode == playbackMode &&
        other.updatedAtMs == updatedAtMs &&
        other.lastUpdatedBy == lastUpdatedBy &&
        listEquals(other.participants, participants);
  }

  @override
  int get hashCode => Object.hash(
        code,
        hostId,
        hostName,
        track,
        isPlaying,
        positionMs,
        playbackMode,
        updatedAtMs,
        lastUpdatedBy,
        Object.hashAll(participants),
      );
}
