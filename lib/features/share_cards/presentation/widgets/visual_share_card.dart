import 'package:dajov/core/layout/widgets/dajov_brand_logo.dart';
import 'package:dajov/core/layout/widgets/track_artwork.dart';
import 'package:dajov/core/theme/ambient_palette_provider.dart';
import 'package:dajov/core/theme/dajov_colors.dart';
import 'package:dajov/features/player/domain/entities/dajov_track.dart';
import 'package:dajov/features/share_cards/domain/entities/share_card_config.dart';
import 'package:material_ui/material_ui.dart';

class VisualShareCard extends StatelessWidget {
  const VisualShareCard({
    super.key,
    required this.boundaryKey,
    required this.track,
    required this.selectedLyrics,
    required this.palette,
    required this.themePreset,
    required this.aspectRatio,
    this.dedicationNote,
  });

  final GlobalKey boundaryKey;
  final DajovTrack track;
  final List<String> selectedLyrics;
  final AmbientPalette palette;
  final ShareCardThemePreset themePreset;
  final ShareCardAspectRatio aspectRatio;
  final String? dedicationNote;

  @override
  Widget build(BuildContext context) {
    final (Color startColor, Color midColor, Color accentColor) =
        _resolveColors();
    final bool isStory = aspectRatio == ShareCardAspectRatio.story9x16;

    return RepaintBoundary(
      key: boundaryKey,
      child: AspectRatio(
        aspectRatio: aspectRatio.ratio,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(28),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: <Color>[startColor, midColor, DajovColors.canvas],
              stops: const <double>[0.0, 0.52, 1.0],
            ),
            border: Border.all(
              color: accentColor.withValues(alpha: 0.42),
              width: 1.4,
            ),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: accentColor.withValues(alpha: 0.22),
                blurRadius: 28,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(27),
            child: Stack(
              fit: StackFit.expand,
              children: <Widget>[
                // Brillo ambiental superior derecho
                Positioned(
                  top: -70,
                  right: -60,
                  child: Container(
                    width: 210,
                    height: 210,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: <Color>[
                          accentColor.withValues(alpha: 0.32),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: EdgeInsets.all(isStory ? 24 : 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      // Encabezado con portada HD + título + artista
                      Row(
                        children: <Widget>[
                          TrackArtwork(
                            track: track,
                            size: isStory ? 68 : 62,
                            borderRadius: 15,
                            showAmbientGlow: false,
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  track.title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleMedium
                                      ?.copyWith(
                                        color: DajovColors.textPrimary,
                                        fontWeight: FontWeight.w800,
                                        height: 1.2,
                                      ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  track.artist,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodySmall
                                      ?.copyWith(
                                        color: DajovColors.textPrimary
                                            .withValues(alpha: 0.8),
                                        fontWeight: FontWeight.w600,
                                      ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const Spacer(),
                      // Fragmento de letra seleccionado
                      if (selectedLyrics.isNotEmpty) ...<Widget>[
                        Container(
                          padding: const EdgeInsets.only(left: 14),
                          decoration: BoxDecoration(
                            border: Border(
                              left: BorderSide(
                                color: accentColor,
                                width: 3.5,
                              ),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: selectedLyrics
                                .take(4)
                                .map(
                                  (String line) => Padding(
                                    padding: const EdgeInsets.only(bottom: 6),
                                    child: Text(
                                      line,
                                      maxLines: 3,
                                      overflow: TextOverflow.ellipsis,
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleLarge
                                          ?.copyWith(
                                            fontSize: isStory ? 21 : 18,
                                            color: DajovColors.textPrimary,
                                            fontWeight: FontWeight.w800,
                                            height: 1.28,
                                          ),
                                    ),
                                  ),
                                )
                                .toList(growable: false),
                          ),
                        ),
                      ] else ...<Widget>[
                        Text(
                          '“${track.title}”',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style:
                              Theme.of(context).textTheme.headlineSmall?.copyWith(
                                    color: DajovColors.textPrimary,
                                    fontWeight: FontWeight.w800,
                                  ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          track.album,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style:
                              Theme.of(context).textTheme.bodyMedium?.copyWith(
                                    color: accentColor,
                                  ),
                        ),
                      ],
                      if (dedicationNote != null &&
                          dedicationNote!.trim().isNotEmpty) ...<Widget>[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color:
                                DajovColors.petrolDark.withValues(alpha: 0.72),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: accentColor.withValues(alpha: 0.35),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Icon(
                                Icons.auto_awesome_rounded,
                                size: 13,
                                color: accentColor,
                              ),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  dedicationNote!.trim(),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context)
                                      .textTheme
                                      .labelSmall
                                      ?.copyWith(
                                        color: DajovColors.textPrimary,
                                      ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      const Spacer(),
                      // Pie de marca Dajov
                      Row(
                        children: <Widget>[
                          const Expanded(
                            child: DajovBrandLogo(size: 26, showWordmark: true),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: accentColor.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              'DAJOV CARD',
                              style: Theme.of(context)
                                  .textTheme
                                  .labelSmall
                                  ?.copyWith(
                                    color: accentColor,
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 1.0,
                                  ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  (Color, Color, Color) _resolveColors() {
    return switch (themePreset) {
      ShareCardThemePreset.ambient => (
          palette.dominant,
          palette.surfaceTint,
          palette.vibrant,
        ),
      ShareCardThemePreset.cyanDajov => (
          const Color(0xFF145664),
          DajovColors.petrol,
          DajovColors.cyan,
        ),
      ShareCardThemePreset.deepPetrol => (
          DajovColors.petrolHighlight,
          DajovColors.petrolDark,
          DajovColors.cyanBright,
        ),
      ShareCardThemePreset.obsidian => (
          const Color(0xFF161C20),
          const Color(0xFF0A0F12),
          DajovColors.cyan,
        ),
    };
  }
}
