import 'dart:io';
import 'dart:ui' as ui;

import 'package:dajov/features/player/domain/entities/dajov_track.dart';
import 'package:dajov/features/share_cards/domain/entities/share_card_config.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

abstract final class ShareCardExporter {
  /// Captura el widget envuelto en `RepaintBoundary` como PNG de alta densidad.
  static Future<Uint8List> capturePngBytes(
    GlobalKey boundaryKey, {
    double pixelRatio = 3.0,
  }) async {
    final RenderObject? renderObject =
        boundaryKey.currentContext?.findRenderObject();
    if (renderObject is! RenderRepaintBoundary) {
      throw StateError(
        'No se encontró un RenderRepaintBoundary activo para capturar la tarjeta.',
      );
    }

    final ui.Image image = await renderObject.toImage(pixelRatio: pixelRatio);
    try {
      final ByteData? byteData =
          await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) {
        throw StateError('No se pudo codificar la imagen PNG.');
      }
      return byteData.buffer.asUint8List();
    } finally {
      image.dispose();
    }
  }

  static Future<ShareCardExportResult> saveCardPng({
    required GlobalKey boundaryKey,
    required DajovTrack track,
    double pixelRatio = 3.0,
  }) async {
    final Uint8List bytes = await capturePngBytes(
      boundaryKey,
      pixelRatio: pixelRatio,
    );
    final String safeSlug = _sanitizeSlug(track.title);
    final int timestamp = DateTime.now().millisecondsSinceEpoch;
    final String fileName = 'dajov_${safeSlug}_$timestamp.png';

    if (kIsWeb) {
      await SharePlus.instance.share(
        ShareParams(
          files: <XFile>[
            XFile.fromData(bytes, mimeType: 'image/png', name: fileName),
          ],
          text: 'Tarjeta visual Dajov — ${track.title}',
        ),
      );
      return ShareCardExportResult(
        filePath: fileName,
        byteLength: bytes.length,
      );
    }

    final Directory directory = await getApplicationDocumentsDirectory();
    final String filePath = '${directory.path}${Platform.pathSeparator}$fileName';

    final File file = File(filePath);
    await file.writeAsBytes(bytes, flush: true);

    return ShareCardExportResult(
      filePath: file.path,
      byteLength: bytes.length,
    );
  }

  static Future<ShareCardExportResult> shareCard({
    required GlobalKey boundaryKey,
    required DajovTrack track,
    Rect? shareOrigin,
    double pixelRatio = 3.0,
  }) async {
    final Uint8List bytes = await capturePngBytes(
      boundaryKey,
      pixelRatio: pixelRatio,
    );
    final String safeSlug = _sanitizeSlug(track.title);
    final int timestamp = DateTime.now().millisecondsSinceEpoch;
    final String fileName = 'dajov_share_${safeSlug}_$timestamp.png';

    if (kIsWeb) {
      await SharePlus.instance.share(
        ShareParams(
          files: <XFile>[
            XFile.fromData(bytes, mimeType: 'image/png', name: fileName),
          ],
          text: 'Escuchando "${track.title}" de ${track.artist} en Dajov',
          subject: '${track.title} — Dajov',
          sharePositionOrigin: shareOrigin,
        ),
      );
      return ShareCardExportResult(
        filePath: fileName,
        byteLength: bytes.length,
      );
    }

    final Directory tempDir = await getTemporaryDirectory();
    final String filePath = '${tempDir.path}${Platform.pathSeparator}$fileName';

    final File file = File(filePath);
    await file.writeAsBytes(bytes, flush: true);

    await SharePlus.instance.share(
      ShareParams(
        files: <XFile>[XFile(file.path, mimeType: 'image/png')],
        text: 'Escuchando "${track.title}" de ${track.artist} en Dajov',
        subject: '${track.title} — Dajov',
        sharePositionOrigin: shareOrigin,
      ),
    );

    return ShareCardExportResult(
      filePath: file.path,
      byteLength: bytes.length,
    );
  }

  static String _sanitizeSlug(String raw) {
    final String cleaned = raw
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    if (cleaned.isEmpty) return 'tarjeta';
    return cleaned.length > 28 ? cleaned.substring(0, 28) : cleaned;
  }
}
