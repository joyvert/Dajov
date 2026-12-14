import 'package:dajov/features/player/domain/entities/dajov_track.dart';
import 'package:dajov/features/search/domain/entities/search_models.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart';

class YoutubeExplodeDatasource {
  YoutubeExplodeDatasource({YoutubeExplode? client})
      : _yt = client ?? YoutubeExplode();

  final YoutubeExplode _yt;

  Future<List<DajovTrack>> search(
    String query, {
    SearchFilterType filter = SearchFilterType.all,
    int limit = 20,
  }) async {
    final String effectiveQuery = _decorateQuery(query, filter);
    final VideoSearchList searchList = await _yt.search.search(effectiveQuery);

    final List<DajovTrack> results = <DajovTrack>[];
    for (final Video video in searchList) {
      if (video.isLive) continue;
      final Duration duration = video.duration ?? Duration.zero;
      if (duration.inSeconds < 25) continue;

      results.add(_mapVideoToTrack(video, filter: filter));
      if (results.length >= limit) break;
    }
    return results;
  }

  Future<List<String>> getSuggestions(String query) async {
    final String trimmed = query.trim();
    if (trimmed.isEmpty) return const <String>[];
    final List<String> suggestions =
        await _yt.search.getQuerySuggestions(trimmed);
    return suggestions.take(8).toList(growable: false);
  }

  Future<ResolvedMediaStreams> resolveStreams(String videoId) async {
    final StreamManifest manifest = await _yt.videos.streams.getManifest(
      videoId,
    );

    final List<AudioOnlyStreamInfo> audioStreams =
        manifest.audioOnly.toList(growable: false);
    final List<MuxedStreamInfo> muxedStreams =
        manifest.muxed.toList(growable: false);

    if (audioStreams.isEmpty && muxedStreams.isEmpty) {
      throw StateError(
        'No se encontraron flujos de audio disponibles para $videoId.',
      );
    }

    final StreamInfo chosenAudio = audioStreams.isNotEmpty
        ? audioStreams.withHighestBitrate()
        : muxedStreams.withHighestBitrate();

    final int audioKbps = (chosenAudio.bitrate.bitsPerSecond / 1000).round();

    // Seleccionar stream de video HD (prioridad <= 1080p en MP4/WebM)
    final VideoOnlyStreamInfo? bestHdVideo = _pickBestHdVideoStream(
      manifest.videoOnly.toList(growable: false),
    );

    String? videoUrl;
    String? videoQualityLabel;
    bool isVideoMuxed = false;

    if (bestHdVideo != null) {
      videoUrl = bestHdVideo.url.toString();
      videoQualityLabel = bestHdVideo.qualityLabel;
      isVideoMuxed = false;
    } else if (muxedStreams.isNotEmpty) {
      final MuxedStreamInfo fallbackMuxed = muxedStreams.withHighestBitrate();
      videoUrl = fallbackMuxed.url.toString();
      videoQualityLabel = fallbackMuxed.qualityLabel;
      isVideoMuxed = true;
    }

    return ResolvedMediaStreams(
      videoId: videoId,
      audioUrl: chosenAudio.url.toString(),
      videoUrl: videoUrl,
      isVideoMuxed: isVideoMuxed,
      audioBitrateKbps: audioKbps,
      videoQualityLabel: videoQualityLabel,
      expiresAt: DateTime.now().add(const Duration(minutes: 45)),
    );
  }

  VideoOnlyStreamInfo? _pickBestHdVideoStream(
    List<VideoOnlyStreamInfo> streams,
  ) {
    if (streams.isEmpty) return null;

    final List<VideoOnlyStreamInfo> hdCandidates = streams
        .where(
          (VideoOnlyStreamInfo s) => s.videoResolution.height <= 1080,
        )
        .toList();

    final List<VideoOnlyStreamInfo> pool =
        hdCandidates.isNotEmpty ? hdCandidates : streams;

    pool.sort((VideoOnlyStreamInfo a, VideoOnlyStreamInfo b) {
      final int heightDiff =
          b.videoResolution.height.compareTo(a.videoResolution.height);
      if (heightDiff != 0) return heightDiff;

      // Preferir MP4 para mejor decodificación por hardware en Windows/Android/iOS.
      final int aMp4 = a.container == StreamContainer.mp4 ? 1 : 0;
      final int bMp4 = b.container == StreamContainer.mp4 ? 1 : 0;
      if (aMp4 != bMp4) return bMp4.compareTo(aMp4);

      return b.bitrate.bitsPerSecond.compareTo(a.bitrate.bitsPerSecond);
    });

    return pool.first;
  }

  String _decorateQuery(String rawQuery, SearchFilterType filter) {
    final String clean = rawQuery.trim();
    return switch (filter) {
      SearchFilterType.all => clean,
      SearchFilterType.songs => '$clean official audio',
      SearchFilterType.videos => '$clean official music video',
      SearchFilterType.artists => '$clean top songs',
    };
  }

  DajovTrack _mapVideoToTrack(
    Video video, {
    required SearchFilterType filter,
  }) {
    final String videoId = video.id.value;
    final String cleanArtist = video.author
        .replaceAll(RegExp(r'\s*-\s*Topic$', caseSensitive: false), '')
        .trim();

    return DajovTrack(
      id: 'yt-$videoId',
      videoId: videoId,
      title: video.title.trim(),
      artist: cleanArtist.isEmpty ? 'Artista desconocido' : cleanArtist,
      album: filter == SearchFilterType.videos
          ? 'Videoclip Oficial HD'
          : 'YouTube Music HD',
      duration: video.duration ?? Duration.zero,
      artworkUrl: video.thumbnails.highResUrl,
      hasOfficialVideo: true,
    );
  }

  void dispose() {
    _yt.close();
  }
}
