import 'package:cached_network_image/cached_network_image.dart';
import 'package:dajov/core/constants/app_durations.dart';
import 'package:dajov/core/theme/dajov_colors.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:palette_generator/palette_generator.dart';

@immutable
class AmbientPalette {
  const AmbientPalette({
    required this.dominant,
    required this.vibrant,
    required this.surfaceTint,
  });

  static AmbientPalette get dajovDefault => AmbientPalette(
    dominant: DajovColors.petrol,
    vibrant: DajovColors.cyan,
    surfaceTint: DajovColors.petrolDark,
  );

  final Color dominant;
  final Color vibrant;
  final Color surfaceTint;

  AmbientPalette copyWith({
    Color? dominant,
    Color? vibrant,
    Color? surfaceTint,
  }) {
    return AmbientPalette(
      dominant: dominant ?? this.dominant,
      vibrant: vibrant ?? this.vibrant,
      surfaceTint: surfaceTint ?? this.surfaceTint,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AmbientPalette &&
        other.dominant == dominant &&
        other.vibrant == vibrant &&
        other.surfaceTint == surfaceTint;
  }

  @override
  int get hashCode => Object.hash(dominant, vibrant, surfaceTint);
}

class AmbientPaletteNotifier extends Notifier<AmbientPalette> {
  static const int _maxCacheEntries = 40;
  final Map<String, AmbientPalette> _cache = <String, AmbientPalette>{};
  int _requestToken = 0;

  @override
  AmbientPalette build() => AmbientPalette.dajovDefault;

  void updateFromColors({
    required Color dominant,
    required Color vibrant,
  }) {
    _requestToken++;
    state = _composePalette(dominant: dominant, vibrant: vibrant);
  }

  Future<void> updateFromArtworkUrl(
    String? artworkUrl, {
    Color fallbackDominant = DajovColors.petrol,
    Color? fallbackVibrant,
  }) async {
    final Color effectiveFallbackVibrant = fallbackVibrant ?? DajovColors.cyan;
    final int currentToken = ++_requestToken;

    if (artworkUrl == null || artworkUrl.trim().isEmpty) {
      state = _composePalette(
        dominant: fallbackDominant,
        vibrant: effectiveFallbackVibrant,
      );
      return;
    }

    final AmbientPalette? cached = _cache[artworkUrl];
    if (cached != null) {
      state = cached;
      return;
    }

    // Transición inmediata hacia colores base mientras se extrae la paleta HD.
    state = _composePalette(
      dominant: fallbackDominant,
      vibrant: effectiveFallbackVibrant,
    );

    // En pruebas unitarias puras sin PaintingBinding inicializado, omitir decodificación.
    try {
      PaintingBinding.instance;
    } catch (_) {
      return;
    }

    try {
      final PaletteGenerator generator =
          await PaletteGenerator.fromImageProvider(
        CachedNetworkImageProvider(artworkUrl),
        size: const Size(120, 120),
        maximumColorCount: 16,
      );

      if (currentToken != _requestToken) {
        return;
      }

      final Color extractedDominant = generator.darkVibrantColor?.color ??
          generator.dominantColor?.color ??
          generator.darkMutedColor?.color ??
          fallbackDominant;
      final Color extractedVibrant = generator.vibrantColor?.color ??
          generator.lightVibrantColor?.color ??
          effectiveFallbackVibrant;

      final AmbientPalette palette = _composePalette(
        dominant: extractedDominant,
        vibrant: extractedVibrant,
      );

      if (_cache.length >= _maxCacheEntries) {
        _cache.remove(_cache.keys.first);
      }
      _cache[artworkUrl] = palette;
      state = palette;
    } catch (_) {
      if (currentToken == _requestToken) {
        state = _composePalette(
          dominant: fallbackDominant,
          vibrant: effectiveFallbackVibrant,
        );
      }
    }
  }

  void reset() {
    _requestToken++;
    state = AmbientPalette.dajovDefault;
  }

  AmbientPalette _composePalette({
    required Color dominant,
    required Color vibrant,
  }) {
    final Color surfaceTint =
        Color.lerp(dominant, DajovColors.petrolDark, 0.55) ??
            DajovColors.petrolDark;
    return AmbientPalette(
      dominant: dominant,
      vibrant: vibrant,
      surfaceTint: surfaceTint,
    );
  }
}

final NotifierProvider<AmbientPaletteNotifier, AmbientPalette>
    ambientPaletteProvider =
    NotifierProvider<AmbientPaletteNotifier, AmbientPalette>(
  AmbientPaletteNotifier.new,
);

class AmbientBackdrop extends ConsumerWidget {
  const AmbientBackdrop({
    super.key,
    this.intensity = 1.0,
    this.canvasOpacity = 1.0,
  });

  final double intensity;
  final double canvasOpacity;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AmbientPalette palette = ref.watch(ambientPaletteProvider);
    final double clampedIntensity = intensity.clamp(0.0, 1.0);
    final double clampedCanvasOpacity = canvasOpacity.clamp(0.0, 1.0);
    final Color baseCanvas =
        DajovColors.canvas.withValues(alpha: clampedCanvasOpacity);

    return RepaintBoundary(
      child: IgnorePointer(
        child: AnimatedContainer(
          duration: AppDurations.ambient,
          curve: AppDurations.curveStandard,
          decoration: BoxDecoration(
            color: clampedCanvasOpacity >= 1.0 ? DajovColors.canvas : null,
            gradient: RadialGradient(
              center: const Alignment(-0.45, -0.55),
              radius: 1.25,
              colors: <Color>[
                Color.lerp(
                      baseCanvas,
                      palette.vibrant,
                      0.24 * clampedIntensity,
                    ) ??
                    baseCanvas,
                Color.lerp(
                      baseCanvas,
                      palette.dominant,
                      0.52 * clampedIntensity,
                    ) ??
                    baseCanvas,
                Color.lerp(
                      baseCanvas,
                      palette.surfaceTint,
                      0.42 * clampedIntensity,
                    ) ??
                    baseCanvas,
                baseCanvas,
              ],
              stops: const <double>[0.0, 0.34, 0.68, 1.0],
            ),
          ),
        ),
      ),
    );
  }
}
