import 'dart:typed_data';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:dajov/core/constants/app_durations.dart';
import 'package:dajov/core/storage/persistent_cover_cache.dart';
import 'package:dajov/core/theme/dajov_colors.dart';
import 'package:dajov/features/library/domain/entities/dajov_album.dart';
import 'package:material_ui/material_ui.dart';

/// Caché LRU ligera de portadas subidas por el usuario (data URI → bytes) para
/// no decodificar Base64 en cada reconstrucción.
abstract final class AlbumCoverBytesCache {
  static final Map<String, Uint8List> _cache = <String, Uint8List>{};
  static const int _maxEntries = 32;

  static Uint8List? resolve(String dataUri) {
    final Uint8List? hit = _cache.remove(dataUri);
    if (hit != null) {
      _cache[dataUri] = hit;
      return hit;
    }
    try {
      final Uint8List bytes = UriData.parse(dataUri).contentAsBytes();
      if (_cache.length >= _maxEntries) {
        _cache.remove(_cache.keys.first);
      }
      _cache[dataUri] = bytes;
      return bytes;
    } catch (_) {
      return null;
    }
  }
}

class AlbumArtThumbnail extends StatelessWidget {
  const AlbumArtThumbnail({
    super.key,
    required this.album,
    this.size = 160,
    this.borderRadius = 14,
    this.showMixStrip = false,
  });

  final DajovAlbum album;
  final double size;
  final double borderRadius;
  final bool showMixStrip;

  @override
  Widget build(BuildContext context) {
    final Color accent = Color(album.accentColorValue);
    final Color dominant = Color(album.dominantColorValue);
    final String? coverUrl = album.effectiveCoverUrl;
    final BorderRadius radius = BorderRadius.circular(borderRadius);

    final Widget fallback = DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            dominant,
            DajovColors.petrolDark,
            accent.withValues(alpha: 0.42),
          ],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          Positioned(
            right: -size * 0.2,
            top: -size * 0.2,
            child: Container(
              width: size * 0.68,
              height: size * 0.68,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: accent.withValues(alpha: 0.22),
              ),
            ),
          ),
          Center(
            child: Icon(
              album.isUserCreated
                  ? Icons.album_rounded
                  : Icons.library_music_rounded,
              size: size * 0.34,
              color: DajovColors.textPrimary.withValues(alpha: 0.85),
            ),
          ),
        ],
      ),
    );

    final Uint8List? customBytes = album.hasCustomCoverImage
        ? AlbumCoverBytesCache.resolve(album.coverUrl!)
        : null;
    final int cachePx =
        (size * MediaQuery.devicePixelRatioOf(context)).round().clamp(64, 1024);
    final ImageProvider<Object>? offlineCoverProvider =
        (!album.hasCustomCoverImage && coverUrl != null && coverUrl.isNotEmpty)
            ? PersistentCoverCache.getCachedFileProvider(coverUrl)
            : null;

    final Widget image = customBytes != null
        ? Image.memory(
            customBytes,
            width: size,
            height: size,
            fit: BoxFit.cover,
            gaplessPlayback: true,
            cacheWidth: cachePx,
            errorBuilder: (_, __, ___) => fallback,
          )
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
                errorBuilder: (_, __, ___) => fallback,
              )
            : (coverUrl == null || album.hasCustomCoverImage)
                ? fallback
                : CachedNetworkImage(
                    imageUrl: coverUrl,
                    width: size,
                    height: size,
                    memCacheWidth: cachePx,
                    memCacheHeight: cachePx,
                    fit: BoxFit.cover,
                    placeholder: (_, __) => fallback,
                errorWidget: (_, __, ___) => fallback,
              );

    return SizedBox(
      width: size,
      height: size,
      child: ClipRRect(
        borderRadius: radius,
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            image,
            if (showMixStrip && album.badgeLabel != null) ...<Widget>[
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: 54,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: <Color>[
                        Colors.transparent,
                        DajovColors.canvas.withValues(alpha: 0.78),
                      ],
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 12,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  color: accent,
                  child: Text(
                    album.badgeLabel!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: DajovColors.petrolDark,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.2,
                        ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class AlbumCoverCard extends StatefulWidget {
  const AlbumCoverCard({
    super.key,
    required this.album,
    required this.onTap,
    required this.onPlayPressed,
    this.width = 176,
    this.showMixStrip = false,
  });

  final DajovAlbum album;
  final VoidCallback onTap;
  final VoidCallback onPlayPressed;
  final double width;
  final bool showMixStrip;

  @override
  State<AlbumCoverCard> createState() => _AlbumCoverCardState();
}

class _AlbumCoverCardState extends State<AlbumCoverCard> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final double coverSize = widget.width - 12;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: AppDurations.fast,
          curve: AppDurations.curveStandard,
          width: widget.width,
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: _isHovered
                ? DajovColors.textPrimary.withValues(alpha: 0.06)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Stack(
                children: <Widget>[
                  AlbumArtThumbnail(
                    album: widget.album,
                    size: coverSize,
                    borderRadius: 10,
                    showMixStrip: widget.showMixStrip,
                  ),
                  Positioned(
                    right: 8,
                    bottom: widget.showMixStrip ? 14 : 8,
                    child: IgnorePointer(
                      ignoring: !_isHovered,
                      child: AnimatedSlide(
                        duration: AppDurations.fast,
                        curve: AppDurations.curveStandard,
                        offset: _isHovered
                            ? Offset.zero
                            : const Offset(0, 0.25),
                        child: AnimatedOpacity(
                          duration: AppDurations.fast,
                          opacity: _isHovered ? 1.0 : 0.0,
                          child: Material(
                            color: Colors.transparent,
                            child: InkWell(
                              onTap: widget.onPlayPressed,
                              borderRadius: BorderRadius.circular(24),
                              child: Container(
                                width: 44,
                                height: 44,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: DajovColors.cyanGlowGradient,
                                  boxShadow: <BoxShadow>[
                                    BoxShadow(
                                      color: DajovColors.cyan
                                          .withValues(alpha: 0.45),
                                      blurRadius: 14,
                                      offset: const Offset(0, 4),
                                    ),
                                  ],
                                ),
                                child: const Icon(
                                  Icons.play_arrow_rounded,
                                  color: DajovColors.petrolDark,
                                  size: 28,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 11),
              Text(
                widget.album.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      color: DajovColors.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 3),
              Text(
                widget.album.subtitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: DajovColors.textSecondary,
                      height: 1.3,
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
