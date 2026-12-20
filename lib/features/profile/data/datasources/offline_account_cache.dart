import 'dart:convert';

import 'package:dajov/features/library/domain/entities/dajov_album.dart';
import 'package:dajov/features/player/domain/entities/dajov_track.dart';
import 'package:dajov/features/profile/domain/entities/dajov_user_profile.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

class CachedFavoritesData {
  const CachedFavoritesData({
    required this.favoriteIds,
    required this.tracksById,
  });

  final Set<String> favoriteIds;
  final Map<String, DajovTrack> tracksById;
}

/// Caché local *offline-first* por cuenta (`uid`) para que al abrir Dajov sin
/// internet se restauren de inmediato la sesión iniciada, tus álbumes creados
/// y tus canciones favoritas (listos para reproducir los audios descargados).
class OfflineAccountCache {
  static const String _profileKey = 'dajov_cached_google_profile_v1';
  static const String _profileExtrasKeyPrefix = 'dajov_profile_extras_v1_';
  static const String _albumsKeyPrefix = 'dajov_cached_albums_v1_';
  static const String _favoritesKeyPrefix = 'dajov_cached_favorites_v1_';

  Future<({String? displayName, String? photoUrl})> loadUserProfileExtras(
    String uid,
  ) async {
    if (uid.isEmpty) return (displayName: null, photoUrl: null);
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String? raw = prefs.getString('$_profileExtrasKeyPrefix$uid');
      if (raw == null || raw.isEmpty) {
        return (displayName: null, photoUrl: null);
      }
      final dynamic decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        return (displayName: null, photoUrl: null);
      }
      final String? name = (decoded['displayName'] as String?)?.trim();
      final String? photo = (decoded['photoUrl'] as String?)?.trim();
      return (
        displayName: (name != null && name.isNotEmpty) ? name : null,
        photoUrl: (photo != null && photo.isNotEmpty) ? photo : null,
      );
    } catch (_) {
      return (displayName: null, photoUrl: null);
    }
  }

  Future<void> saveUserProfileExtras(
    String uid, {
    String? displayName,
    String? photoUrl,
    bool clearPhoto = false,
  }) async {
    if (uid.isEmpty) return;
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final ({String? displayName, String? photoUrl}) existing =
          await loadUserProfileExtras(uid);
      final String? nextName =
          (displayName != null && displayName.trim().isNotEmpty)
              ? displayName.trim()
              : existing.displayName;
      final String? nextPhoto = clearPhoto
          ? null
          : ((photoUrl != null && photoUrl.trim().isNotEmpty)
              ? photoUrl.trim()
              : existing.photoUrl);
      await prefs.setString(
        '$_profileExtrasKeyPrefix$uid',
        jsonEncode(<String, Object?>{
          'displayName': nextName,
          'photoUrl': nextPhoto,
        }),
      );
    } catch (_) {
      // Ignorar fallos de escritura aislados.
    }
  }

  Future<DajovUserProfile?> loadCachedProfile() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String? raw = prefs.getString(_profileKey);
      if (raw == null || raw.isEmpty) return null;

      final dynamic decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;

      final String uid = (decoded['uid'] as String?)?.trim() ?? '';
      final String email = (decoded['email'] as String?)?.trim() ?? '';
      final String displayName =
          (decoded['displayName'] as String?)?.trim() ?? '';
      final String? photoUrl = (decoded['photoUrl'] as String?)?.trim();
      if (uid.isEmpty || email.isEmpty) return null;

      return DajovUserProfile(
        uid: uid,
        email: email,
        displayName: displayName.isNotEmpty ? displayName : 'Usuario Dajov',
        photoUrl:
            (photoUrl != null && photoUrl.isNotEmpty) ? photoUrl : null,
        isAnonymous: false,
        isCloudConnected: true,
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> saveCachedProfile(DajovUserProfile profile) async {
    if (!profile.isCloudConnected || profile.uid.isEmpty) return;
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final Map<String, Object?> payload = <String, Object?>{
        'uid': profile.uid,
        'email': profile.email,
        'displayName': profile.displayName,
        'photoUrl': profile.photoUrl,
      };
      await prefs.setString(_profileKey, jsonEncode(payload));
    } catch (_) {
      // Ignorar fallos de escritura aislados.
    }
  }

  Future<void> clearCachedProfile() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.remove(_profileKey);
    } catch (_) {
      // Ignorar fallos de limpieza aislados.
    }
  }

  Future<List<DajovAlbum>> loadAlbumsForUser(String uid) async {
    if (uid.isEmpty) return const <DajovAlbum>[];
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String? raw = prefs.getString('$_albumsKeyPrefix$uid');
      if (raw == null || raw.isEmpty) return const <DajovAlbum>[];

      final dynamic decoded = jsonDecode(raw);
      if (decoded is! List<dynamic>) return const <DajovAlbum>[];

      return decoded
          .whereType<Map<String, dynamic>>()
          .map(DajovAlbum.fromJson)
          .toList(growable: false);
    } catch (_) {
      return const <DajovAlbum>[];
    }
  }

  Future<void> saveAlbumsForUser(String uid, List<DajovAlbum> albums) async {
    if (uid.isEmpty) return;
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String encoded = jsonEncode(
        albums.map((DajovAlbum a) => a.toJson()).toList(growable: false),
      );
      await prefs.setString('$_albumsKeyPrefix$uid', encoded);
    } catch (_) {
      // Ignorar fallos de escritura aislados.
    }
  }

  Future<CachedFavoritesData> loadFavoritesForUser(String uid) async {
    if (uid.isEmpty) {
      return const CachedFavoritesData(
        favoriteIds: <String>{},
        tracksById: <String, DajovTrack>{},
      );
    }
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String? raw = prefs.getString('$_favoritesKeyPrefix$uid');
      if (raw == null || raw.isEmpty) {
        return const CachedFavoritesData(
          favoriteIds: <String>{},
          tracksById: <String, DajovTrack>{},
        );
      }

      final dynamic decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        return const CachedFavoritesData(
          favoriteIds: <String>{},
          tracksById: <String, DajovTrack>{},
        );
      }

      final Set<String> ids = <String>{};
      final Object? rawIds = decoded['ids'];
      if (rawIds is List<dynamic>) {
        ids.addAll(rawIds.whereType<String>());
      }

      final Map<String, DajovTrack> tracks = <String, DajovTrack>{};
      final Object? rawTracks = decoded['tracks'];
      if (rawTracks is List<dynamic>) {
        for (final dynamic item in rawTracks) {
          if (item is Map<String, dynamic>) {
            final DajovTrack t = DajovTrack.fromJson(item);
            if (ids.contains(t.id)) {
              tracks[t.id] = t;
            }
          }
        }
      }

      return CachedFavoritesData(
        favoriteIds: Set<String>.unmodifiable(ids),
        tracksById: Map<String, DajovTrack>.unmodifiable(tracks),
      );
    } catch (_) {
      return const CachedFavoritesData(
        favoriteIds: <String>{},
        tracksById: <String, DajovTrack>{},
      );
    }
  }

  Future<void> saveFavoritesForUser(
    String uid, {
    required Set<String> favoriteIds,
    required Map<String, DajovTrack> tracksById,
  }) async {
    if (uid.isEmpty) return;
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final Map<String, Object?> payload = <String, Object?>{
        'ids': favoriteIds.toList(growable: false),
        'tracks': <Map<String, Object?>>[
          for (final String id in favoriteIds)
            if (tracksById[id] != null) tracksById[id]!.toJson(),
        ],
      };
      await prefs.setString('$_favoritesKeyPrefix$uid', jsonEncode(payload));
    } catch (_) {
      // Ignorar fallos de escritura aislados.
    }
  }
}

final Provider<OfflineAccountCache> offlineAccountCacheProvider =
    Provider<OfflineAccountCache>((Ref ref) => OfflineAccountCache());
