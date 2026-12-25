import 'package:flutter/foundation.dart';

enum SearchSourceMode {
  youtubeExplode(label: 'YouTube Directo'),
  pipedApi(label: 'Piped API');

  const SearchSourceMode({required this.label});
  final String label;
}

enum SearchFilterType {
  all(label: 'Todo'),
  songs(label: 'Canciones'),
  videos(label: 'Videos HD'),
  artists(label: 'Artistas');

  const SearchFilterType({required this.label});
  final String label;
}

@immutable
class ResolvedVideoCandidate {
  const ResolvedVideoCandidate({
    required this.url,
    this.isMuxed = false,
    this.qualityLabel,
  });

  final String url;
  final bool isMuxed;
  final String? qualityLabel;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ResolvedVideoCandidate &&
        other.url == url &&
        other.isMuxed == isMuxed &&
        other.qualityLabel == qualityLabel;
  }

  @override
  int get hashCode => Object.hash(url, isMuxed, qualityLabel);
}

@immutable
class ResolvedMediaStreams {
  const ResolvedMediaStreams({
    required this.videoId,
    required this.audioUrl,
    required this.expiresAt,
    this.videoUrl,
    this.isVideoMuxed = false,
    this.videoFallbacks = const <ResolvedVideoCandidate>[],
    this.audioBitrateKbps,
    this.videoQualityLabel,
    this.httpHeaders = const <String, String>{},
  });

  final String videoId;
  final String audioUrl;
  final String? videoUrl;
  final bool isVideoMuxed;
  final List<ResolvedVideoCandidate> videoFallbacks;
  final int? audioBitrateKbps;
  final String? videoQualityLabel;
  final Map<String, String> httpHeaders;
  final DateTime expiresAt;

  bool get hasVideoStream => videoUrl != null && videoUrl!.isNotEmpty;

  /// Lista ordenada y sin duplicados de candidatos de video (primario 720p H.264
  /// seguido de respaldos ligeros 480p / 360p / muxed MP4) para que el motor
  /// nativo jamás se quede sin video si un perfil o resolución específica falla.
  List<ResolvedVideoCandidate> get allVideoCandidates {
    final List<ResolvedVideoCandidate> out = <ResolvedVideoCandidate>[];
    final Set<String> seen = <String>{};
    if (videoUrl != null && videoUrl!.isNotEmpty && seen.add(videoUrl!)) {
      out.add(
        ResolvedVideoCandidate(
          url: videoUrl!,
          isMuxed: isVideoMuxed,
          qualityLabel: videoQualityLabel,
        ),
      );
    }
    for (final ResolvedVideoCandidate candidate in videoFallbacks) {
      if (candidate.url.isNotEmpty && seen.add(candidate.url)) {
        out.add(candidate);
      }
    }
    return out;
  }

  bool get isExpired => DateTime.now().isAfter(expiresAt);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ResolvedMediaStreams &&
        other.videoId == videoId &&
        other.audioUrl == audioUrl &&
        other.videoUrl == videoUrl &&
        other.isVideoMuxed == isVideoMuxed &&
        listEquals(other.videoFallbacks, videoFallbacks) &&
        other.audioBitrateKbps == audioBitrateKbps &&
        other.videoQualityLabel == videoQualityLabel &&
        mapEquals(other.httpHeaders, httpHeaders) &&
        other.expiresAt == expiresAt;
  }

  @override
  int get hashCode => Object.hash(
        videoId,
        audioUrl,
        videoUrl,
        isVideoMuxed,
        Object.hashAll(videoFallbacks),
        audioBitrateKbps,
        videoQualityLabel,
        Object.hashAllUnordered(httpHeaders.entries),
        expiresAt,
      );
}
