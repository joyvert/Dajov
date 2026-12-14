import 'dart:async';

import 'package:dajov/app/navigation/navigation_provider.dart';
import 'package:dajov/core/layout/widgets/track_artwork.dart';
import 'package:dajov/core/theme/dajov_colors.dart';
import 'package:dajov/core/theme/dajov_glass.dart';
import 'package:dajov/core/utils/duration_formatter.dart';
import 'package:dajov/features/library/domain/entities/dajov_album.dart';
import 'package:dajov/features/library/presentation/providers/albums_provider.dart';
import 'package:dajov/features/library/presentation/widgets/album_cover_card.dart';
import 'package:dajov/features/player/domain/entities/dajov_track.dart';
import 'package:dajov/features/player/presentation/providers/player_ui_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

Future<void> showAlbumDetailModal(
  BuildContext context, {
  required String albumId,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (BuildContext sheetContext) {
      return FractionallySizedBox(
        heightFactor: 0.88,
        child: _AlbumDetailSheet(albumId: albumId),
      );
    },
  );
}

class _AlbumDetailSheet extends ConsumerWidget {
  const _AlbumDetailSheet({required this.albumId});

  final String albumId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AlbumsState albumsState = ref.watch(albumsProvider);
    final DajovAlbum? album = albumsState.allAlbums
        .cast<DajovAlbum?>()
        .firstWhere(
          (DajovAlbum? item) => item?.id == albumId,
          orElse: () => null,
        );

    if (album == null) {
      return const SizedBox.shrink();
    }

    final DajovTrack activeTrack = ref.watch(
      playerUiProvider.select((PlayerUiState s) => s.currentTrack),
    );
    final bool isPlaying = ref.watch(
      playerUiProvider.select((PlayerUiState s) => s.isPlaying),
    );
    final Color accent = Color(album.accentColorValue);
    final Color dominant = Color(album.dominantColorValue);

    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: DajovColors.canvas,
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[
              dominant.withValues(alpha: 0.92),
              DajovColors.petrolDark,
              DajovColors.canvas,
            ],
            stops: const <double>[0.0, 0.35, 1.0],
          ),
          border: const Border(
            top: BorderSide(color: DajovColors.glassBorder),
          ),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            children: <Widget>[
              const SizedBox(height: 10),
              Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: DajovColors.textPrimary.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 16, 12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: <Widget>[
                    AlbumArtThumbnail(
                      album: album,
                      size: 112,
                      borderRadius: 18,
                      showMixStrip: album.category == AlbumCategory.mix,
                    ),
                    const SizedBox(width: 18),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            album.isUserCreated
                                ? 'TU ÁLBUM'
                                : (album.category == AlbumCategory.mix
                                    ? 'MIX PERSONALIZADO'
                                    : 'ÁLBUM RECOMENDADO'),
                            style: Theme.of(context)
                                .textTheme
                                .labelSmall
                                ?.copyWith(
                                  color: accent,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 1.2,
                                ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            album.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.headlineSmall,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            album.description.isNotEmpty
                                ? album.description
                                : album.subtitle,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                  color: DajovColors.textSecondary,
                                ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            '${album.tracks.length} pistas',
                            style: Theme.of(context).textTheme.labelMedium,
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Cerrar',
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  children: <Widget>[
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: DajovColors.cyan,
                        foregroundColor: DajovColors.petrolDark,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 12,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(24),
                        ),
                      ),
                      onPressed: album.tracks.isEmpty
                          ? null
                          : () {
                              unawaited(
                                ref
                                    .read(playerUiProvider.notifier)
                                    .selectTrack(
                                      album.tracks.first,
                                      queue: album.tracks,
                                    ),
                              );
                            },
                      icon: const Icon(Icons.play_arrow_rounded),
                      label: const Text('Reproducir'),
                    ),
                    const SizedBox(width: 10),
                    if (album.isUserCreated) ...<Widget>[
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: DajovColors.error,
                          side: BorderSide(
                            color: DajovColors.error.withValues(alpha: 0.45),
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(24),
                          ),
                        ),
                        onPressed: () async {
                          await ref
                              .read(albumsProvider.notifier)
                              .deleteAlbum(album.id);
                          if (context.mounted) {
                            Navigator.of(context).pop();
                          }
                        },
                        icon: const Icon(Icons.delete_outline_rounded, size: 18),
                        label: const Text('Eliminar'),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),
              const Divider(color: DajovColors.hairlineBorder, height: 1),
              Expanded(
                child: album.tracks.isEmpty
                    ? Center(
                        child: DajovGlassContainer.panel(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              const Icon(
                                Icons.music_note_rounded,
                                size: 36,
                                color: DajovColors.cyan,
                              ),
                              const SizedBox(height: 10),
                              Text(
                                'Este álbum aún no tiene pistas',
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Usa el botón "+" en cualquier canción para añadirla aquí.',
                                textAlign: TextAlign.center,
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.all(16),
                        itemCount: album.tracks.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (BuildContext context, int index) {
                          final DajovTrack track = album.tracks[index];
                          final bool isCurrent = track.id == activeTrack.id;

                          return InkWell(
                            onTap: () => unawaited(
                              ref.read(playerUiProvider.notifier).selectTrack(
                                    track,
                                    queue: album.tracks,
                                  ),
                            ),
                            borderRadius: BorderRadius.circular(14),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 9,
                              ),
                              decoration: BoxDecoration(
                                color: isCurrent
                                    ? DajovColors.cyan.withValues(alpha: 0.14)
                                    : DajovColors.petrolDark
                                        .withValues(alpha: 0.45),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: isCurrent
                                      ? DajovColors.cyan
                                      : DajovColors.hairlineBorder,
                                ),
                              ),
                              child: Row(
                                children: <Widget>[
                                  SizedBox(
                                    width: 24,
                                    child: Text(
                                      '${index + 1}',
                                      textAlign: TextAlign.center,
                                      style: Theme.of(context)
                                          .textTheme
                                          .labelMedium
                                          ?.copyWith(
                                            color: isCurrent
                                                ? DajovColors.cyanBright
                                                : DajovColors.textMuted,
                                          ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  TrackArtwork(
                                    track: track,
                                    size: 46,
                                    borderRadius: 10,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: <Widget>[
                                        Text(
                                          track.title,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: Theme.of(context)
                                              .textTheme
                                              .titleSmall
                                              ?.copyWith(
                                                color: isCurrent
                                                    ? DajovColors.cyanBright
                                                    : DajovColors.textPrimary,
                                              ),
                                        ),
                                        Text(
                                          track.artist,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodySmall,
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (track.hasOfficialVideo)
                                    IconButton(
                                      tooltip: 'Ver en Video HD',
                                      visualDensity: VisualDensity.compact,
                                      onPressed: () {
                                        Navigator.of(context).pop();
                                        unawaited(
                                          ref
                                              .read(playerUiProvider.notifier)
                                              .selectTrack(
                                                track,
                                                queue: album.tracks,
                                                preferredMode:
                                                    PlaybackMode.video,
                                              ),
                                        );
                                        ref
                                            .read(navigationProvider.notifier)
                                            .setPlayerExpanded(true);
                                      },
                                      icon: const Icon(
                                        Icons.videocam_rounded,
                                        size: 18,
                                        color: DajovColors.cyan,
                                      ),
                                    ),
                                  Text(
                                    DurationFormatter.format(track.duration),
                                    style:
                                        Theme.of(context).textTheme.labelSmall,
                                  ),
                                  if (album.isUserCreated)
                                    IconButton(
                                      tooltip: 'Quitar del álbum',
                                      visualDensity: VisualDensity.compact,
                                      onPressed: () => unawaited(
                                        ref
                                            .read(albumsProvider.notifier)
                                            .removeTrackFromAlbum(
                                              albumId: album.id,
                                              trackId: track.id,
                                            ),
                                      ),
                                      icon: const Icon(
                                        Icons.remove_circle_outline_rounded,
                                        size: 18,
                                        color: DajovColors.textMuted,
                                      ),
                                    )
                                  else if (isCurrent && isPlaying)
                                    const Padding(
                                      padding: EdgeInsets.only(left: 8),
                                      child: Icon(
                                        Icons.equalizer_rounded,
                                        size: 18,
                                        color: DajovColors.cyan,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
