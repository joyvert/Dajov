import 'package:dajov/features/player/domain/entities/dajov_track.dart';
import 'package:flutter/foundation.dart';

@immutable
class OfflineTrackRecord {
  const OfflineTrackRecord({
    required this.track,
    required this.localAudioPath,
    required this.fileSizeBytes,
    required this.downloadedAtMillis,
  });

  final DajovTrack track;
  final String localAudioPath;
  final int fileSizeBytes;
  final int downloadedAtMillis;

  Map<String, Object?> toJson() {
    return <String, Object?>{
      'track': track.toJson(),
      'localAudioPath': localAudioPath,
      'fileSizeBytes': fileSizeBytes,
      'downloadedAtMillis': downloadedAtMillis,
    };
  }

  factory OfflineTrackRecord.fromJson(Map<String, dynamic> json) {
    final Object? rawTrack = json['track'];
    final DajovTrack parsedTrack = rawTrack is Map<String, dynamic>
        ? DajovTrack.fromJson(rawTrack)
        : const DajovTrack(
            id: 'offline-unknown',
            title: 'Pista descargada',
            artist: 'Dajov Offline',
            album: 'Descargas',
            duration: Duration.zero,
          );

    return OfflineTrackRecord(
      track: parsedTrack,
      localAudioPath: (json['localAudioPath'] as String?) ?? '',
      fileSizeBytes: (json['fileSizeBytes'] as num?)?.toInt() ?? 0,
      downloadedAtMillis: (json['downloadedAtMillis'] as num?)?.toInt() ?? 0,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is OfflineTrackRecord &&
        other.track == track &&
        other.localAudioPath == localAudioPath &&
        other.fileSizeBytes == fileSizeBytes &&
        other.downloadedAtMillis == downloadedAtMillis;
  }

  @override
  int get hashCode => Object.hash(
        track,
        localAudioPath,
        fileSizeBytes,
        downloadedAtMillis,
      );
}
