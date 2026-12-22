import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dajov/features/library/domain/entities/dajov_album.dart';
import 'package:dajov/features/player/domain/entities/dajov_track.dart';
import 'package:dajov/features/profile/domain/entities/dajov_user_profile.dart';
import 'package:dajov/features/wrapped/domain/entities/listening_stats.dart';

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

  /// Sincroniza la identidad de Google SIN sobrescribir la foto ni el nombre
  /// personalizados que el usuario ya haya guardado en Firestore.
  Future<({String? displayName, String? photoUrl})> syncIdentityAndFetchExtras(
    DajovUserProfile googleProfile,
  ) async {
    final DocumentReference<Map<String, dynamic>> docRef =
        _userDoc(googleProfile.uid);
    final DocumentSnapshot<Map<String, dynamic>> snapshot = await docRef.get();
    final Map<String, dynamic>? data = snapshot.data();

    final String? customName = (data?['customDisplayName'] as String?)?.trim();
    final String? storedName = (data?['displayName'] as String?)?.trim();
    final String? resolvedName = (customName != null && customName.isNotEmpty)
        ? customName
        : ((storedName != null && storedName.isNotEmpty) ? storedName : null);

    final String? customPhoto = (data?['customPhotoUrl'] as String?)?.trim();
    final String? storedPhoto = (data?['photoUrl'] as String?)?.trim();
    final String? resolvedPhoto = (customPhoto != null && customPhoto.isNotEmpty)
        ? customPhoto
        : ((storedPhoto != null && storedPhoto.isNotEmpty) ? storedPhoto : null);

    final Map<String, Object?> patch = <String, Object?>{
      'uid': googleProfile.uid,
      'email': googleProfile.email,
      'updatedAt': FieldValue.serverTimestamp(),
      if (resolvedName == null && googleProfile.displayName.trim().isNotEmpty)
        'displayName': googleProfile.displayName.trim(),
      if (resolvedPhoto == null &&
          googleProfile.photoUrl != null &&
          googleProfile.photoUrl!.trim().isNotEmpty)
        'photoUrl': googleProfile.photoUrl!.trim(),
    };
    await docRef.set(patch, SetOptions(merge: true));

    return (
      displayName: resolvedName,
      photoUrl: resolvedPhoto,
    );
  }

  Future<void> saveCustomDisplayName({
    required String uid,
    required String displayName,
  }) async {
    final String clean = displayName.trim();
    await _userDoc(uid).set(
      <String, Object?>{
        'customDisplayName': clean,
        'displayName': clean,
        'updatedAt': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );
  }

  Future<void> saveCustomPhoto({
    required String uid,
    required String? photoUrl,
    String? fallbackGooglePhotoUrl,
  }) async {
    final String clean = (photoUrl ?? '').trim();
    if (clean.isEmpty) {
      final String fallback = (fallbackGooglePhotoUrl ?? '').trim();
      await _userDoc(uid).set(
        <String, Object?>{
          'customPhotoUrl': FieldValue.delete(),
          'photoUrl': fallback.isNotEmpty ? fallback : FieldValue.delete(),
          'updatedAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );
      return;
    }
    await _userDoc(uid).set(
      <String, Object?>{
        'customPhotoUrl': clean,
        'photoUrl': clean,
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
      final String? customName = (data['customDisplayName'] as String?)?.trim();
      final String? name = (customName != null && customName.isNotEmpty)
          ? customName
          : (data['displayName'] as String?)?.trim();
      final String? customPhoto = (data['customPhotoUrl'] as String?)?.trim();
      final String? photo = (customPhoto != null && customPhoto.isNotEmpty)
          ? customPhoto
          : (data['photoUrl'] as String?)?.trim();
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

  Future<ListeningStats?> fetchWrappedStats({
    required String uid,
    required int year,
  }) async {
    if (uid.isEmpty) return null;
    final DocumentSnapshot<Map<String, dynamic>> snapshot =
        await _userDoc(uid).get();
    final Map<String, dynamic>? data = snapshot.data();
    if (data == null) return null;
    final Object? raw = data['wrappedStats_$year'];
    if (raw is! Map<String, dynamic>) return null;
    return ListeningStats.fromJson(raw, fallbackYear: year);
  }

  Future<void> saveWrappedStats({
    required String uid,
    required ListeningStats stats,
  }) async {
    if (uid.isEmpty) return;
    await _userDoc(uid).set(
      <String, Object?>{
        'wrappedStats_${stats.year}': stats.toJson(),
        'wrappedUpdatedAt': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );
  }
}
