import 'package:dajov/features/lyrics/data/parsers/lrc_parser.dart';
import 'package:dajov/features/lyrics/domain/entities/lyric_line.dart';
import 'package:dajov/features/player/domain/entities/dajov_track.dart';
import 'package:dio/dio.dart';

class LrclibRemoteDatasource {
  LrclibRemoteDatasource({required Dio dio}) : _dio = dio;

  static const String _baseUrl = 'https://lrclib.net/api';

  final Dio _dio;

  Future<TrackLyrics?> fetchLyrics(
    DajovTrack track, {
    String? customQuery,
  }) async {
    if (customQuery != null && customQuery.trim().isNotEmpty) {
      final List<Map<String, dynamic>> manualHits = await _searchRecords(
        <String, Object?>{'q': customQuery.trim()},
      );
      return _selectBestCandidate(
        trackId: track.id,
        candidates: manualHits,
        targetDurationSec: track.duration.inSeconds,
      );
    }

    final CleanedTrackMetadata cleaned = TrackTitleCleaner.clean(
      rawTitle: track.title,
      rawArtist: track.artist,
    );

    // Etapa 1: Búsqueda exacta por /api/get cuando conocemos título, artista y duración.
    if (cleaned.trackName.isNotEmpty && cleaned.artistName.isNotEmpty) {
      final Map<String, dynamic>? exact = await _getExactRecord(
        trackName: cleaned.trackName,
        artistName: cleaned.artistName,
        durationSec: track.duration.inSeconds,
      );
      if (exact != null) {
        final TrackLyrics mapped = _mapRecord(track.id, exact);
        if (mapped.isSynced || mapped.isInstrumental) {
          return mapped;
        }
      }
    }

    // Etapa 2: Búsqueda estructurada en /api/search priorizando letras sincronizadas.
    if (cleaned.trackName.isNotEmpty) {
      final List<Map<String, dynamic>> structuredHits = await _searchRecords(
        <String, Object?>{
          'track_name': cleaned.trackName,
          if (cleaned.artistName.isNotEmpty) 'artist_name': cleaned.artistName,
        },
      );
      final TrackLyrics? bestStructured = _selectBestCandidate(
        trackId: track.id,
        candidates: structuredHits,
        targetDurationSec: track.duration.inSeconds,
      );
      if (bestStructured != null && bestStructured.hasAnyLyrics) {
        return bestStructured;
      }
    }

    // Etapa 3: Búsqueda amplia con parámetro general `q`.
    final String broadQuery =
        '${cleaned.artistName} ${cleaned.trackName}'.trim();
    if (broadQuery.isEmpty) return null;

    final List<Map<String, dynamic>> broadHits = await _searchRecords(
      <String, Object?>{'q': broadQuery},
    );
    return _selectBestCandidate(
      trackId: track.id,
      candidates: broadHits,
      targetDurationSec: track.duration.inSeconds,
    );
  }

  Future<Map<String, dynamic>?> _getExactRecord({
    required String trackName,
    required String artistName,
    required int durationSec,
  }) async {
    try {
      final Response<dynamic> response = await _dio.get<dynamic>(
        '$_baseUrl/get',
        queryParameters: <String, Object?>{
          'track_name': trackName,
          'artist_name': artistName,
          if (durationSec > 0) 'duration': durationSec,
        },
        options: Options(
          validateStatus: (int? status) =>
              status != null && (status == 200 || status == 404),
        ),
      );
      if (response.statusCode == 200 && response.data is Map<String, dynamic>) {
        return response.data as Map<String, dynamic>;
      }
    } catch (_) {
      // Continuar con búsqueda difusa en etapas siguientes.
    }
    return null;
  }

  Future<List<Map<String, dynamic>>> _searchRecords(
    Map<String, Object?> queryParameters,
  ) async {
    try {
      final Response<dynamic> response = await _dio.get<dynamic>(
        '$_baseUrl/search',
        queryParameters: queryParameters,
        options: Options(
          validateStatus: (int? status) =>
              status != null && status >= 200 && status < 500,
        ),
      );
      if (response.statusCode == 200 && response.data is List<dynamic>) {
        return (response.data as List<dynamic>)
            .whereType<Map<String, dynamic>>()
            .toList(growable: false);
      }
    } catch (_) {
      return const <Map<String, dynamic>>[];
    }
    return const <Map<String, dynamic>>[];
  }

  TrackLyrics? _selectBestCandidate({
    required String trackId,
    required List<Map<String, dynamic>> candidates,
    required int targetDurationSec,
  }) {
    if (candidates.isEmpty) return null;

    Map<String, dynamic>? bestRecord;
    double bestScore = -10000;

    for (final Map<String, dynamic> candidate in candidates) {
      final String? synced = candidate['syncedLyrics'] as String?;
      final String? plain = candidate['plainLyrics'] as String?;
      final bool instrumental = (candidate['instrumental'] as bool?) ?? false;

      final bool hasSynced = synced != null && synced.trim().isNotEmpty;
      final bool hasPlain = plain != null && plain.trim().isNotEmpty;
      if (!hasSynced && !hasPlain && !instrumental) continue;

      double score = 0;
      if (hasSynced) {
        score += 120;
      } else if (hasPlain) {
        score += 40;
      } else if (instrumental) {
        score += 20;
      }

      final num? rawDuration = candidate['duration'] as num?;
      if (rawDuration != null && targetDurationSec > 0) {
        final double diff = (rawDuration.toDouble() - targetDurationSec).abs();
        if (diff <= 2) {
          score += 60;
        } else if (diff <= 6) {
          score += 30;
        } else if (diff <= 15) {
          score += 10;
        } else {
          score -= diff.clamp(0, 60);
        }
      }

      if (score > bestScore) {
        bestScore = score;
        bestRecord = candidate;
      }
    }

    if (bestRecord == null) return null;
    return _mapRecord(trackId, bestRecord);
  }

  TrackLyrics _mapRecord(String trackId, Map<String, dynamic> record) {
    final String? rawSynced = record['syncedLyrics'] as String?;
    final String? rawPlain = record['plainLyrics'] as String?;
    final bool instrumental = (record['instrumental'] as bool?) ?? false;

    final List<LyricLine> lines =
        rawSynced != null ? LrcParser.parse(rawSynced) : const <LyricLine>[];

    return TrackLyrics(
      trackId: trackId,
      lines: lines,
      plainLyrics: rawPlain?.trim(),
      sourceTrackName: (record['trackName'] as String?) ??
          (record['name'] as String?),
      sourceArtistName: record['artistName'] as String?,
      isInstrumental: instrumental && lines.isEmpty,
    );
  }
}
