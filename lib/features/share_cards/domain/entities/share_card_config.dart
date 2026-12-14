import 'package:flutter/foundation.dart';

enum ShareCardThemePreset {
  ambient(label: 'Ambiente'),
  cyanDajov(label: 'Cian Dajov'),
  deepPetrol(label: 'Petróleo'),
  obsidian(label: 'Obsidiana');

  const ShareCardThemePreset({required this.label});
  final String label;
}

enum ShareCardAspectRatio {
  post4x5(label: '4:5 Post', ratio: 4 / 5),
  square1x1(label: '1:1 Cuadrada', ratio: 1.0),
  story9x16(label: '9:16 Historia', ratio: 9 / 16);

  const ShareCardAspectRatio({
    required this.label,
    required this.ratio,
  });

  final String label;
  final double ratio;
}

@immutable
class ShareCardExportResult {
  const ShareCardExportResult({
    required this.filePath,
    required this.byteLength,
  });

  final String filePath;
  final int byteLength;
}
