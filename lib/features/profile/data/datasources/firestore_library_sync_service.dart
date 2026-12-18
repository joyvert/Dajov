import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dajov/features/library/domain/entities/dajov_album.dart';
import 'package:dajov/features/player/domain/entities/dajov_track.dart';
import 'package:dajov/features/profile/domain/entities/dajov_user_profile.dart';

class CloudFavoritesSnapshot {
  const CloudFavoritesSnapshot({
    required this.favoriteIds,
    required this.tracksById,
  });

  final Set<String> favoriteIds;
  final Map<String, DajovTrack> tracksById;
}

class FirestoreLibrarySyncService {
  FirestoreLibrarySyncService({FirebaseFirestore? firestore})
      : _firestoreOverride = firestore;

  final FirebaseFirestore? _firestoreOverride;

  FirebaseFirestore get _db => _firestoreOverride ?? FirebaseFirestore.instance;

  DocumentReference<Map<String, dynamic>> _userDoc(String uid) =>
      _db.collection('users').doc(uid);

  Future<void> upsertProfile(DajovUserProfile profile) async {
    await _userDoc(profile.uid).set(
      <String, Object?>{
        'uid': profile.uid,
        'email': profile.email,
        'displayName': profile.displayName,
        if (profile.photoUrl != null) 'photoUrl': profile.photoUrl,
        'updatedAt': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );
  }

  Future<({String? displayName, String? photoUrl})> fetchProfileExtras(
    String uid,
  ) async {
    try {
      final DocumentSnapshot<Map<String, dynamic>> snapshot =
          await _userDoc(uid).get();
      final Map<String, dynamic>? data = snapshot.data();
      if (data == null) {
        return (displayName: null, photoUrl: null);
      }
      final String? name = (data['displayName'] as String?)?.trim();
      final String? photo = (data['photoUrl'] as String?)?.trim();
      return (
        displayName: (name != null && name.isNotEmpty) ? name : null,
        photoUrl: (photo != null && photo.isNotEmpty) ? photo : null,
      );
    } catch (_) {
      return (displayName: null, photoUrl: null);
    }
  }

  Future<void> saveFavorites({
    required String uid,
    required Set<String> favoriteIds,
    Map<String, DajovTrack> favoriteTracksById =
        const <String, DajovTrack>{},
  }) async {
    final List<Map<String, Object?>> serializedTracks = <Map<String, Object?>>[
      for (final String id in favoriteIds)
        if (favoriteTracksById[id] != null) favoriteTracksById[id]!.toJson(),
    ];
    await _userDoc(uid).set(
      <String, Object?>{
        'favoriteTrackIds': favoriteIds.toList(growable: false),
        'favoriteTracks': serializedTracks,
        'favoritesUpdatedAt': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );
  }

  Future<Set<String>> fetchFavorites(String uid) async {
    final CloudFavoritesSnapshot snap = await fetchFavoritesSnapshot(uid);
    return snap.favoriteIds;
  }

  Future<CloudFavoritesSnapshot> fetchFavoritesSnapshot(String uid) async {
    final DocumentSnapshot<Map<String, dynamic>> snapshot =
        await _userDoc(uid).get();
    final Map<String, dynamic>? data = snapshot.data();
    if (data == null) {
      return const CloudFavoritesSnapshot(
        favoriteIds: <String>{},
        tracksById: <String, DajovTrack>{},
      );
    }

    final Set<String> ids = <String>{};
    final Object? rawIds = data['favoriteTrackIds'];
    if (rawIds is List<dynamic>) {
      ids.addAll(rawIds.whereType<String>());
    }

    final Map<String, DajovTrack> tracksById = <String, DajovTrack>{};
    final Object? rawTracks = data['favoriteTracks'];
    if (rawTracks is List<dynamic>) {
      for (final dynamic item in rawTracks) {
        if (item is Map<String, dynamic>) {
          final DajovTrack parsed = DajovTrack.fromJson(item);
          if (ids.contains(parsed.id)) {
            tracksById[parsed.id] = parsed;
          }
        }
      }
    }

    return CloudFavoritesSnapshot(
      favoriteIds: Set<String>.unmodifiable(ids),
      tracksById: Map<String, DajovTrack>.unmodifiable(tracksById),
    );
  }

  Future<void> upsertAlbum({
    required String uid,
    required DajovAlbum album,
  }) async {
    await _userDoc(uid).collection('albums').doc(album.id).set(
      <String, Object?>{
        ...album.toJson(),
        'syncedAt': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );
  }

  Future<void> deleteAlbum({
    required String uid,
    required String albumId,
  }) async {
    await _userDoc(uid).collection('albums').doc(albumId).delete();
  }

  Future<List<DajovAlbum>> fetchUserAlbums(String uid) async {
    final QuerySnapshot<Map<String, dynamic>> snapshot = await _userDoc(uid)
        .collection('albums')
        .orderBy('createdAtMillis', descending: true)
        .get();

    return snapshot.docs
        .map(
          (QueryDocumentSnapshot<Map<String, dynamic>> doc) =>
              DajovAlbum.fromJson(doc.data()),
        )
        .toList(growable: false);
  }
}
