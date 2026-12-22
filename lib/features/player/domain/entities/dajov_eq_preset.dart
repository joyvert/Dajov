import 'dart:math' as math;

import 'package:flutter/foundation.dart';

enum DajovEqPresetId {
  studioClarity(
    id: 'studio_clarity',
    label: 'Nitidez Estudio',
    subtitle: ' Claridad vocal, graves definidos y aire estéreo sin saturar',
    gainsDb: <double>[1.8, -1.2, 0.4, 1.6, 1.8],
  ),
  headphonesBass(
    id: 'headphones_bass',
    label: 'Audífonos / Bass',
    subtitle: 'Pegada profunda y brillo ideal para audífonos de casco',
    gainsDb: <double>[4.0, 0.8, -0.8, 1.6, 2.2],
  ),
  clearVocals(
    id: 'clear_vocals',
    label: 'Voces Claras',
    subtitle: 'Destaca voces e instrumentos acústicos con máxima limpieza',
    gainsDb: <double>[-0.8, -1.4, 1.6, 3.2, 1.8],
  ),
  urbanPunch(
    id: 'urban_punch',
    label: 'Urbano / Punch',
    subtitle: 'Sub-bajos potentes y hi-hats nítidos para Urbano, Pop y Hip-Hop',
    gainsDb: <double>[3.5, -1.0, 0.4, 2.0, 2.4],
  ),
  flat(
    id: 'flat',
    label: 'Plano',
    subtitle: 'Respuesta plana original con limitador anti-saturación activo',
    gainsDb: <double>[0.0, 0.0, 0.0, 0.0, 0.0],
  ),
  custom(
    id: 'custom',
    label: 'Personalizado',
    subtitle: 'Curva de 5 bandas ajustada manualmente a tu gusto',
    gainsDb: <double>[0.0, 0.0, 0.0, 0.0, 0.0],
  );

  const DajovEqPresetId({
    required this.id,
    required this.label,
    required this.subtitle,
    required this.gainsDb,
  });

  final String id;
  final String label;
  final String subtitle;
  final List<double> gainsDb;

  static DajovEqPresetId fromId(String? raw) {
    if (raw == null || raw.isEmpty) return DajovEqPresetId.studioClarity;
    for (final DajovEqPresetId preset in DajovEqPresetId.values) {
      if (preset.id == raw) return preset;
    }
    return DajovEqPresetId.studioClarity;
  }
}

@immutable
class DajovAudioEqConfig {
  const DajovAudioEqConfig({
    this.enabled = true,
    this.preset = DajovEqPresetId.studioClarity,
    this.bandsDb = const <double>[1.8, -1.2, 0.4, 1.6, 1.8],
  });

  static const List<int> centerFrequenciesHz = <int>[60, 230, 910, 3600, 14000];
  static const List<String> bandLabels = <String>[
    '60 Hz',
    '230 Hz',
    '910 Hz',
    '3.6 kHz',
    '14 kHz',
  ];
  static const double minGainDb = -6.0;
  static const double maxGainDb = 6.0;

  final bool enabled;
  final DajovEqPresetId preset;
  final List<double> bandsDb;

  List<double> get effectiveBandsDb {
    if (!enabled) return const <double>[0.0, 0.0, 0.0, 0.0, 0.0];
    if (bandsDb.length == 5) return bandsDb;
    return DajovEqPresetId.studioClarity.gainsDb;
  }

  double get maxPositiveBoostDb {
    if (!enabled) return 0.0;
    double maxBoost = 0.0;
    for (final double g in effectiveBandsDb) {
      if (g > maxBoost) maxBoost = g;
    }
    return maxBoost;
  }

  /// Construye la cadena `lavfi=[equalizer=...]` usando `ff_af_equalizer`,
  /// compilado nativamente tanto en `libmpv.so` (Android) como en `libmpv-2.dll` (Windows).
  String toMpvLavfiFilter() {
    if (!enabled) return '';
    final List<double> gains = effectiveBandsDb;
    final bool hasAnyNonZero = gains.any((double g) => g.abs() >= 0.05);
    if (!hasAnyNonZero) return '';

    const List<double> qWidths = <double>[1.1, 1.1, 1.1, 1.1, 0.9];
    final List<String> stages = <String>[];
    for (int i = 0; i < 5; i++) {
      final double g = gains[i].clamp(minGainDb, maxGainDb);
      if (g.abs() < 0.05) continue;
      final int freq = centerFrequenciesHz[i];
      final String gainStr = g.toStringAsFixed(2);
      stages.add('equalizer=f=$freq:t=q:w=${qWidths[i]}:g=$gainStr');
    }
    if (stages.isEmpty) return '';
    return 'lavfi=[${stages.join(',')}]';
  }

  /// Factor de compensación de headroom para evitar recorte digital cuando
  /// el usuario sube bandas positivas de forma agresiva (+3 a +6 dB).
  double get softwareHeadroomMultiplier {
    final double boost = maxPositiveBoostDb;
    if (boost <= 1.2) return 1.0;
    final double trimDb = -((boost - 1.2) * 0.65);
    return math.pow(10.0, trimDb / 20.0).toDouble().clamp(0.72, 1.0);
  }

  /// Volumen objetivo de `libmpv` (escala cúbica: `(vol/100)^3`).
  ///
  /// - Con `highVolumeMode = false`: `100.0` (0.0 dB de referencia exacta).
  /// - Con `highVolumeMode = true`: `125.0` (`+5.81 dB` reales de RMS, estilo
  ///   Spotify Loud), con recorte suave de seguridad únicamente si el usuario
  ///   subió manualmente una banda del EQ por encima de +2.5 dB (`120..125`).
  double targetMpvMaxPercent({required bool highVolumeMode}) {
    if (!highVolumeMode) return 100.0;
    final double excessEqDb = (maxPositiveBoostDb - 2.5).clamp(0.0, 3.5);
    final double trimPercent = excessEqDb * 1.4;
    return (125.0 - trimPercent).clamp(119.0, 125.0);
  }

  DajovAudioEqConfig copyWith({
    bool? enabled,
    DajovEqPresetId? preset,
    List<double>? bandsDb,
  }) {
    return DajovAudioEqConfig(
      enabled: enabled ?? this.enabled,
      preset: preset ?? this.preset,
      bandsDb: bandsDb != null
          ? List<double>.unmodifiable(
              bandsDb.map((double v) => v.clamp(minGainDb, maxGainDb)),
            )
          : this.bandsDb,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is DajovAudioEqConfig &&
        other.enabled == enabled &&
        other.preset == preset &&
        listEquals(other.bandsDb, bandsDb);
  }

  @override
  int get hashCode => Object.hash(
        enabled,
        preset,
        Object.hashAll(bandsDb),
      );
}
