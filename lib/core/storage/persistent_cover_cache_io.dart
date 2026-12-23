import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:path_provider/path_provider.dart';

/// Caché persistente de portadas en `getApplicationSupportDirectory()/offline_covers`
/// para que las carátulas de álbumes y canciones se mantengan disponibles sin
/// internet (Android/Windows no purgan este directorio como sí hacen con `temp`).
abstract final class PersistentCoverCache {
  static Directory? _dir;
  static Future<Directory?>? _dirFuture;
  static final Map<String, File> _memoryIndex = <String, File>{};
  static final Set<String> _inFlight = <String>{};
  static final HttpClient _client = HttpClient()
    ..connectionTimeout = const Duration(seconds: 8)
    ..idleTimeout = const Duration(seconds: 10);

  static String _keyFor(String url) {
    final List<int> bytes = utf8.encode(url.trim());
    int h1 = 0x811c9dc5;
    int h2 = 0x9e3779b9;
    for (final int b in bytes) {
      h1 ^= b;
      h1 = (h1 * 0x01000193) & 0xFFFFFFFF;
      h2 ^= (b + 0x9e3779b9);
      h2 = (h2 * 0x85ebca6b) & 0xFFFFFFFF;
    }
    return '${h1.toRadixString(16).padLeft(8, '0')}_${h2.toRadixString(16).padLeft(8, '0')}';
  }

  static Future<Directory?> _ensureDir() async {
    if (_dir != null) return _dir;
    if (_dirFuture != null) return _dirFuture;
    final Completer<Directory?> completer = Completer<Directory?>();
    _dirFuture = completer.future;
    try {
      final Directory base = await getApplicationSupportDirectory();
      final Directory target = Directory(
        '${base.path}${Platform.pathSeparator}offline_covers',
      );
      if (!await target.exists()) {
        await target.create(recursive: true);
      }
      _dir = target;
      completer.complete(target);
      return target;
    } catch (_) {
      _dirFuture = null;
      completer.complete(null);
      return null;
    }
  }

  /// Devuelve un `FileImage` sincrónico si la portada ya está en el índice en
  /// memoria; si aún no se ha indexado en esta sesión, dispara la verificación
  /// en segundo plano sin bloquear el frame de 120 Hz.
  static ImageProvider<Object>? getCachedFileProvider(String url) {
    final String clean = url.trim();
    if (!clean.startsWith('http://') && !clean.startsWith('https://')) {
      return null;
    }
    final File? cached = _memoryIndex[clean];
    if (cached != null && cached.existsSync()) {
      return FileImage(cached);
    }
    unawaited(warmUp(clean));
    return null;
  }

  /// Verifica si la portada existe en disco y, si no existe, la descarga en
  /// segundo plano para futuras sesiones sin internet.
  static Future<void> warmUp(String url) async {
    final String clean = url.trim();
    if (!clean.startsWith('http://') && !clean.startsWith('https://')) return;
    if (_memoryIndex.containsKey(clean)) return;
    if (!_inFlight.add(clean)) return;

    try {
      final Directory? dir = await _ensureDir();
      if (dir == null) return;

      final File file = File(
        '${dir.path}${Platform.pathSeparator}${_keyFor(clean)}.img',
      );
      if (await file.exists() && await file.length() > 128) {
        _memoryIndex[clean] = file;
        return;
      }

      final HttpClientRequest req =
          await _client.getUrl(Uri.parse(clean)).timeout(
                const Duration(seconds: 8),
              );
      final HttpClientResponse res =
          await req.close().timeout(const Duration(seconds: 8));
      if (res.statusCode != HttpStatus.ok) {
        await res.drain<void>();
        return;
      }

      final List<int> bytes = <int>[];
      await for (final List<int> chunk in res) {
        bytes.addAll(chunk);
        if (bytes.length > 4 * 1024 * 1024) {
          return;
        }
      }
      if (bytes.length < 128) return;

      final File tmp = File('${file.path}.part');
      await tmp.writeAsBytes(bytes, flush: true);
      if (await file.exists()) {
        await file.delete();
      }
      await tmp.rename(file.path);
      _memoryIndex[clean] = file;
    } catch (_) {
      // Silencioso cuando no hay internet.
    } finally {
      _inFlight.remove(clean);
    }
  }
}
