import 'dart:async';

import 'package:dajov/app/navigation/navigation_provider.dart';
import 'package:dajov/core/constants/app_breakpoints.dart';
import 'package:dajov/core/layout/widgets/track_artwork.dart';
import 'package:dajov/core/theme/dajov_colors.dart';
import 'package:dajov/core/theme/dajov_glass.dart';
import 'package:dajov/features/dedications/domain/entities/track_dedication.dart';
import 'package:dajov/features/dedications/presentation/providers/dedications_provider.dart';
import 'package:dajov/features/dedications/presentation/widgets/dedication_sheets.dart';
import 'package:dajov/features/home/presentation/providers/home_recommendations_provider.dart';
import 'package:dajov/features/library/domain/entities/dajov_album.dart';
import 'package:dajov/features/library/presentation/providers/albums_provider.dart';
import 'package:dajov/features/library/presentation/widgets/add_to_album_dialog.dart';
import 'package:dajov/features/library/presentation/widgets/album_cover_card.dart';
import 'package:dajov/features/library/presentation/widgets/album_detail_sheet.dart';
import 'package:dajov/features/library/presentation/widgets/create_album_dialog.dart';
import 'package:dajov/features/offline/presentation/providers/offline_downloads_provider.dart';
import 'package:dajov/features/player/domain/entities/dajov_track.dart';
import 'package:dajov/features/player/presentation/providers/player_ui_provider.dart';
import 'package:dajov/features/profile/presentation/screens/google_auth_gate_screen.dart';
import 'package:dajov/features/search/presentation/providers/search_providers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({super.key});

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen> {
  final ScrollController _scrollController = ScrollController();
  final GlobalKey _albumsSectionKey = GlobalKey();
  final GlobalKey _favoritesSectionKey = GlobalKey();
  final GlobalKey _dedicationsSectionKey = GlobalKey();

  LibrarySection? _highlightedSection;
  Timer? _highlightTimer;
  int _lastHandledFocusTick = 0;
  bool _favoritesExpanded = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final NavigationState nav = ref.read(navigationProvider);
      if (nav.focusedLibrarySection != null &&
          nav.librarySectionFocusTick != _lastHandledFocusTick) {
        _lastHandledFocusTick = nav.librarySectionFocusTick;
        _focusSection(nav.focusedLibrarySection!);
      }
    });
  }

  @override
  void dispose() {
    _highlightTimer?.cancel();
    _scrollController.dispose();
    super.dispose();
  }

  GlobalKey _keyForSection(LibrarySection section) {
    return switch (section) {
      LibrarySection.albums => _albumsSectionKey,
      LibrarySection.favorites => _favoritesSectionKey,
      LibrarySection.dedications => _dedicationsSectionKey,
    };
  }

  void _focusSection(LibrarySection section) {
    _highlightTimer?.cancel();
    setState(() {
      _highlightedSection = section;
      if (section == LibrarySection.favorites) {
        _favoritesExpanded = true;
      }
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final BuildContext? targetContext =
          _keyForSection(section).currentContext;
      if (targetContext != null) {
        unawaited(
          Scrollable.ensureVisible(
            targetContext,
            duration: const Duration(milliseconds: 440),
            curve: Curves.easeOutCubic,
            alignment: 0.04,
          ),
        );
      }
    });

    _highlightTimer = Timer(const Duration(milliseconds: 2600), () {
      if (mounted) {
        setState(() {
          _highlightedSection = null;
        });
      }
    });
  }

  Map<String, DajovTrack> _buildKnownTracksMap({
    required AlbumsState albumsState,
    required List<DajovTrack> queue,
    required DajovTrack activeTrack,
    required Map<String, DajovTrack> favoriteTracksById,
    required List<DajovTrack> recommendedTracks,
    required SearchState searchState,
  }) {
    final Map<String, DajovTrack> lookup = <String, DajovTrack>{};
    for (final DajovTrack t in DajovFeaturedCatalog.showcase) {
      lookup[t.id] = t;
    }
    for (final DajovAlbum album in albumsState.allAlbums) {
      for (final DajovTrack t in album.tracks) {
        lookup[t.id] = t;
      }
    }
    for (final DajovTrack t in albumsState.recentTracks) {
      lookup[t.id] = t;
    }
    for (final DajovTrack t in recommendedTracks) {
      lookup[t.id] = t;
    }
    for (final DajovTrack t in searchState.trendingTracks) {
      lookup[t.id] = t;
    }
    for (final DajovTrack t in searchState.results) {
      lookup[t.id] = t;
    }
    for (final DajovTrack t in queue) {
      lookup[t.id] = t;
    }
    lookup[activeTrack.id] = activeTrack;
    lookup.addAll(favoriteTracksById);
    return lookup;
  }

  List<DajovTrack> _resolveFavorites({
    required Set<String> favoriteIds,
    required Map<String, DajovTrack> knownTracks,
  }) {
    final List<DajovTrack> resolved = <DajovTrack>[];
    for (final String id in favoriteIds) {
      final DajovTrack? match = knownTracks[id];
      if (match != null) {
        resolved.add(match);
        continue;
      }
      final String? inferredVideoId = id.startsWith('yt-')
          ? id.substring(3)
          : (id.startsWith('yt_') ? id.substring(3) : null);
      resolved.add(
        DajovTrack(
          id: id,
          title: 'Canción favorita',
          artist: 'Dajov Cloud',
          album: 'Favoritos',
          duration: Duration.zero,
          videoId: inferredVideoId,
          artworkUrl: inferredVideoId != null
              ? 'https://i.ytimg.com/vi/$inferredVideoId/hqdefault.jpg'
              : null,
          hasOfficialVideo: inferredVideoId != null,
        ),
      );
    }
    return resolved;
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<int>(
      navigationProvider.select(
        (NavigationState s) => s.librarySectionFocusTick,
      ),
      (int? previous, int next) {
        if (next == _lastHandledFocusTick) return;
        _lastHandledFocusTick = next;
        final LibrarySection? target =
            ref.read(navigationProvider).focusedLibrarySection;
        if (target != null) {
          _focusSection(target);
        }
      },
    );

    final AlbumsState albumsState = ref.watch(albumsProvider);
    final Map<String, TrackDedication> dedicationsMap =
        ref.watch(dedicationsProvider);
    final Set<String> favoriteIds = ref.watch(
      playerUiProvider.select((PlayerUiState s) => s.favoriteIds),
    );
    final Map<String, DajovTrack> favoriteTracksById = ref.watch(
      playerUiProvider.select((PlayerUiState s) => s.favoriteTracksById),
    );
    final List<DajovTrack> queue = ref.watch(
      playerUiProvider.select((PlayerUiState s) => s.queue),
    );
    final DajovTrack activeTrack = ref.watch(
      playerUiProvider.select((PlayerUiState s) => s.currentTrack),
    );
    final List<DajovTrack> recommendedTracks = ref.watch(
      homeRecommendationsProvider.select(
        (HomeRecommendationsState s) => s.tracks,
      ),
    );
    final SearchState searchState = ref.watch(searchControllerProvider);
    final OfflineDownloadsState offlineState =
        ref.watch(offlineDownloadsProvider);

    final Map<String, DajovTrack> knownTracks = _buildKnownTracksMap(
      albumsState: albumsState,
      queue: queue,
      activeTrack: activeTrack,
      favoriteTracksById: favoriteTracksById,
      recommendedTracks: recommendedTracks,
      searchState: searchState,
    );
    final List<DajovTrack> favorites = _resolveFavorites(
      favoriteIds: favoriteIds,
      knownTracks: knownTracks,
    );
    final List<TrackDedication> dedicationsList =
        dedicationsMap.values.toList(growable: false);

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final bool isMobile =
            constraints.maxWidth < AppBreakpoints.mobileMaxWidth;

        return SingleChildScrollView(
          controller: _scrollController,
          physics: const BouncingScrollPhysics(),
          padding: EdgeInsets.fromLTRB(
            isMobile ? 16 : 28,
            isMobile ? 16 : 24,
            isMobile ? 16 : 28,
            32,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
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
                    isActive: _highlightedSection == LibrarySection.albums,
                    onTap: () => _focusSection(LibrarySection.albums),
                  ),
                  _SummaryStatCard(
                    icon: Icons.favorite_rounded,
                    title: 'Favoritos',
                    count: '${favorites.length} pistas',
                    isActive: _highlightedSection == LibrarySection.favorites,
                    onTap: () => _focusSection(LibrarySection.favorites),
                  ),
                  _SummaryStatCard(
                    icon: Icons.auto_awesome_rounded,
                    title: 'Dedicatorias',
                    count: '${dedicationsList.length} notas',
                    isActive:
                        _highlightedSection == LibrarySection.dedications,
                    onTap: () => _focusSection(LibrarySection.dedications),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              _LibrarySectionContainer(
                key: _albumsSectionKey,
                title: 'Álbumes creados por ti',
                isHighlighted: _highlightedSection == LibrarySection.albums,
                child: albumsState.userAlbums.isEmpty
                    ? DajovGlassContainer.panel(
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
                    : SizedBox(
                        height: 238,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          physics: const BouncingScrollPhysics(),
                          itemCount: albumsState.userAlbums.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(width: 14),
                          itemBuilder: (BuildContext context, int index) {
                            final DajovAlbum album =
                                albumsState.userAlbums[index];
                            return AlbumCoverCard(
                              album: album,
                              width: 170,
                              onTap: () => unawaited(
                                showAlbumDetailModal(
                                  context,
                                  albumId: album.id,
                                ),
                              ),
                              onPlayPressed: () {
                                if (album.tracks.isEmpty) {
                                  unawaited(
                                    showAlbumDetailModal(
                                      context,
                                      albumId: album.id,
                                    ),
                                  );
                                  return;
                                }
                                unawaited(
                                  ref
                                      .read(playerUiProvider.notifier)
                                      .selectTrack(
                                        album.tracks.first,
                                        queue: album.tracks,
                                      ),
                                );
                              },
                            );
                          },
                        ),
                      ),
              ),
              const SizedBox(height: 22),
              _LibrarySectionContainer(
                key: _favoritesSectionKey,
                title: 'Favoritos guardados',
                isHighlighted: _highlightedSection == LibrarySection.favorites,
                trailingAction: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    if (!kIsWeb && favorites.isNotEmpty)
                      TextButton.icon(
                        onPressed: () => unawaited(
                          ref
                              .read(offlineDownloadsProvider.notifier)
                              .downloadTracksBatch(favorites),
                        ),
                        icon: Icon(
                          favorites.every(
                            (DajovTrack t) =>
                                offlineState.isTrackDownloaded(t.id),
                          )
                              ? Icons.download_done_rounded
                              : Icons.download_for_offline_outlined,
                          size: 18,
                          color: DajovColors.cyanBright,
                        ),
                        label: Text(
                          favorites.every(
                            (DajovTrack t) =>
                                offlineState.isTrackDownloaded(t.id),
                          )
                              ? 'Offline listo'
                              : 'Descargar',
                          style: const TextStyle(color: DajovColors.cyanBright),
                        ),
                      ),
                    const SizedBox(width: 4),
                    FilledButton.tonalIcon(
                      style: FilledButton.styleFrom(
                        backgroundColor:
                            DajovColors.cyan.withValues(alpha: 0.16),
                        foregroundColor: DajovColors.cyanBright,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                          side: BorderSide(
                            color: DajovColors.cyan.withValues(alpha: 0.45),
                          ),
                        ),
                      ),
                      onPressed: () => setState(
                        () => _favoritesExpanded = !_favoritesExpanded,
                      ),
                      icon: AnimatedRotation(
                        turns: _favoritesExpanded ? 0.5 : 0.0,
                        duration: const Duration(milliseconds: 220),
                        child: const Icon(
                          Icons.keyboard_arrow_down_rounded,
                          size: 18,
                        ),
                      ),
                      label: Text(
                        _favoritesExpanded ? 'Ocultar' : 'Desplegar',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 12.5,
                        ),
                      ),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    InkWell(
                      onTap: () => setState(
                        () => _favoritesExpanded = !_favoritesExpanded,
                      ),
                      borderRadius: BorderRadius.circular(18),
                      child: DajovGlassContainer.panel(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                        child: Row(
                          children: <Widget>[
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: DajovColors.cyan.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              alignment: Alignment.center,
                              child: const Icon(
                                Icons.favorite_rounded,
                                color: DajovColors.cyan,
                                size: 22,
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    favorites.isEmpty
                                        ? '0 canciones guardadas'
                                        : (favorites.length == 1
                                            ? '1 canción guardada'
                                            : '${favorites.length} canciones guardadas'),
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleSmall
                                        ?.copyWith(
                                          color: DajovColors.textPrimary,
                                          fontWeight: FontWeight.w700,
                                        ),
                                  ),
                                  Text(
                                    _favoritesExpanded
                                        ? 'Toca Ocultar para contraer la lista'
                                        : 'Toca Desplegar para ver tus canciones guardadas',
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall
                                        ?.copyWith(
                                          color: DajovColors.textSecondary,
                                        ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    AnimatedCrossFade(
                      firstChild: const SizedBox.shrink(),
                      secondChild: Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: favorites.isEmpty
                            ? DajovGlassContainer.panel(
                                padding: const EdgeInsets.all(18),
                                child: Text(
                                  'Aún no has marcado canciones como favoritas. Toca el corazón en el reproductor para guardarlas aquí.',
                                  style: Theme.of(context).textTheme.bodyMedium,
                                ),
                              )
                            : Column(
                                children: favorites
                                    .map(
                                      (DajovTrack track) => Padding(
                                        padding:
                                            const EdgeInsets.only(bottom: 10),
                                        child: InkWell(
                                          onTap: () => unawaited(
                                            ref
                                                .read(playerUiProvider.notifier)
                                                .selectTrack(
                                                  track,
                                                  queue: favorites,
                                                ),
                                          ),
                                          borderRadius:
                                              BorderRadius.circular(18),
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
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .start,
                                                    children: <Widget>[
                                                      Text(
                                                        track.title,
                                                        maxLines: 1,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                        style: Theme.of(context)
                                                            .textTheme
                                                            .titleSmall
                                                            ?.copyWith(
                                                              color: track.id ==
                                                                      activeTrack
                                                                          .id
                                                                  ? DajovColors
                                                                      .cyanBright
                                                                  : DajovColors
                                                                      .textPrimary,
                                                            ),
                                                      ),
                                                      Text(
                                                        track.artist,
                                                        maxLines: 1,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                        style: Theme.of(context)
                                                            .textTheme
                                                            .bodySmall,
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                                if (!kIsWeb)
                                                  offlineState
                                                          .isTrackDownloading(
                                                    track.id,
                                                  )
                                                      ? Padding(
                                                          padding:
                                                              const EdgeInsets
                                                                  .all(10),
                                                          child: SizedBox(
                                                            width: 16,
                                                            height: 16,
                                                            child:
                                                                CircularProgressIndicator(
                                                              value: offlineState
                                                                  .progressForTrack(
                                                                track.id,
                                                              ),
                                                              strokeWidth: 2.2,
                                                              color: DajovColors
                                                                  .cyanBright,
                                                            ),
                                                          ),
                                                        )
                                                      : IconButton(
                                                          tooltip: offlineState
                                                                  .isTrackDownloaded(
                                                            track.id,
                                                          )
                                                              ? 'Disponible sin internet (toca para quitar)'
                                                              : 'Descargar para escuchar offline',
                                                          onPressed: () {
                                                            final OfflineDownloadsNotifier
                                                                dl = ref.read(
                                                              offlineDownloadsProvider
                                                                  .notifier,
                                                            );
                                                            if (offlineState
                                                                .isTrackDownloaded(
                                                              track.id,
                                                            )) {
                                                              unawaited(
                                                                dl.removeTrackDownload(
                                                                  track.id,
                                                                ),
                                                              );
                                                            } else {
                                                              unawaited(
                                                                dl.downloadTrack(
                                                                  track,
                                                                ),
                                                              );
                                                            }
                                                          },
                                                          icon: Icon(
                                                            offlineState
                                                                    .isTrackDownloaded(
                                                              track.id,
                                                            )
                                                                ? Icons
                                                                    .download_for_offline_rounded
                                                                : Icons
                                                                    .download_for_offline_outlined,
                                                            color: offlineState
                                                                    .isTrackDownloaded(
                                                              track.id,
                                                            )
                                                                ? DajovColors
                                                                    .cyanBright
                                                                : DajovColors
                                                                    .textSecondary,
                                                          ),
                                                        ),
                                                IconButton(
                                                  tooltip: 'Añadir a un álbum',
                                                  onPressed: () => unawaited(
                                                    showAddToAlbumDialog(
                                                      context,
                                                      track: track,
                                                    ),
                                                  ),
                                                  icon: const Icon(
                                                    Icons.playlist_add_rounded,
                                                    color: DajovColors
                                                        .textSecondary,
                                                  ),
                                                ),
                                                IconButton(
                                                  tooltip:
                                                      'Quitar de favoritos',
                                                  onPressed: () =>
                                                      unawaited(() async {
                                                    final bool allowed =
                                                        await requireCloudSignIn(
                                                      context,
                                                      actionDescription:
                                                          'Inicia sesión para gestionar tus canciones favoritas.',
                                                    );
                                                    if (allowed) {
                                                      ref
                                                          .read(
                                                            playerUiProvider
                                                                .notifier,
                                                          )
                                                          .toggleFavorite(
                                                            track.id,
                                                            track: track,
                                                          );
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
                                    )
                                    .toList(growable: false),
                              ),
                      ),
                      crossFadeState: _favoritesExpanded
                          ? CrossFadeState.showSecond
                          : CrossFadeState.showFirst,
                      duration: const Duration(milliseconds: 260),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 22),
              _LibrarySectionContainer(
                key: _dedicationsSectionKey,
                title: 'Dedicatorias ocultas',
                isHighlighted:
                    _highlightedSection == LibrarySection.dedications,
                child: dedicationsList.isEmpty
                    ? DajovGlassContainer.panel(
                        padding: const EdgeInsets.all(20),
                        child: Row(
                          children: <Widget>[
                            const Icon(
                              Icons.auto_awesome_rounded,
                              color: DajovColors.cyan,
                              size: 26,
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Text(
                                'Todavía no has escrito ninguna dedicatoria. Abre el reproductor y pulsa "Dedicar" en cualquier canción para guardar una nota especial.',
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                            ),
                          ],
                        ),
                      )
                    : Column(
                        children: dedicationsList.map((TrackDedication item) {
                          final String? inferredVideoId = item.trackId
                                  .startsWith('yt-')
                              ? item.trackId.substring(3)
                              : (item.trackId.startsWith('yt_')
                                  ? item.trackId.substring(3)
                                  : null);
                          final DajovTrack matchedTrack =
                              knownTracks[item.trackId] ??
                                  DajovTrack(
                                    id: item.trackId,
                                    title: item.trackTitle,
                                    artist: item.trackArtist,
                                    album: 'Dedicatoria',
                                    duration: Duration.zero,
                                    videoId: inferredVideoId,
                                    artworkUrl: inferredVideoId != null
                                        ? 'https://i.ytimg.com/vi/$inferredVideoId/hqdefault.jpg'
                                        : null,
                                    hasOfficialVideo: inferredVideoId != null,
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
                                    TrackArtwork(
                                      track: matchedTrack,
                                      size: 48,
                                      borderRadius: 12,
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: <Widget>[
                                          Text(
                                            item.trackTitle,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: Theme.of(context)
                                                .textTheme
                                                .titleSmall
                                                ?.copyWith(
                                                  color:
                                                      DajovColors.textPrimary,
                                                ),
                                          ),
                                          Text(
                                            'Para ${item.recipientName} • “${item.message}”',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: Theme.of(context)
                                                .textTheme
                                                .bodySmall
                                                ?.copyWith(
                                                  color: DajovColors.cyanBright,
                                                ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    if (matchedTrack.isStreamable)
                                      IconButton(
                                        tooltip: 'Reproducir canción dedicada',
                                        onPressed: () => unawaited(
                                          ref
                                              .read(playerUiProvider.notifier)
                                              .selectTrack(matchedTrack),
                                        ),
                                        icon: const Icon(
                                          Icons.play_circle_fill_rounded,
                                          color: DajovColors.cyanBright,
                                          size: 26,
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
                        }).toList(growable: false),
                      ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _LibrarySectionContainer extends StatelessWidget {
  const _LibrarySectionContainer({
    super.key,
    required this.title,
    required this.isHighlighted,
    required this.child,
    this.trailingAction,
  });

  final String title;
  final bool isHighlighted;
  final Widget child;
  final Widget? trailingAction;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
      padding: isHighlighted
          ? const EdgeInsets.all(14)
          : const EdgeInsets.symmetric(vertical: 2),
      decoration: BoxDecoration(
        color: isHighlighted
            ? DajovColors.cyan.withValues(alpha: 0.08)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: isHighlighted
              ? DajovColors.cyan.withValues(alpha: 0.65)
              : Colors.transparent,
          width: 1.4,
        ),
        boxShadow: isHighlighted
            ? <BoxShadow>[
                BoxShadow(
                  color: DajovColors.cyan.withValues(alpha: 0.16),
                  blurRadius: 20,
                  spreadRadius: 1,
                ),
              ]
            : const <BoxShadow>[],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        color: isHighlighted
                            ? DajovColors.cyanBright
                            : DajovColors.textPrimary,
                      ),
                ),
              ),
              if (trailingAction != null) trailingAction!,
              if (isHighlighted)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: DajovColors.cyan.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: DajovColors.cyan.withValues(alpha: 0.6),
                    ),
                  ),
                  child: Text(
                    'Seleccionado',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: DajovColors.cyanBright,
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

class _SummaryStatCard extends StatelessWidget {
  const _SummaryStatCard({
    required this.icon,
    required this.title,
    required this.count,
    required this.onTap,
    this.isActive = false,
  });

  final IconData icon;
  final String title;
  final String count;
  final VoidCallback onTap;
  final bool isActive;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 195,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: DajovGlassContainer(
            style: GlassStyle(
              blurSigma: 14,
              tintColor: isActive
                  ? DajovColors.cyan.withValues(alpha: 0.16)
                  : DajovColors.petrolElevated.withValues(alpha: 0.72),
              borderColor: isActive
                  ? DajovColors.cyan
                  : DajovColors.glassBorder,
              borderRadius: const BorderRadius.all(Radius.circular(18)),
            ),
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
                const Icon(
                  Icons.chevron_right_rounded,
                  size: 18,
                  color: DajovColors.cyanBright,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
