import 'package:flutter/foundation.dart';

@immutable
class DajovTrack {
  const DajovTrack({
    required this.id,
    required this.title,
    required this.artist,
    required this.album,
    required this.duration,
    this.genre = 'Pop',
    this.videoId,
    this.artworkUrl,
    this.directAudioUrl,
    this.directVideoUrl,
    this.hasOfficialVideo = false,
    this.dominantColorValue = 0xFF160C07,
    this.accentColorValue = 0xFFFF5E00,
    this.hasDedication = false,
    this.dedicationPreview,
  });

  final String id;
  final String title;
  final String artist;
  final String album;
  final Duration duration;
  final String genre;
  final String? videoId;
  final String? artworkUrl;
  final String? directAudioUrl;
  final String? directVideoUrl;
  final bool hasOfficialVideo;
  final int dominantColorValue;
  final int accentColorValue;
  final bool hasDedication;
  final String? dedicationPreview;

  bool get isStreamable =>
      (videoId != null && videoId!.isNotEmpty) ||
      (directAudioUrl != null && directAudioUrl!.isNotEmpty);

  DajovTrack copyWith({
    String? id,
    String? title,
    String? artist,
    String? album,
    Duration? duration,
    String? genre,
    String? videoId,
    String? artworkUrl,
    String? directAudioUrl,
    String? directVideoUrl,
    bool? hasOfficialVideo,
    int? dominantColorValue,
    int? accentColorValue,
    bool? hasDedication,
    String? dedicationPreview,
  }) {
    return DajovTrack(
      id: id ?? this.id,
      title: title ?? this.title,
      artist: artist ?? this.artist,
      album: album ?? this.album,
      duration: duration ?? this.duration,
      genre: genre ?? this.genre,
      videoId: videoId ?? this.videoId,
      artworkUrl: artworkUrl ?? this.artworkUrl,
      directAudioUrl: directAudioUrl ?? this.directAudioUrl,
      directVideoUrl: directVideoUrl ?? this.directVideoUrl,
      hasOfficialVideo: hasOfficialVideo ?? this.hasOfficialVideo,
      dominantColorValue: dominantColorValue ?? this.dominantColorValue,
      accentColorValue: accentColorValue ?? this.accentColorValue,
      hasDedication: hasDedication ?? this.hasDedication,
      dedicationPreview: dedicationPreview ?? this.dedicationPreview,
    );
  }

  Map<String, Object?> toJson() {
    return <String, Object?>{
      'id': id,
      'title': title,
      'artist': artist,
      'album': album,
      'genre': genre,
      'durationMs': duration.inMilliseconds,
      'videoId': videoId,
      'artworkUrl': artworkUrl,
      'directAudioUrl': directAudioUrl,
      'directVideoUrl': directVideoUrl,
      'hasOfficialVideo': hasOfficialVideo,
      'dominantColorValue': dominantColorValue,
      'accentColorValue': accentColorValue,
      'hasDedication': hasDedication,
      'dedicationPreview': dedicationPreview,
    };
  }

  factory DajovTrack.fromJson(Map<String, dynamic> json) {
    return DajovTrack(
      id: (json['id'] as String?) ?? 'track',
      title: (json['title'] as String?) ?? 'Sin título',
      artist: (json['artist'] as String?) ?? 'Artista',
      album: (json['album'] as String?) ?? 'Dajov',
      genre: (json['genre'] as String?) ?? 'Pop',
      duration: Duration(
        milliseconds: (json['durationMs'] as num?)?.toInt() ?? 0,
      ),
      videoId: json['videoId'] as String?,
      artworkUrl: json['artworkUrl'] as String?,
      directAudioUrl: json['directAudioUrl'] as String?,
      directVideoUrl: json['directVideoUrl'] as String?,
      hasOfficialVideo: (json['hasOfficialVideo'] as bool?) ?? false,
      dominantColorValue:
          (json['dominantColorValue'] as num?)?.toInt() ?? 0xFF160C07,
      accentColorValue:
          (json['accentColorValue'] as num?)?.toInt() ?? 0xFFFF5E00,
      hasDedication: (json['hasDedication'] as bool?) ?? false,
      dedicationPreview: json['dedicationPreview'] as String?,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is DajovTrack &&
        other.id == id &&
        other.title == title &&
        other.artist == artist &&
        other.album == album &&
        other.duration == duration &&
        other.genre == genre &&
        other.videoId == videoId &&
        other.artworkUrl == artworkUrl &&
        other.directAudioUrl == directAudioUrl &&
        other.directVideoUrl == directVideoUrl &&
        other.hasOfficialVideo == hasOfficialVideo &&
        other.dominantColorValue == dominantColorValue &&
        other.accentColorValue == accentColorValue &&
        other.hasDedication == hasDedication &&
        other.dedicationPreview == dedicationPreview;
  }

  @override
  int get hashCode => Object.hash(
        id,
        title,
        artist,
        album,
        duration,
        genre,
        videoId,
        artworkUrl,
        directAudioUrl,
        directVideoUrl,
        hasOfficialVideo,
        dominantColorValue,
        accentColorValue,
        hasDedication,
        dedicationPreview,
      );
}

abstract final class DajovFeaturedCatalog {
  /// Catálogo curado multigénero con IDs verificados en YouTube oEmbed (HD).
  static const List<DajovTrack> showcase = <DajovTrack>[
    // 0 — Pop Global
    DajovTrack(
      id: 'yt-4NRXx6U8ABQ',
      videoId: '4NRXx6U8ABQ',
      title: 'Blinding Lights',
      artist: 'The Weeknd',
      album: 'After Hours',
      genre: 'Pop',
      duration: Duration(minutes: 4, seconds: 22),
      artworkUrl: 'https://i.ytimg.com/vi/4NRXx6U8ABQ/hqdefault.jpg',
      hasOfficialVideo: true,
      dominantColorValue: 0xFF3A121D,
      accentColorValue: 0xFFFF5C7A,
    ),
    // 1 — Urbano Latino
    DajovTrack(
      id: 'yt-TmKh7lAwnBI',
      videoId: 'TmKh7lAwnBI',
      title: 'DÁKITI',
      artist: 'Bad Bunny & Jhay Cortez',
      album: 'El Último Tour del Mundo',
      genre: 'Urbano',
      duration: Duration(minutes: 3, seconds: 34),
      artworkUrl: 'https://i.ytimg.com/vi/TmKh7lAwnBI/hqdefault.jpg',
      hasOfficialVideo: true,
      dominantColorValue: 0xFF102A36,
      accentColorValue: 0xFFFF5E00,
    ),
    // 2 — Urbano Latino
    DajovTrack(
      id: 'yt-Cr8K88UcO0s',
      videoId: 'Cr8K88UcO0s',
      title: 'Tití Me Preguntó',
      artist: 'Bad Bunny',
      album: 'Un Verano Sin Ti',
      genre: 'Urbano',
      duration: Duration(minutes: 4, seconds: 4),
      artworkUrl: 'https://i.ytimg.com/vi/Cr8K88UcO0s/hqdefault.jpg',
      hasOfficialVideo: true,
      dominantColorValue: 0xFF2E2212,
      accentColorValue: 0xFFFFC857,
    ),
    // 3 — Urbano Latino
    DajovTrack(
      id: 'yt-ca48oMV59LU',
      videoId: 'ca48oMV59LU',
      title: 'PROVENZA',
      artist: 'KAROL G',
      album: 'Mañana Será Bonito',
      genre: 'Urbano',
      duration: Duration(minutes: 3, seconds: 30),
      artworkUrl: 'https://i.ytimg.com/vi/ca48oMV59LU/hqdefault.jpg',
      hasOfficialVideo: true,
      dominantColorValue: 0xFF10313A,
      accentColorValue: 0xFFFF9248,
    ),
    // 4 — Pop Global
    DajovTrack(
      id: 'yt-TUVcZfQe-Kw',
      videoId: 'TUVcZfQe-Kw',
      title: 'Levitating (feat. DaBaby)',
      artist: 'Dua Lipa',
      album: 'Future Nostalgia',
      genre: 'Pop',
      duration: Duration(minutes: 3, seconds: 50),
      artworkUrl: 'https://i.ytimg.com/vi/TUVcZfQe-Kw/hqdefault.jpg',
      hasOfficialVideo: true,
      dominantColorValue: 0xFF29173B,
      accentColorValue: 0xFFFF6B9D,
    ),
    // 5 — Rock / Indie
    DajovTrack(
      id: 'yt-bpOSxM0rNPM',
      videoId: 'bpOSxM0rNPM',
      title: 'Do I Wanna Know?',
      artist: 'Arctic Monkeys',
      album: 'AM',
      genre: 'Rock',
      duration: Duration(minutes: 4, seconds: 25),
      artworkUrl: 'https://i.ytimg.com/vi/bpOSxM0rNPM/hqdefault.jpg',
      hasOfficialVideo: true,
      dominantColorValue: 0xFF1A1F24,
      accentColorValue: 0xFFFF5E00,
    ),
    // 6 — Hip-Hop
    DajovTrack(
      id: 'yt-xpVfcZ0ZcFM',
      videoId: 'xpVfcZ0ZcFM',
      title: "God's Plan",
      artist: 'Drake',
      album: 'Scorpion',
      genre: 'Hip-Hop',
      duration: Duration(minutes: 5, seconds: 56),
      artworkUrl: 'https://i.ytimg.com/vi/xpVfcZ0ZcFM/hqdefault.jpg',
      hasOfficialVideo: true,
      dominantColorValue: 0xFF182232,
      accentColorValue: 0xFF7B8CDE,
    ),
    // 7 — Electrónica
    DajovTrack(
      id: 'yt-60ItHLz5WEA',
      videoId: '60ItHLz5WEA',
      title: 'Faded',
      artist: 'Alan Walker',
      album: 'Different World',
      genre: 'Electrónica',
      duration: Duration(minutes: 3, seconds: 32),
      artworkUrl: 'https://i.ytimg.com/vi/60ItHLz5WEA/hqdefault.jpg',
      hasOfficialVideo: true,
      dominantColorValue: 0xFF160C07,
      accentColorValue: 0xFFFF5E00,
    ),
    // 8 — Bachata / Latino
    DajovTrack(
      id: 'yt-QFs3PIZb3js',
      videoId: 'QFs3PIZb3js',
      title: 'Propuesta Indecente',
      artist: 'Romeo Santos',
      album: 'Fórmula, Vol. 2',
      genre: 'Latino',
      duration: Duration(minutes: 4, seconds: 34),
      artworkUrl: 'https://i.ytimg.com/vi/QFs3PIZb3js/hqdefault.jpg',
      hasOfficialVideo: true,
      dominantColorValue: 0xFF2C1726,
      accentColorValue: 0xFFFF6B9D,
    ),
    // 9 — Electrónica / House
    DajovTrack(
      id: 'yt-IcrbM1l_BoI',
      videoId: 'IcrbM1l_BoI',
      title: 'Wake Me Up',
      artist: 'Avicii',
      album: 'True',
      genre: 'Electrónica',
      duration: Duration(minutes: 4, seconds: 32),
      artworkUrl: 'https://i.ytimg.com/vi/IcrbM1l_BoI/hqdefault.jpg',
      hasOfficialVideo: true,
      dominantColorValue: 0xFF2B2214,
      accentColorValue: 0xFFFFC857,
    ),
    // 10 — Pop Global
    DajovTrack(
      id: 'yt-DyDfgMOUjCI',
      videoId: 'DyDfgMOUjCI',
      title: 'bad guy',
      artist: 'Billie Eilish',
      album: 'WHEN WE ALL FALL ASLEEP',
      genre: 'Pop',
      duration: Duration(minutes: 3, seconds: 26),
      artworkUrl: 'https://i.ytimg.com/vi/DyDfgMOUjCI/hqdefault.jpg',
      hasOfficialVideo: true,
      dominantColorValue: 0xFF2C260E,
      accentColorValue: 0xFFFFC857,
    ),
    // 11 — Rock / Alternativo
    DajovTrack(
      id: 'yt-RB-RcX5DS5A',
      videoId: 'RB-RcX5DS5A',
      title: 'The Scientist',
      artist: 'Coldplay',
      album: 'A Rush of Blood to the Head',
      genre: 'Rock',
      duration: Duration(minutes: 4, seconds: 26),
      artworkUrl: 'https://i.ytimg.com/vi/RB-RcX5DS5A/hqdefault.jpg',
      hasOfficialVideo: true,
      dominantColorValue: 0xFF14242F,
      accentColorValue: 0xFFFF9248,
    ),
    // 12 — Hip-Hop
    DajovTrack(
      id: 'yt-6ONRf7h3Mdk',
      videoId: '6ONRf7h3Mdk',
      title: 'SICKO MODE (ft. Drake)',
      artist: 'Travis Scott',
      album: 'ASTROWORLD',
      genre: 'Hip-Hop',
      duration: Duration(minutes: 5, seconds: 22),
      artworkUrl: 'https://i.ytimg.com/vi/6ONRf7h3Mdk/hqdefault.jpg',
      hasOfficialVideo: true,
      dominantColorValue: 0xFF2B1B30,
      accentColorValue: 0xFFFF8A5B,
    ),
    // 13 — Electrónica / Disco
    DajovTrack(
      id: 'yt-5NV6Rdv1a3I',
      videoId: '5NV6Rdv1a3I',
      title: 'Get Lucky (ft. Pharrell)',
      artist: 'Daft Punk',
      album: 'Random Access Memories',
      genre: 'Electrónica',
      duration: Duration(minutes: 4, seconds: 8),
      artworkUrl: 'https://i.ytimg.com/vi/5NV6Rdv1a3I/hqdefault.jpg',
      hasOfficialVideo: true,
      dominantColorValue: 0xFF2E1E12,
      accentColorValue: 0xFFFFC857,
    ),
    // 14 — Rock / Clásico
    DajovTrack(
      id: 'yt-fJ9rUzIMcZQ',
      videoId: 'fJ9rUzIMcZQ',
      title: 'Bohemian Rhapsody',
      artist: 'Queen',
      album: 'A Night at the Opera',
      genre: 'Clásicos',
      duration: Duration(minutes: 5, seconds: 59),
      artworkUrl: 'https://i.ytimg.com/vi/fJ9rUzIMcZQ/hqdefault.jpg',
      hasOfficialVideo: true,
      dominantColorValue: 0xFF251A2C,
      accentColorValue: 0xFF7B8CDE,
    ),
    // 15 — Urbano Latino
    DajovTrack(
      id: 'yt-p7bfOZek9t4',
      videoId: 'p7bfOZek9t4',
      title: 'Con Altura',
      artist: 'ROSALÍA & J Balvin',
      album: 'Con Altura (Single)',
      genre: 'Urbano',
      duration: Duration(minutes: 2, seconds: 54),
      artworkUrl: 'https://i.ytimg.com/vi/p7bfOZek9t4/hqdefault.jpg',
      hasOfficialVideo: true,
      dominantColorValue: 0xFF2E1522,
      accentColorValue: 0xFFFF6B9D,
    ),
    // 16 — Pop Global
    DajovTrack(
      id: 'yt-H5v3kku4y6Q',
      videoId: 'H5v3kku4y6Q',
      title: 'As It Was',
      artist: 'Harry Styles',
      album: "Harry's House",
      genre: 'Pop',
      duration: Duration(minutes: 2, seconds: 45),
      artworkUrl: 'https://i.ytimg.com/vi/H5v3kku4y6Q/hqdefault.jpg',
      hasOfficialVideo: true,
      dominantColorValue: 0xFF152A36,
      accentColorValue: 0xFFFF5E00,
    ),
    // 17 — Rock / Alternativo
    DajovTrack(
      id: 'yt-HyHNuVaZJ-k',
      videoId: 'HyHNuVaZJ-k',
      title: 'Feel Good Inc.',
      artist: 'Gorillaz',
      album: 'Demon Days',
      genre: 'Rock',
      duration: Duration(minutes: 4, seconds: 13),
      artworkUrl: 'https://i.ytimg.com/vi/HyHNuVaZJ-k/hqdefault.jpg',
      hasOfficialVideo: true,
      dominantColorValue: 0xFF1D2430,
      accentColorValue: 0xFF2CE5A7,
    ),
    // 18 — Synthwave
    DajovTrack(
      id: 'yt-MV_3Dpw-BRY',
      videoId: 'MV_3Dpw-BRY',
      title: 'Nightcall',
      artist: 'Kavinsky',
      album: 'OutRun (Drive OST)',
      genre: 'Electrónica',
      duration: Duration(minutes: 4, seconds: 18),
      artworkUrl: 'https://i.ytimg.com/vi/MV_3Dpw-BRY/hqdefault.jpg',
      hasOfficialVideo: true,
      dominantColorValue: 0xFF2A142D,
      accentColorValue: 0xFFFF5C7A,
    ),
    // 19 — Rock / Nu Metal
    DajovTrack(
      id: 'yt-eVTXPUF4Oz4',
      videoId: 'eVTXPUF4Oz4',
      title: 'In The End',
      artist: 'Linkin Park',
      album: 'Hybrid Theory',
      genre: 'Rock',
      duration: Duration(minutes: 3, seconds: 38),
      artworkUrl: 'https://i.ytimg.com/vi/eVTXPUF4Oz4/hqdefault.jpg',
      hasOfficialVideo: true,
      dominantColorValue: 0xFF1E2228,
      accentColorValue: 0xFFFF9248,
    ),
    // 20 — Hip-Hop / Pop
    DajovTrack(
      id: 'yt-UceaB4D0jpo',
      videoId: 'UceaB4D0jpo',
      title: 'rockstar (ft. 21 Savage)',
      artist: 'Post Malone',
      album: 'beerbongs & bentleys',
      genre: 'Hip-Hop',
      duration: Duration(minutes: 4, seconds: 2),
      artworkUrl: 'https://i.ytimg.com/vi/UceaB4D0jpo/hqdefault.jpg',
      hasOfficialVideo: true,
      dominantColorValue: 0xFF2A1318,
      accentColorValue: 0xFFFF5C7A,
    ),
    // 21 — Latino
    DajovTrack(
      id: 'yt-kJQP7kiw5Fk',
      videoId: 'kJQP7kiw5Fk',
      title: 'Despacito (ft. Daddy Yankee)',
      artist: 'Luis Fonsi',
      album: 'Vida',
      genre: 'Latino',
      duration: Duration(minutes: 4, seconds: 41),
      artworkUrl: 'https://i.ytimg.com/vi/kJQP7kiw5Fk/hqdefault.jpg',
      hasOfficialVideo: true,
      dominantColorValue: 0xFF132D30,
      accentColorValue: 0xFF2CE5A7,
    ),
    // 22 — Pop / Funk
    DajovTrack(
      id: 'yt-OPf0YbXqDm0',
      videoId: 'OPf0YbXqDm0',
      title: 'Uptown Funk (ft. Bruno Mars)',
      artist: 'Mark Ronson',
      album: 'Uptown Special',
      genre: 'Pop',
      duration: Duration(minutes: 4, seconds: 30),
      artworkUrl: 'https://i.ytimg.com/vi/OPf0YbXqDm0/hqdefault.jpg',
      hasOfficialVideo: true,
      dominantColorValue: 0xFF2E1E2B,
      accentColorValue: 0xFFFFC857,
    ),
    // 23 — Rock / Arena
    DajovTrack(
      id: 'yt-7wtfhZwyrcc',
      videoId: '7wtfhZwyrcc',
      title: 'Believer',
      artist: 'Imagine Dragons',
      album: 'Evolve',
      genre: 'Rock',
      duration: Duration(minutes: 3, seconds: 36),
      artworkUrl: 'https://i.ytimg.com/vi/7wtfhZwyrcc/hqdefault.jpg',
      hasOfficialVideo: true,
      dominantColorValue: 0xFF162733,
      accentColorValue: 0xFFFF5E00,
    ),
    // 24 — Clásicos Rock
    DajovTrack(
      id: 'yt-1w7OgIMMRc4',
      videoId: '1w7OgIMMRc4',
      title: "Sweet Child O' Mine",
      artist: "Guns N' Roses",
      album: 'Appetite for Destruction',
      genre: 'Clásicos',
      duration: Duration(minutes: 5, seconds: 3),
      artworkUrl: 'https://i.ytimg.com/vi/1w7OgIMMRc4/hqdefault.jpg',
      hasOfficialVideo: true,
      dominantColorValue: 0xFF2A1C16,
      accentColorValue: 0xFFFF8A5B,
    ),
    // 25 — Electrónica / NCS
    DajovTrack(
      id: 'yt-n8X9_MgEdCg',
      videoId: 'n8X9_MgEdCg',
      title: 'Unity',
      artist: 'TheFatRat',
      album: 'Electronic Archive',
      genre: 'Electrónica',
      duration: Duration(minutes: 4, seconds: 9),
      artworkUrl: 'https://i.ytimg.com/vi/n8X9_MgEdCg/hqdefault.jpg',
      hasOfficialVideo: true,
      dominantColorValue: 0xFF0E2C27,
      accentColorValue: 0xFFFF5E00,
    ),
    // 26 — Latino Pop
    DajovTrack(
      id: 'yt-pRpeEdMmmQ0',
      videoId: 'pRpeEdMmmQ0',
      title: 'Waka Waka',
      artist: 'Shakira',
      album: 'Sale el Sol',
      genre: 'Latino',
      duration: Duration(minutes: 3, seconds: 30),
      artworkUrl: 'https://i.ytimg.com/vi/pRpeEdMmmQ0/hqdefault.jpg',
      hasOfficialVideo: true,
      dominantColorValue: 0xFF1A2E20,
      accentColorValue: 0xFF42E2B8,
    ),
    // 27 — Hip-Hop / Soundtrack
    DajovTrack(
      id: 'yt-RgKAFK5djSk',
      videoId: 'RgKAFK5djSk',
      title: 'See You Again (ft. Charlie Puth)',
      artist: 'Wiz Khalifa',
      album: 'Furious 7 Soundtrack',
      genre: 'Hip-Hop',
      duration: Duration(minutes: 3, seconds: 57),
      artworkUrl: 'https://i.ytimg.com/vi/RgKAFK5djSk/hqdefault.jpg',
      hasOfficialVideo: true,
      dominantColorValue: 0xFF152536,
      accentColorValue: 0xFFFF9248,
    ),
  ];

  static const List<String> genres = <String>[
    'Urbano',
    'Pop',
    'Rock',
    'Electrónica',
    'Hip-Hop',
    'Latino',
    'Clásicos',
  ];
}
