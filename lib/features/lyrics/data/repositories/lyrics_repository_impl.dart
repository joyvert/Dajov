import 'package:dajov/features/lyrics/data/datasources/lrclib_remote_datasource.dart';
import 'package:dajov/features/lyrics/domain/entities/lyric_line.dart';
import 'package:dajov/features/lyrics/domain/repositories/lyrics_repository.dart';
import 'package:dajov/features/player/domain/entities/dajov_track.dart';

class LyricsRepositoryImpl implements LyricsRepository {
  LyricsRepositoryImpl({required LrclibRemoteDatasource remoteDatasource})
      : _remote = remoteDatasource;

  static const int _maxCacheEntries = 50;

  final LrclibRemoteDatasource _remote;
  final Map<String, TrackLyrics> _cache = <String, TrackLyrics>{};

  @override
  TrackLyrics? getCachedLyrics(String trackId) => _cache[trackId];

  @override
  Future<TrackLyrics?> fetchLyricsForTrack(
    DajovTrack track, {
    String? customQuery,
    bool forceRefresh = false,
  }) async {
    final bool useCache =
        !forceRefresh && (customQuery == null || customQuery.trim().isEmpty);

    if (useCache) {
      final TrackLyrics? cached = _cache[track.id];
      if (cached != null) return cached;
    }

    final TrackLyrics? fetched = await _remote.fetchLyrics(
      track,
      customQuery: customQuery,
    );

    if (fetched != null && fetched.hasAnyLyrics) {
      if (_cache.length >= _maxCacheEntries) {
        _cache.remove(_cache.keys.first);
      }
      _cache[track.id] = fetched;
    }
    return fetched;
  }
}
