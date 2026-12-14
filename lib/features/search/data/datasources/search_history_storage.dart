import 'package:shared_preferences/shared_preferences.dart';

class SearchHistoryStorage {
  static const String _storageKey = 'dajov_recent_searches_v1';
  static const int _maxEntries = 12;

  Future<List<String>> load() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      return prefs.getStringList(_storageKey) ?? const <String>[];
    } catch (_) {
      return const <String>[];
    }
  }

  Future<List<String>> add(String query) async {
    final String normalized = query.trim();
    if (normalized.isEmpty) return load();

    final List<String> current = List<String>.from(await load());
    current.removeWhere(
      (String entry) => entry.toLowerCase() == normalized.toLowerCase(),
    );
    current.insert(0, normalized);

    final List<String> trimmed =
        current.take(_maxEntries).toList(growable: false);
    await _save(trimmed);
    return trimmed;
  }

  Future<List<String>> remove(String query) async {
    final List<String> current = List<String>.from(await load());
    current.removeWhere(
      (String entry) => entry.toLowerCase() == query.trim().toLowerCase(),
    );
    await _save(current);
    return current;
  }

  Future<List<String>> clear() async {
    await _save(const <String>[]);
    return const <String>[];
  }

  Future<void> _save(List<String> entries) async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_storageKey, entries);
    } catch (_) {
      // Entorno sin almacenamiento persistente disponible (ej. pruebas aisladas).
    }
  }
}
