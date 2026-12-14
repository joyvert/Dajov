import 'dart:convert';

import 'package:dajov/features/library/domain/entities/dajov_album.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AlbumsLocalStorage {
  static const String _storageKey = 'dajov_user_albums_v1';

  Future<List<DajovAlbum>> loadUserAlbums() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String? raw = prefs.getString(_storageKey);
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

  Future<void> saveUserAlbums(List<DajovAlbum> albums) async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String encoded = jsonEncode(
        albums.map((DajovAlbum a) => a.toJson()).toList(growable: false),
      );
      await prefs.setString(_storageKey, encoded);
    } catch (_) {
      // Sin almacenamiento disponible en entornos aislados de pruebas.
    }
  }
}
