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
class ResolvedMediaStreams {
  const ResolvedMediaStreams({
    required this.videoId,
    required this.audioUrl,
    required this.expiresAt,
    this.videoUrl,
    this.isVideoMuxed = false,
    this.audioBitrateKbps,
    this.videoQualityLabel,
    this.httpHeaders = const <String, String>{},
  });

  final String videoId;
  final String audioUrl;
  final String? videoUrl;
  final bool isVideoMuxed;
  final int? audioBitrateKbps;
  final String? videoQualityLabel;
  final Map<String, String> httpHeaders;
  final DateTime expiresAt;

  bool get hasVideoStream => videoUrl != null && videoUrl!.isNotEmpty;

  bool get isExpired => DateTime.now().isAfter(expiresAt);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ResolvedMediaStreams &&
        other.videoId == videoId &&
        other.audioUrl == audioUrl &&
        other.videoUrl == videoUrl &&
        other.isVideoMuxed == isVideoMuxed &&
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
        audioBitrateKbps,
        videoQualityLabel,
        Object.hashAllUnordered(httpHeaders.entries),
        expiresAt,
      );
}
