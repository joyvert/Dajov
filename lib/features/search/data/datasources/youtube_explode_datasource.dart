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

    final List<VideoOnlyStreamInfo> orderedVideos = _rankCompatibleVideoStreams(
      manifest.videoOnly.toList(growable: false),
    );

    String? videoUrl;
    String? videoQualityLabel;
    bool isVideoMuxed = false;
    final List<ResolvedVideoCandidate> videoFallbacks =
        <ResolvedVideoCandidate>[];

    if (orderedVideos.isNotEmpty) {
      final VideoOnlyStreamInfo bestHdVideo = orderedVideos.first;
      videoUrl = bestHdVideo.url.toString();
      videoQualityLabel = bestHdVideo.qualityLabel;
      isVideoMuxed = false;

      final Set<int> seenHeights = <int>{bestHdVideo.videoResolution.height};
      for (final VideoOnlyStreamInfo alt in orderedVideos.skip(1)) {
        if (alt.videoResolution.height > 720) continue;
        if (!seenHeights.add(alt.videoResolution.height)) continue;
        videoFallbacks.add(
          ResolvedVideoCandidate(
            url: alt.url.toString(),
            isMuxed: false,
            qualityLabel: alt.qualityLabel,
          ),
        );
        if (videoFallbacks.length >= 2) break;
      }
      if (muxedStreams.isNotEmpty) {
        final MuxedStreamInfo fallbackMuxed = muxedStreams.withHighestBitrate();
        videoFallbacks.add(
          ResolvedVideoCandidate(
            url: fallbackMuxed.url.toString(),
            isMuxed: true,
            qualityLabel: fallbackMuxed.qualityLabel,
          ),
        );
      }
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
      videoFallbacks: List<ResolvedVideoCandidate>.unmodifiable(videoFallbacks),
      audioBitrateKbps: audioKbps,
      videoQualityLabel: videoQualityLabel,
      expiresAt: DateTime.now().add(const Duration(minutes: 45)),
    );
  }

  List<VideoOnlyStreamInfo> _rankCompatibleVideoStreams(
    List<VideoOnlyStreamInfo> streams,
  ) {
    if (streams.isEmpty) return const <VideoOnlyStreamInfo>[];

    final List<VideoOnlyStreamInfo> hdCandidates = streams
        .where(
          (VideoOnlyStreamInfo s) =>
              s.videoResolution.height >= 240 &&
              s.videoResolution.height <= 1080,
        )
        .toList();

    final List<VideoOnlyStreamInfo> pool =
        hdCandidates.isNotEmpty ? hdCandidates : List<VideoOnlyStreamInfo>.from(streams);

    pool.sort((VideoOnlyStreamInfo a, VideoOnlyStreamInfo b) {
      final String aCodec = a.videoCodec.toLowerCase();
      final String bCodec = b.videoCodec.toLowerCase();
      final int aNotAv1 = aCodec.contains('av01') ? 0 : 1;
      final int bNotAv1 = bCodec.contains('av01') ? 0 : 1;
      if (aNotAv1 != bNotAv1) return bNotAv1.compareTo(aNotAv1);

      final int aAvc = aCodec.contains('avc1') ? 1 : 0;
      final int bAvc = bCodec.contains('avc1') ? 1 : 0;
      if (aAvc != bAvc) return bAvc.compareTo(aAvc);

      final int aH = a.videoResolution.height;
      final int bH = b.videoResolution.height;
      final int aSweet = (aH >= 360 && aH <= 720) ? 1 : 0;
      final int bSweet = (bH >= 360 && bH <= 720) ? 1 : 0;
      if (aSweet != bSweet) return bSweet.compareTo(aSweet);

      final int heightDiff = bH.compareTo(aH);
      if (heightDiff != 0) return heightDiff;

      final int aMp4 = a.container == StreamContainer.mp4 ? 1 : 0;
      final int bMp4 = b.container == StreamContainer.mp4 ? 1 : 0;
      if (aMp4 != bMp4) return bMp4.compareTo(aMp4);

      return b.bitrate.bitsPerSecond.compareTo(a.bitrate.bitsPerSecond);
    });

    return pool;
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
