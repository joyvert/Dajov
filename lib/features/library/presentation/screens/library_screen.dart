import 'dart:async';

import 'package:dajov/core/constants/app_breakpoints.dart';
import 'package:dajov/core/layout/widgets/track_artwork.dart';
import 'package:dajov/core/theme/dajov_colors.dart';
import 'package:dajov/core/theme/dajov_glass.dart';
import 'package:dajov/features/dedications/domain/entities/track_dedication.dart';
import 'package:dajov/features/dedications/presentation/providers/dedications_provider.dart';
import 'package:dajov/features/dedications/presentation/widgets/dedication_sheets.dart';
import 'package:dajov/features/library/domain/entities/dajov_album.dart';
import 'package:dajov/features/library/presentation/providers/albums_provider.dart';
import 'package:dajov/features/library/presentation/widgets/add_to_album_dialog.dart';
import 'package:dajov/features/library/presentation/widgets/album_cover_card.dart';
import 'package:dajov/features/library/presentation/widgets/album_detail_sheet.dart';
import 'package:dajov/features/library/presentation/widgets/create_album_dialog.dart';
import 'package:dajov/features/player/domain/entities/dajov_track.dart';
import 'package:dajov/features/player/presentation/providers/player_ui_provider.dart';
import 'package:dajov/features/profile/presentation/screens/google_auth_gate_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class LibraryScreen extends ConsumerWidget {
  const LibraryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AlbumsState albumsState = ref.watch(albumsProvider);
    final Map<String, TrackDedication> dedicationsMap =
        ref.watch(dedicationsProvider);
    final Set<String> favoriteIds = ref.watch(
      playerUiProvider.select((PlayerUiState s) => s.favoriteIds),
    );
    final List<DajovTrack> queue = ref.watch(
      playerUiProvider.select((PlayerUiState s) => s.queue),
    );
    final DajovTrack activeTrack = ref.watch(
      playerUiProvider.select((PlayerUiState s) => s.currentTrack),
    );

    final List<DajovTrack> favorites = queue
        .where((DajovTrack t) => favoriteIds.contains(t.id))
        .toList(growable: false);
    final List<TrackDedication> dedicationsList =
        dedicationsMap.values.toList(growable: false);

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final bool isMobile =
            constraints.maxWidth < AppBreakpoints.mobileMaxWidth;

        return ListView(
          physics: const BouncingScrollPhysics(),
          padding: EdgeInsets.fromLTRB(
            isMobile ? 16 : 28,
            isMobile ? 16 : 24,
            isMobile ? 16 : 28,
            24,
          ),
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Tu Biblioteca',
                        style: Theme.of(context).textTheme.headlineMedium,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Tus álbumes creados, favoritos HD y dedicatorias personales.',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: DajovColors.cyan,
                    foregroundColor: DajovColors.petrolDark,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
                  ),
                  onPressed: () => unawaited(showCreateAlbumDialog(context)),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: Text(isMobile ? 'Crear' : 'Crear álbum'),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: <Widget>[
                _SummaryStatCard(
                  icon: Icons.album_rounded,
                  title: 'Tus álbumes',
                  count: '${albumsState.userAlbums.length} creados',
                ),
                _SummaryStatCard(
                  icon: Icons.favorite_rounded,
                  title: 'Favoritos',
                  count: '${favorites.length} pistas',
                ),
                _SummaryStatCard(
                  icon: Icons.auto_awesome_rounded,
                  title: 'Dedicatorias',
                  count: '${dedicationsList.length} notas',
                ),
              ],
            ),
            const SizedBox(height: 26),
            Text(
              'Álbumes creados por ti',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            if (albumsState.userAlbums.isEmpty)
              DajovGlassContainer.panel(
                padding: const EdgeInsets.all(20),
                child: Row(
                  children: <Widget>[
                    const Icon(
                      Icons.library_add_rounded,
                      color: DajovColors.cyan,
                      size: 28,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Text(
                        'Todavía no has creado ningún álbum. Pulsa "Crear álbum" para agrupar tus canciones favoritas.',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ),
                  ],
                ),
              )
            else
              SizedBox(
                height: 238,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  itemCount: albumsState.userAlbums.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 14),
                  itemBuilder: (BuildContext context, int index) {
                    final DajovAlbum album = albumsState.userAlbums[index];
                    return AlbumCoverCard(
                      album: album,
                      width: 170,
                      onTap: () => unawaited(
                        showAlbumDetailModal(context, albumId: album.id),
                      ),
                      onPlayPressed: () {
                        if (album.tracks.isEmpty) {
                          unawaited(
                            showAlbumDetailModal(context, albumId: album.id),
                          );
                          return;
                        }
                        unawaited(
                          ref.read(playerUiProvider.notifier).selectTrack(
                                album.tracks.first,
                                queue: album.tracks,
                              ),
                        );
                      },
                    );
                  },
                ),
              ),
            const SizedBox(height: 26),
            Text(
              'Favoritos guardados',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            if (favorites.isEmpty)
              DajovGlassContainer.panel(
                padding: const EdgeInsets.all(20),
                child: Text(
                  'Aún no has marcado canciones como favoritas.',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              )
            else
              ...favorites.map(
                (DajovTrack track) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: InkWell(
                    onTap: () => unawaited(
                      ref.read(playerUiProvider.notifier).selectTrack(track),
                    ),
                    borderRadius: BorderRadius.circular(18),
                    child: DajovGlassContainer.panel(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        children: <Widget>[
                          TrackArtwork(
                            track: track,
                            size: 50,
                            borderRadius: 12,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  track.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleSmall
                                      ?.copyWith(
                                        color: track.id == activeTrack.id
                                            ? DajovColors.cyanBright
                                            : DajovColors.textPrimary,
                                      ),
                                ),
                                Text(
                                  track.artist,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: 'Añadir a un álbum',
                            onPressed: () => unawaited(
                              showAddToAlbumDialog(context, track: track),
                            ),
                            icon: const Icon(
                              Icons.playlist_add_rounded,
                              color: DajovColors.textSecondary,
                            ),
                          ),
                          IconButton(
                            onPressed: () => unawaited(() async {
                              final bool allowed = await requireCloudSignIn(
                                context,
                                actionDescription:
                                    'Inicia sesión para gestionar tus canciones favoritas.',
                              );
                              if (allowed) {
                                ref
                                    .read(playerUiProvider.notifier)
                                    .toggleFavorite(track.id);
                              }
                            }()),
                            icon: const Icon(
                              Icons.favorite_rounded,
                              color: DajovColors.cyan,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            if (dedicationsList.isNotEmpty) ...<Widget>[
              const SizedBox(height: 26),
              Text(
                'Dedicatorias ocultas',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              ...dedicationsList.map((TrackDedication item) {
                final DajovTrack matchedTrack = queue.firstWhere(
                  (DajovTrack t) => t.id == item.trackId,
                  orElse: () => DajovTrack(
                    id: item.trackId,
                    title: item.trackTitle,
                    artist: item.trackArtist,
                    album: 'Dedicatoria',
                    duration: Duration.zero,
                  ),
                );
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: InkWell(
                    onTap: () => unawaited(
                      showDedicationViewerSheet(
                        context,
                        track: matchedTrack,
                        dedication: item,
                      ),
                    ),
                    borderRadius: BorderRadius.circular(18),
                    child: DajovGlassContainer.panel(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: <Widget>[
                          Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: DajovColors.cyan.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(
                              Icons.auto_awesome_rounded,
                              color: DajovColors.cyanBright,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  item.trackTitle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.titleSmall
                                      ?.copyWith(color: DajovColors.textPrimary),
                                ),
                                Text(
                                  '“${item.message}”',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodySmall
                                      ?.copyWith(color: DajovColors.cyanBright),
                                ),
                              ],
                            ),
                          ),
                          const Icon(
                            Icons.chevron_right_rounded,
                            color: DajovColors.textSecondary,
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
            ],
          ],
        );
      },
    );
  }
}

class _SummaryStatCard extends StatelessWidget {
  const _SummaryStatCard({
    required this.icon,
    required this.title,
    required this.count,
  });

  final IconData icon;
  final String title;
  final String count;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 185,
      child: DajovGlassContainer.panel(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: <Widget>[
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: DajovColors.cyan.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: DajovColors.cyanBright, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                  Text(
                    count,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: DajovColors.textSecondary,
                        ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
