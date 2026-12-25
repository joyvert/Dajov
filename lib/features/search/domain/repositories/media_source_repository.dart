import 'package:dajov/features/player/domain/entities/dajov_track.dart';
import 'package:dajov/features/search/domain/entities/search_models.dart';

abstract interface class MediaSourceRepository {
  Future<List<DajovTrack>> searchTracks(
    String query, {
    SearchFilterType filter = SearchFilterType.all,
    SearchSourceMode preferredSource = SearchSourceMode.youtubeExplode,
  });

  Future<List<String>> getSuggestions(
    String query, {
    SearchSourceMode preferredSource = SearchSourceMode.youtubeExplode,
  });

  Future<ResolvedMediaStreams> resolveStreams(
    String videoId, {
    SearchSourceMode preferredSource = SearchSourceMode.youtubeExplode,
    bool forceRefresh = false,
    bool preferAlternateClient = false,
    bool requireVideo = false,
  });

  /// Resuelve el `videoId` reproducible de una pista de catálogo (por ejemplo,
  /// descubierta vía iTunes Search API) manteniendo sus metadatos y portada HD.
  Future<DajovTrack> resolvePlayableTrack(DajovTrack track);

  ResolvedMediaStreams? getCachedStreams(String videoId);

  Future<List<DajovTrack>> getTrendingTracks({
    SearchSourceMode preferredSource = SearchSourceMode.youtubeExplode,
  });

  void dispose();
}
