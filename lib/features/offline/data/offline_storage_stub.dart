import 'package:dajov/features/offline/domain/entities/offline_track_record.dart';
import 'package:dajov/features/player/domain/entities/dajov_track.dart';
import 'package:dio/dio.dart';

class OfflineStorage {
  Future<Map<String, OfflineTrackRecord>> loadIndex() async =>
      const <String, OfflineTrackRecord>{};

  Future<String?> getValidLocalAudioPath(String trackId) async => null;

  Future<OfflineTrackRecord> downloadTrackAudio({
    required Dio dio,
    required DajovTrack track,
    required String audioUrl,
    Map<String, String> headers = const <String, String>{},
    void Function(double progress)? onProgress,
    CancelToken? cancelToken,
  }) {
    throw UnsupportedError(
      'Las descargas offline solo están disponibles en Android y Windows.',
    );
  }

  Future<void> deleteTrack(String trackId) async {}

  Future<void> clearAll() async {}
}
