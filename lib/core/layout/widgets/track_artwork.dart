import 'package:cached_network_image/cached_network_image.dart';
import 'package:dajov/core/storage/persistent_cover_cache.dart';
import 'package:dajov/core/theme/dajov_colors.dart';
import 'package:dajov/features/player/domain/entities/dajov_track.dart';
import 'package:material_ui/material_ui.dart';

class TrackArtwork extends StatelessWidget {
  const TrackArtwork({
    super.key,
    required this.track,
    this.size = 52,
    this.borderRadius = 14,
    this.showAmbientGlow = false,
    this.showBorder = true,
    this.heroTag,
  });

  final DajovTrack track;
  final double size;
  final double borderRadius;
  final bool showAmbientGlow;
  final bool showBorder;
  final Object? heroTag;

  @override
  Widget build(BuildContext context) {
    final Color dominant = Color(track.dominantColorValue);
    final Color accent = Color(track.accentColorValue);
    final BorderRadius radius = BorderRadius.circular(borderRadius);

    final Widget fallbackArtwork = _GeometricCover(
      track: track,
      size: size,
      dominant: dominant,
      accent: accent,
    );

    final String? url = track.artworkUrl;
    final int cachePx = (size * MediaQuery.devicePixelRatioOf(context))
        .round()
        .clamp(64, 720);
    final ImageProvider<Object>? offlineCoverProvider =
        (url != null && url.isNotEmpty)
            ? PersistentCoverCache.getCachedFileProvider(url)
            : null;
    final Widget imageContent = url == null || url.isEmpty
        ? fallbackArtwork
        : offlineCoverProvider != null
            ? Image(
                image: ResizeImage(
                  offlineCoverProvider,
                  width: cachePx,
                  height: cachePx,
                ),
                width: size,
                height: size,
                fit: BoxFit.cover,
                gaplessPlayback: true,
                errorBuilder: (_, __, ___) => fallbackArtwork,
              )
            : CachedNetworkImage(
                imageUrl: url,
                width: size,
                height: size,
                memCacheWidth: cachePx,
                memCacheHeight: cachePx,
                fit: BoxFit.cover,
                placeholder: (_, __) => fallbackArtwork,
                errorWidget: (_, __, ___) => fallbackArtwork,
              );

    Widget frame = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: radius,
        border: showBorder
            ? Border.all(
                color: accent.withValues(alpha: 0.35),
                width: 1,
              )
            : null,
        boxShadow: showAmbientGlow
            ? <BoxShadow>[
                BoxShadow(
                  color: accent.withValues(alpha: 0.28),
                  blurRadius: size * 0.22,
                  spreadRadius: 1,
                  offset: const Offset(0, 10),
                ),
                BoxShadow(
                  color: dominant.withValues(alpha: 0.45),
                  blurRadius: size * 0.32,
                  offset: const Offset(0, 14),
                ),
              ]
            : const <BoxShadow>[
                BoxShadow(
                  color: Color(0x40000000),
                  blurRadius: 10,
                  offset: Offset(0, 4),
                ),
              ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: imageContent,
      ),
    );

    if (heroTag != null) {
      frame = Hero(tag: heroTag!, child: frame);
    }

    return frame;
  }
}

class _GeometricCover extends StatelessWidget {
  const _GeometricCover({
    required this.track,
    required this.size,
    required this.dominant,
    required this.accent,
  });

  final DajovTrack track;
  final double size;
  final Color dominant;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final bool isLarge = size >= 96;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            dominant,
            DajovColors.petrolDark,
            accent.withValues(alpha: 0.38),
          ],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          Positioned(
            right: -size * 0.22,
            top: -size * 0.22,
            child: Container(
              width: size * 0.72,
              height: size * 0.72,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: accent.withValues(alpha: 0.20),
              ),
            ),
          ),
          Positioned(
            left: -size * 0.16,
            bottom: -size * 0.18,
            child: Container(
              width: size * 0.54,
              height: size * 0.54,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: DajovColors.textPrimary.withValues(alpha: 0.12),
                  width: isLarge ? 2.0 : 1.0,
                ),
              ),
            ),
          ),
          Center(
            child: Icon(
              track.hasOfficialVideo
                  ? Icons.play_circle_outline_rounded
                  : Icons.graphic_eq_rounded,
              size: size * (isLarge ? 0.32 : 0.44),
              color: DajovColors.textPrimary.withValues(alpha: 0.88),
            ),
          ),
        ],
      ),
    );
  }
}
