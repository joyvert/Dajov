import 'package:dajov/features/player/domain/entities/dajov_track.dart';
import 'package:flutter/foundation.dart';

enum AlbumCategory { mix, recommended, userAlbum }

@immutable
class DajovAlbum {
  const DajovAlbum({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.category,
    required this.tracks,
    this.genre = 'Todos',
    this.description = '',
    this.coverUrl,
    this.accentColorValue = 0xFF28DAFA,
    this.dominantColorValue = 0xFF132B2E,
    this.badgeLabel,
    this.createdAtMillis = 0,
  });

  final String id;
  final String title;
  final String subtitle;
  final String genre;
  final String description;
  final AlbumCategory category;
  final List<DajovTrack> tracks;
  final String? coverUrl;
  final int accentColorValue;
  final int dominantColorValue;
  final String? badgeLabel;
  final int createdAtMillis;

  bool get isUserCreated => category == AlbumCategory.userAlbum;

  /// `true` cuando la portada es una imagen subida por el usuario (data URI).
  bool get hasCustomCoverImage =>
      coverUrl != null && coverUrl!.startsWith('data:image');

  String? get effectiveCoverUrl {
    if (coverUrl != null && coverUrl!.isNotEmpty) return coverUrl;
    for (final DajovTrack track in tracks) {
      if (track.artworkUrl != null && track.artworkUrl!.isNotEmpty) {
        return track.artworkUrl;
      }
    }
    return null;
  }

  DajovAlbum copyWith({
    String? id,
    String? title,
    String? subtitle,
    String? genre,
    String? description,
    AlbumCategory? category,
    List<DajovTrack>? tracks,
    String? coverUrl,
    int? accentColorValue,
    int? dominantColorValue,
    String? badgeLabel,
    int? createdAtMillis,
  }) {
    return DajovAlbum(
      id: id ?? this.id,
      title: title ?? this.title,
      subtitle: subtitle ?? this.subtitle,
      genre: genre ?? this.genre,
      description: description ?? this.description,
      category: category ?? this.category,
      tracks: tracks ?? this.tracks,
      coverUrl: coverUrl ?? this.coverUrl,
      accentColorValue: accentColorValue ?? this.accentColorValue,
      dominantColorValue: dominantColorValue ?? this.dominantColorValue,
      badgeLabel: badgeLabel ?? this.badgeLabel,
      createdAtMillis: createdAtMillis ?? this.createdAtMillis,
    );
  }

  Map<String, Object?> toJson() {
    return <String, Object?>{
      'id': id,
      'title': title,
      'subtitle': subtitle,
      'genre': genre,
      'description': description,
      'category': category.name,
      'coverUrl': coverUrl,
      'accentColorValue': accentColorValue,
      'dominantColorValue': dominantColorValue,
      'badgeLabel': badgeLabel,
      'createdAtMillis': createdAtMillis,
      'tracks': tracks.map(_trackToJson).toList(growable: false),
    };
  }

  factory DajovAlbum.fromJson(Map<String, dynamic> json) {
    final String categoryName =
        (json['category'] as String?) ?? AlbumCategory.userAlbum.name;
    final AlbumCategory resolvedCategory = AlbumCategory.values.firstWhere(
      (AlbumCategory c) => c.name == categoryName,
      orElse: () => AlbumCategory.userAlbum,
    );

    final List<DajovTrack> parsedTracks = <DajovTrack>[];
    final Object? rawTracks = json['tracks'];
    if (rawTracks is List<dynamic>) {
      for (final dynamic item in rawTracks) {
        if (item is Map<String, dynamic>) {
          parsedTracks.add(_trackFromJson(item));
        }
      }
    }

    return DajovAlbum(
      id: (json['id'] as String?) ?? 'album-unknown',
      title: (json['title'] as String?) ?? 'Álbum sin título',
      subtitle: (json['subtitle'] as String?) ?? 'Álbum personal',
      genre: (json['genre'] as String?) ?? 'Personal',
      description: (json['description'] as String?) ?? '',
      category: resolvedCategory,
      tracks: parsedTracks,
      coverUrl: json['coverUrl'] as String?,
      accentColorValue:
          (json['accentColorValue'] as num?)?.toInt() ?? 0xFF28DAFA,
      dominantColorValue:
          (json['dominantColorValue'] as num?)?.toInt() ?? 0xFF132B2E,
      badgeLabel: json['badgeLabel'] as String?,
      createdAtMillis: (json['createdAtMillis'] as num?)?.toInt() ?? 0,
    );
  }

  static Map<String, Object?> _trackToJson(DajovTrack track) {
    return <String, Object?>{
      'id': track.id,
      'title': track.title,
      'artist': track.artist,
      'album': track.album,
      'genre': track.genre,
      'durationMs': track.duration.inMilliseconds,
      'videoId': track.videoId,
      'artworkUrl': track.artworkUrl,
      'directAudioUrl': track.directAudioUrl,
      'directVideoUrl': track.directVideoUrl,
      'hasOfficialVideo': track.hasOfficialVideo,
      'dominantColorValue': track.dominantColorValue,
      'accentColorValue': track.accentColorValue,
      'hasDedication': track.hasDedication,
      'dedicationPreview': track.dedicationPreview,
    };
  }

  static DajovTrack _trackFromJson(Map<String, dynamic> json) {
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
          (json['dominantColorValue'] as num?)?.toInt() ?? 0xFF132B2E,
      accentColorValue:
          (json['accentColorValue'] as num?)?.toInt() ?? 0xFF28DAFA,
      hasDedication: (json['hasDedication'] as bool?) ?? false,
      dedicationPreview: json['dedicationPreview'] as String?,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is DajovAlbum &&
        other.id == id &&
        other.title == title &&
        other.subtitle == subtitle &&
        other.genre == genre &&
        other.description == description &&
        other.category == category &&
        listEquals(other.tracks, tracks) &&
        other.coverUrl == coverUrl &&
        other.accentColorValue == accentColorValue &&
        other.dominantColorValue == dominantColorValue &&
        other.badgeLabel == badgeLabel &&
        other.createdAtMillis == createdAtMillis;
  }

  @override
  int get hashCode => Object.hash(
        id,
        title,
        subtitle,
        genre,
        description,
        category,
        Object.hashAll(tracks),
        coverUrl,
        accentColorValue,
        dominantColorValue,
        badgeLabel,
        createdAtMillis,
      );
}

abstract final class DajovCuratedAlbums {
  static List<DajovTrack> get _t => DajovFeaturedCatalog.showcase;

  /// 8 Mixes multigénero para llenar pantallas anchas y ultrawide sin vacíos.
  static final List<DajovAlbum> dailyMixes = <DajovAlbum>[
    DajovAlbum(
      id: 'mix-urbano',
      title: 'Mix Urbano Latino',
      subtitle: 'Bad Bunny, KAROL G, ROSALÍA y más',
      genre: 'Urbano',
      description: 'Los mayores éxitos del reggaetón y la escena urbana.',
      category: AlbumCategory.mix,
      badgeLabel: 'Mix Urbano',
      accentColorValue: 0xFF28DAFA,
      dominantColorValue: 0xFF102A36,
      tracks: <DajovTrack>[_t[1], _t[2], _t[3], _t[15], _t[21]],
    ),
    DajovAlbum(
      id: 'mix-pop',
      title: 'Mix Pop Global',
      subtitle: 'The Weeknd, Dua Lipa, Billie Eilish, Harry Styles',
      genre: 'Pop',
      description: 'Pop internacional en alta definición y videoclips 4K.',
      category: AlbumCategory.mix,
      badgeLabel: 'Mix Pop',
      accentColorValue: 0xFFFF6B9D,
      dominantColorValue: 0xFF331428,
      tracks: <DajovTrack>[_t[0], _t[4], _t[10], _t[16], _t[22]],
    ),
    DajovAlbum(
      id: 'mix-rock',
      title: 'Mix Rock & Indie',
      subtitle: 'Arctic Monkeys, Coldplay, Gorillaz, Linkin Park',
      genre: 'Rock',
      description: 'Guitarras icónicas, rock alternativo e indie británico.',
      category: AlbumCategory.mix,
      badgeLabel: 'Mix Rock',
      accentColorValue: 0xFFFFC857,
      dominantColorValue: 0xFF292212,
      tracks: <DajovTrack>[_t[5], _t[11], _t[17], _t[19], _t[23]],
    ),
    DajovAlbum(
      id: 'mix-electronica',
      title: 'Mix Electrónica & House',
      subtitle: 'Avicii, Alan Walker, Daft Punk, TheFatRat',
      genre: 'Electrónica',
      description: 'Energía electrónica, progressive house y synthwave.',
      category: AlbumCategory.mix,
      badgeLabel: 'Mix Electrónica',
      accentColorValue: 0xFF2CE5A7,
      dominantColorValue: 0xFF0E2C26,
      tracks: <DajovTrack>[_t[7], _t[9], _t[13], _t[18], _t[25]],
    ),
    DajovAlbum(
      id: 'mix-hiphop',
      title: 'Mix Hip-Hop & Trap',
      subtitle: 'Drake, Travis Scott, Post Malone, Wiz Khalifa',
      genre: 'Hip-Hop',
      description: 'Beats profundos y clásicos modernos del rap y R&B.',
      category: AlbumCategory.mix,
      badgeLabel: 'Mix Hip-Hop',
      accentColorValue: 0xFF7B8CDE,
      dominantColorValue: 0xFF1A1F38,
      tracks: <DajovTrack>[_t[6], _t[12], _t[20], _t[27]],
    ),
    DajovAlbum(
      id: 'mix-bachata-latino',
      title: 'Mix Latinos & Bachata',
      subtitle: 'Romeo Santos, Shakira, Luis Fonsi, KAROL G',
      genre: 'Latino',
      description: 'Bachata, pop latino y ritmos tropicales para bailar.',
      category: AlbumCategory.mix,
      badgeLabel: 'Mix Latino',
      accentColorValue: 0xFF42E2B8,
      dominantColorValue: 0xFF132E28,
      tracks: <DajovTrack>[_t[8], _t[21], _t[26], _t[3]],
    ),
    DajovAlbum(
      id: 'mix-clasicos',
      title: 'Mix Clásicos Inmortales',
      subtitle: "Queen, Guns N' Roses, Linkin Park, Coldplay",
      genre: 'Clásicos',
      description: 'Himnos legendarios remasterizados en audio y video.',
      category: AlbumCategory.mix,
      badgeLabel: 'Mix Clásicos',
      accentColorValue: 0xFFFF8A5B,
      dominantColorValue: 0xFF2D1B14,
      tracks: <DajovTrack>[_t[14], _t[24], _t[19], _t[11]],
    ),
    DajovAlbum(
      id: 'mix-nocturno',
      title: 'Mix Nocturno & Synth',
      subtitle: 'Kavinsky, The Weeknd, Arctic Monkeys, Daft Punk',
      genre: 'Electrónica',
      description: 'Atmósferas nocturnas en neón para concentrarte o viajar.',
      category: AlbumCategory.mix,
      badgeLabel: 'Mix Nocturno',
      accentColorValue: 0xFF63E7FF,
      dominantColorValue: 0xFF132B2E,
      tracks: <DajovTrack>[_t[18], _t[0], _t[5], _t[13]],
    ),
  ];

  /// 8 Álbumes recomendados de distintos géneros.
  static final List<DajovAlbum> recommendedAlbums = <DajovAlbum>[
    DajovAlbum(
      id: 'rec-after-hours',
      title: 'After Hours • Deluxe',
      subtitle: 'Álbum • The Weeknd',
      genre: 'Pop',
      description: 'Synth-pop cinematográfico con ambiente nocturno.',
      category: AlbumCategory.recommended,
      accentColorValue: 0xFFFF5C7A,
      dominantColorValue: 0xFF3A121D,
      tracks: <DajovTrack>[_t[0], _t[18], _t[4]],
    ),
    DajovAlbum(
      id: 'rec-verano-sin-ti',
      title: 'Un Verano Sin Ti • Hits',
      subtitle: 'Álbum • Bad Bunny & Urbano',
      genre: 'Urbano',
      description: 'Sonido caribeño, reggaetón y ritmo urbano moderno.',
      category: AlbumCategory.recommended,
      accentColorValue: 0xFFFFC857,
      dominantColorValue: 0xFF2E2212,
      tracks: <DajovTrack>[_t[2], _t[1], _t[3], _t[15]],
    ),
    DajovAlbum(
      id: 'rec-am-arctic',
      title: 'AM • Nocturne Rock',
      subtitle: 'Álbum • Arctic Monkeys',
      genre: 'Rock',
      description: 'Riffs hipnóticos y rock indie contemporáneo.',
      category: AlbumCategory.recommended,
      accentColorValue: 0xFF28DAFA,
      dominantColorValue: 0xFF1A1F24,
      tracks: <DajovTrack>[_t[5], _t[17], _t[11], _t[23]],
    ),
    DajovAlbum(
      id: 'rec-scorpion-trap',
      title: 'Scorpion & Astroworld',
      subtitle: 'Selección • Drake & Travis Scott',
      genre: 'Hip-Hop',
      description: 'Lo mejor del hip-hop global y R&B atmosférico.',
      category: AlbumCategory.recommended,
      accentColorValue: 0xFF7B8CDE,
      dominantColorValue: 0xFF182232,
      tracks: <DajovTrack>[_t[6], _t[12], _t[20], _t[27]],
    ),
    DajovAlbum(
      id: 'rec-ram-electronic',
      title: 'Random Access & EDM',
      subtitle: 'Álbum • Daft Punk & Avicii',
      genre: 'Electrónica',
      description: 'Electrónica melódica, disco futurista y house.',
      category: AlbumCategory.recommended,
      accentColorValue: 0xFF2CE5A7,
      dominantColorValue: 0xFF132B2E,
      tracks: <DajovTrack>[_t[13], _t[9], _t[7], _t[25]],
    ),
    DajovAlbum(
      id: 'rec-formula-bachata',
      title: 'Fórmula Vol. 2 • Latino',
      subtitle: 'Álbum • Romeo Santos & Shakira',
      genre: 'Latino',
      description: 'Bachata moderna y clásicos latinos inolvidables.',
      category: AlbumCategory.recommended,
      accentColorValue: 0xFFFF6B9D,
      dominantColorValue: 0xFF2C1726,
      tracks: <DajovTrack>[_t[8], _t[26], _t[21]],
    ),
    DajovAlbum(
      id: 'rec-rock-legends',
      title: 'Legends of Rock HD',
      subtitle: "Colección • Queen & Guns N' Roses",
      genre: 'Clásicos',
      description: 'Obras maestras del rock clásico y alternativo.',
      category: AlbumCategory.recommended,
      accentColorValue: 0xFFFF8A5B,
      dominantColorValue: 0xFF2A1C16,
      tracks: <DajovTrack>[_t[14], _t[24], _t[19]],
    ),
    DajovAlbum(
      id: 'rec-future-nostalgia',
      title: 'Future Nostalgia & Hits',
      subtitle: 'Álbum • Dua Lipa & Harry Styles',
      genre: 'Pop',
      description: 'Pop fresco, dance-pop y funk vibrante.',
      category: AlbumCategory.recommended,
      accentColorValue: 0xFF63E7FF,
      dominantColorValue: 0xFF241738,
      tracks: <DajovTrack>[_t[4], _t[16], _t[10], _t[22]],
    ),
  ];
}
