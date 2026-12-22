import 'dart:async';

import 'package:dajov/core/platform/android_background_bridge.dart';
import 'package:dajov/core/theme/dajov_colors.dart';
import 'package:dajov/features/player/domain/entities/dajov_eq_preset.dart';
import 'package:dajov/features/player/presentation/providers/player_ui_provider.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

Future<void> showEqualizerStudioSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (BuildContext context) => const _EqualizerStudioSheet(),
  );
}

class _EqualizerStudioSheet extends ConsumerWidget {
  const _EqualizerStudioSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final DajovAudioEqConfig eq = ref.watch(
      playerUiProvider.select((PlayerUiState s) => s.eqConfig),
    );
    final bool highVolumeMode = ref.watch(
      playerUiProvider.select((PlayerUiState s) => s.highVolumeMode),
    );
    final PlayerUiNotifier notifier = ref.read(playerUiProvider.notifier);

    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: DajovColors.petrolDark,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          border: Border.all(color: DajovColors.glassBorder, width: 1),
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: DajovColors.textPrimary.withValues(alpha: 0.25),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: <Widget>[
                    Container(
                      padding: const EdgeInsets.all(9),
                      decoration: BoxDecoration(
                        color: DajovColors.cyan.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        Icons.equalizer_rounded,
                        color: DajovColors.cyanBright,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'Sonido & Ecualizador Studio',
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(
                                  color: DajovColors.textPrimary,
                                  fontWeight: FontWeight.w800,
                                ),
                          ),
                          ValueListenableBuilder<bool>(
                            valueListenable: AndroidBackgroundBridge
                                .instance.nativeAudioLimiterActive,
                            builder:
                                (BuildContext context, bool mbcActive, Widget? _) {
                              final String engineBadge = kIsWeb
                                  ? (highVolumeMode
                                      ? 'Web Audio API • Gain 1.88x • Limitador'
                                      : 'Streaming Web HD (0 dB)')
                                  : (mbcActive
                                      ? 'Opus 48 kHz • Float32 • Limitador Brickwall'
                                      : 'Opus 48 kHz • Float32 • ReplayGain OFF');
                              return Text(
                                engineBadge,
                                style: Theme.of(context)
                                    .textTheme
                                    .bodySmall
                                    ?.copyWith(
                                      color: DajovColors.cyanBright,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                    Switch.adaptive(
                      value: eq.enabled,
                      activeThumbColor: DajovColors.cyanBright,
                      onChanged: (bool value) =>
                          unawaited(notifier.setEqEnabled(value)),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(18),
                    color: highVolumeMode
                        ? DajovColors.cyan.withValues(alpha: 0.14)
                        : DajovColors.petrolElevated,
                    border: Border.all(
                      color: highVolumeMode
                          ? DajovColors.cyanBright.withValues(alpha: 0.55)
                          : DajovColors.hairlineBorder,
                    ),
                  ),
                  child: Row(
                    children: <Widget>[
                      Icon(
                        highVolumeMode
                            ? Icons.volume_up_rounded
                            : Icons.volume_down_rounded,
                        color: highVolumeMode
                            ? DajovColors.cyanBright
                            : DajovColors.textSecondary,
                        size: 22,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              'Modo Volumen Alto (Estilo Spotify)',
                              style: Theme.of(context)
                                  .textTheme
                                  .labelLarge
                                  ?.copyWith(
                                    color: DajovColors.textPrimary,
                                    fontWeight: FontWeight.w800,
                                  ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              highVolumeMode
                                  ? (kIsWeb
                                      ? '+5.5 dB activos (Web Audio Gain 1.88x + Limitador)'
                                      : '+5.8 dB reales activos en tiempo real (sin clipping)')
                                  : 'Volumen estándar de referencia (0 dB)',
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(
                                    color: highVolumeMode
                                        ? DajovColors.cyanBright
                                        : DajovColors.textSecondary,
                                    fontSize: 11.5,
                                  ),
                            ),
                          ],
                        ),
                      ),
                      Switch.adaptive(
                        value: highVolumeMode,
                        activeThumbColor: DajovColors.cyanBright,
                        onChanged: (bool value) =>
                            unawaited(notifier.setHighVolumeMode(value)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  child: Row(
                    children: DajovEqPresetId.values
                        .where((DajovEqPresetId p) =>
                            p != DajovEqPresetId.custom ||
                            eq.preset == DajovEqPresetId.custom)
                        .map((DajovEqPresetId preset) {
                      final bool isSelected = eq.preset == preset;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: InkWell(
                          onTap: eq.enabled
                              ? () =>
                                  unawaited(notifier.selectEqPreset(preset))
                              : null,
                          borderRadius: BorderRadius.circular(18),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(18),
                              color: isSelected && eq.enabled
                                  ? DajovColors.cyan.withValues(alpha: 0.22)
                                  : DajovColors.petrolElevated,
                              border: Border.all(
                                color: isSelected && eq.enabled
                                    ? DajovColors.cyanBright
                                    : DajovColors.hairlineBorder,
                              ),
                            ),
                            child: Text(
                              preset.label,
                              style: TextStyle(
                                color: !eq.enabled
                                    ? DajovColors.textMuted
                                    : (isSelected
                                        ? DajovColors.cyanBright
                                        : DajovColors.textPrimary),
                                fontSize: 12.5,
                                fontWeight: isSelected
                                    ? FontWeight.w800
                                    : FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(growable: false),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  eq.enabled
                      ? eq.preset.subtitle.trim()
                      : 'Ecualizador desactivado (reproducción plana con protección de picos).',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: DajovColors.textSecondary,
                      ),
                ),
                const SizedBox(height: 16),
                RepaintBoundary(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 14,
                    ),
                    decoration: BoxDecoration(
                      color: DajovColors.petrolElevated,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: DajovColors.hairlineBorder),
                    ),
                    child: SizedBox(
                      height: 204,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: List<Widget>.generate(5, (int index) {
                          final double gain = eq.effectiveBandsDb[index];
                          final String sign = gain > 0.04 ? '+' : '';
                          return Expanded(
                            child: Column(
                              children: <Widget>[
                                Text(
                                  '$sign${gain.toStringAsFixed(1)} dB',
                                  style: TextStyle(
                                    color: eq.enabled
                                        ? DajovColors.cyanBright
                                        : DajovColors.textMuted,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Expanded(
                                  child: RotatedBox(
                                    quarterTurns: 3,
                                    child: SliderTheme(
                                      data: SliderTheme.of(context).copyWith(
                                        trackHeight: 4,
                                        thumbShape:
                                            const RoundSliderThumbShape(
                                          enabledThumbRadius: 7,
                                        ),
                                        overlayShape:
                                            const RoundSliderOverlayShape(
                                          overlayRadius: 14,
                                        ),
                                        activeTrackColor: DajovColors.cyan,
                                        inactiveTrackColor: DajovColors
                                            .textPrimary
                                            .withValues(alpha: 0.14),
                                        thumbColor: DajovColors.cyanBright,
                                      ),
                                      child: Slider(
                                        value: gain.clamp(
                                          DajovAudioEqConfig.minGainDb,
                                          DajovAudioEqConfig.maxGainDb,
                                        ),
                                        min: DajovAudioEqConfig.minGainDb,
                                        max: DajovAudioEqConfig.maxGainDb,
                                        onChanged: eq.enabled
                                            ? (double val) => unawaited(
                                                  notifier.setEqBandGain(
                                                    index,
                                                    val,
                                                  ),
                                                )
                                            : null,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  DajovAudioEqConfig.bandLabels[index],
                                  style: const TextStyle(
                                    color: DajovColors.textSecondary,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    TextButton.icon(
                      onPressed: () => unawaited(
                        notifier.selectEqPreset(DajovEqPresetId.studioClarity),
                      ),
                      icon: Icon(
                        Icons.restart_alt_rounded,
                        size: 18,
                        color: DajovColors.cyanBright,
                      ),
                      label: Text(
                        'Restaurar Nitidez Estudio',
                        style: TextStyle(
                          color: DajovColors.cyanBright,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text(
                        'Listo',
                        style: TextStyle(
                          color: DajovColors.textPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
