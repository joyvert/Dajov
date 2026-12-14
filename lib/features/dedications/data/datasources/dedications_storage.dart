import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dajov/features/dedications/domain/entities/track_dedication.dart';
import 'package:shared_preferences/shared_preferences.dart';

class DedicationsLocalStorage {
  static const String _storageKey = 'dajov_dedications_v1';

  Future<Map<String, TrackDedication>> loadAll() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String? raw = prefs.getString(_storageKey);
      if (raw == null || raw.isEmpty) {
        return <String, TrackDedication>{};
      }
      final dynamic decoded = jsonDecode(raw);
      if (decoded is! List<dynamic>) return <String, TrackDedication>{};

      final Map<String, TrackDedication> map = <String, TrackDedication>{};
      for (final dynamic item in decoded) {
        if (item is Map<String, dynamic>) {
          final TrackDedication parsed = TrackDedication.fromJson(item);
          if (parsed.trackId.isNotEmpty) {
            map[parsed.trackId] = parsed;
          }
        }
      }
      return map;
    } catch (_) {
      return <String, TrackDedication>{};
    }
  }

  Future<void> saveAll(Map<String, TrackDedication> items) async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String encoded = jsonEncode(
        items.values.map((TrackDedication d) => d.toJson()).toList(),
      );
      await prefs.setString(_storageKey, encoded);
    } catch (_) {
      // Entorno sin persistencia local disponible.
    }
  }
}

class FirestoreDedicationsDatasource {
  FirestoreDedicationsDatasource({FirebaseFirestore? firestore})
      : _firestoreOverride = firestore;

  final FirebaseFirestore? _firestoreOverride;

  FirebaseFirestore get _db => _firestoreOverride ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> _collection(String uid) =>
      _db.collection('users').doc(uid).collection('dedications');

  Future<void> upsert({
    required String uid,
    required TrackDedication dedication,
  }) async {
    await _collection(uid).doc(dedication.trackId).set(
      <String, Object?>{
        ...dedication.toJson(),
        'syncedAt': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );
  }

  Future<void> delete({
    required String uid,
    required String trackId,
  }) async {
    await _collection(uid).doc(trackId).delete();
  }

  Future<Map<String, TrackDedication>> fetchAll(String uid) async {
    final QuerySnapshot<Map<String, dynamic>> snapshot =
        await _collection(uid).get();
    final Map<String, TrackDedication> map = <String, TrackDedication>{};
    for (final QueryDocumentSnapshot<Map<String, dynamic>> doc
        in snapshot.docs) {
      final TrackDedication parsed = TrackDedication.fromJson(doc.data());
      if (parsed.trackId.isNotEmpty) {
        map[parsed.trackId] = parsed;
      }
    }
    return map;
  }
}
