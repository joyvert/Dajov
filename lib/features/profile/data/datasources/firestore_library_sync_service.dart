import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dajov/features/library/domain/entities/dajov_album.dart';
import 'package:dajov/features/profile/domain/entities/dajov_user_profile.dart';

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
        'updatedAt': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );
  }

  Future<void> saveFavorites({
    required String uid,
    required Set<String> favoriteIds,
  }) async {
    await _userDoc(uid).set(
      <String, Object?>{
        'favoriteTrackIds': favoriteIds.toList(growable: false),
        'favoritesUpdatedAt': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );
  }

  Future<Set<String>> fetchFavorites(String uid) async {
    final DocumentSnapshot<Map<String, dynamic>> snapshot =
        await _userDoc(uid).get();
    final Map<String, dynamic>? data = snapshot.data();
    if (data == null) return const <String>{};

    final Object? rawIds = data['favoriteTrackIds'];
    if (rawIds is List<dynamic>) {
      return rawIds.whereType<String>().toSet();
    }
    return const <String>{};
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
