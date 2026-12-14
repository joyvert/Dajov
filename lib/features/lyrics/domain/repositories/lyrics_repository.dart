import 'package:dajov/features/lyrics/domain/entities/lyric_line.dart';
import 'package:dajov/features/player/domain/entities/dajov_track.dart';

abstract interface class LyricsRepository {
  Future<TrackLyrics?> fetchLyricsForTrack(
    DajovTrack track, {
    String? customQuery,
    bool forceRefresh = false,
  });

  TrackLyrics? getCachedLyrics(String trackId);
}
