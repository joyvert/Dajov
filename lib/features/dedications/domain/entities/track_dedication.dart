import 'package:flutter/foundation.dart';

@immutable
class TrackDedication {
  const TrackDedication({
    required this.trackId,
    required this.trackTitle,
    required this.trackArtist,
    required this.message,
    required this.updatedAtMillis,
    this.recipientName,
    this.specialDateLabel,
    this.imageUrl,
  });

  final String trackId;
  final String trackTitle;
  final String trackArtist;
  final String message;
  final String? recipientName;
  final String? specialDateLabel;
  final String? imageUrl;
  final int updatedAtMillis;

  bool get hasImage => imageUrl != null && imageUrl!.trim().isNotEmpty;

  TrackDedication copyWith({
    String? trackId,
    String? trackTitle,
    String? trackArtist,
    String? message,
    String? recipientName,
    String? specialDateLabel,
    String? imageUrl,
    int? updatedAtMillis,
  }) {
    return TrackDedication(
      trackId: trackId ?? this.trackId,
      trackTitle: trackTitle ?? this.trackTitle,
      trackArtist: trackArtist ?? this.trackArtist,
      message: message ?? this.message,
      recipientName: recipientName ?? this.recipientName,
      specialDateLabel: specialDateLabel ?? this.specialDateLabel,
      imageUrl: imageUrl ?? this.imageUrl,
      updatedAtMillis: updatedAtMillis ?? this.updatedAtMillis,
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'trackId': trackId,
        'trackTitle': trackTitle,
        'trackArtist': trackArtist,
        'message': message,
        'recipientName': recipientName,
        'specialDateLabel': specialDateLabel,
        'imageUrl': imageUrl,
        'updatedAtMillis': updatedAtMillis,
      };

  factory TrackDedication.fromJson(Map<String, dynamic> json) {
    return TrackDedication(
      trackId: (json['trackId'] as String?) ?? '',
      trackTitle: (json['trackTitle'] as String?) ?? 'Canción',
      trackArtist: (json['trackArtist'] as String?) ?? 'Artista',
      message: (json['message'] as String?) ?? '',
      recipientName: json['recipientName'] as String?,
      specialDateLabel: json['specialDateLabel'] as String?,
      imageUrl: json['imageUrl'] as String?,
      updatedAtMillis: (json['updatedAtMillis'] as num?)?.toInt() ?? 0,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is TrackDedication &&
        other.trackId == trackId &&
        other.trackTitle == trackTitle &&
        other.trackArtist == trackArtist &&
        other.message == message &&
        other.recipientName == recipientName &&
        other.specialDateLabel == specialDateLabel &&
        other.imageUrl == imageUrl &&
        other.updatedAtMillis == updatedAtMillis;
  }

  @override
  int get hashCode => Object.hash(
        trackId,
        trackTitle,
        trackArtist,
        message,
        recipientName,
        specialDateLabel,
        imageUrl,
        updatedAtMillis,
      );
}
