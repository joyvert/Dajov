import 'dart:async';

import 'package:flutter/widgets.dart';

/// Stub Web: en navegadores el caché HTTP del navegador gestiona las imágenes.
abstract final class PersistentCoverCache {
  static ImageProvider<Object>? getCachedFileProvider(String url) => null;

  static Future<void> warmUp(String url) async {}
}
