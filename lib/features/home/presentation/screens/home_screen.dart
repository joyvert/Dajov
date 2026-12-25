import 'dart:async';

import 'package:dajov/core/constants/app_breakpoints.dart';
import 'package:dajov/core/layout/widgets/dajov_brand_logo.dart';
import 'package:dajov/core/layout/widgets/track_artwork.dart';
import 'package:dajov/core/theme/dajov_colors.dart';
import 'package:dajov/core/theme/dajov_glass.dart';
import 'package:dajov/core/utils/duration_formatter.dart';
import 'package:dajov/features/home/presentation/providers/home_recommendations_provider.dart';
import 'package:dajov/features/home/presentation/widgets/lava_welcome_card.dart';
import 'package:dajov/features/library/domain/entities/dajov_album.dart';
import 'package:dajov/features/library/presentation/providers/albums_provider.dart';
import 'package:dajov/features/library/presentation/widgets/add_to_album_dialog.dart';
import 'package:dajov/features/library/presentation/widgets/album_cover_card.dart';
import 'package:dajov/features/library/presentation/widgets/album_detail_sheet.dart';
import 'package:dajov/features/library/presentation/widgets/create_album_dialog.dart';
import 'package:dajov/features/player/domain/entities/dajov_track.dart';
import 'package:dajov/features/player/presentation/providers/player_ui_provider.dart';
import 'package:dajov/features/profile/presentation/providers/auth_profile_provider.dart';
import 'package:dajov/features/profile/presentation/widgets/profile_auth_sheet.dart';
import 'package:dajov/features/search/presentation/providers/search_providers.dart';
import 'package:dajov/features/wrapped/presentation/widgets/wrapped_home_banner.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  static const List<String> _feedFilters = <String>[
    'Todo',
    'Urbano',
    'Pop',
    'Rock',
    'Electrónica',
    'Hip-Hop',
    'Latino',
    'Clásicos',
    'Tus álbumes',
  ];

  String _selectedFilter = 'Todo';

  void _selectFilter(String label) {
    final bool sameGenre = _selectedFilter == label;
    setState(() => _selectedFilter = label);
    if (label != 'Tus álbumes') {
      unawaited(
        ref.read(homeRecommendationsProvider.notifier).refresh(
              genre: label,
              forceFresh: sameGenre,
            ),
      );
    }
  }

  void _playAlbum(DajovAlbum album) {
    if (album.tracks.isEmpty) {
      unawaited(showAlbumDetailModal(context, albumId: album.id));
      return;
    }
    unawaited(
      ref.read(playerUiProvider.notifier).selectTrack(
            album.tracks.first,
            queue: album.tracks,
          ),
    );
  }

  Future<void> _openCreateAlbum() async {
    final DajovAlbum? created = await showCreateAlbumDialog(context);
    if (created != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: DajovColors.petrolElevated,
          content: Text(
            'Álbum "${created.title}" creado.',
            style: const TextStyle(color: DajovColors.textPrimary),
          ),
        ),
      );
    }
  }

  String _desktopGreeting(String rawName) {
    final int hour = DateTime.now().hour;
    final String salutation = hour < 12
        ? '¡Buenos días'
        : (hour < 19 ? '¡Bienvenido' : '¡Buenas noches');
    final String clean = rawName.trim();
    if (clean.isEmpty || clean.toLowerCase() == 'invitado') {
      return '$salutation a Dajov!';
    }
    return '$salutation, ${clean.split(' ').first}!';
  }

  @override
  Widget build(BuildContext context) {
    final AlbumsState albumsState = ref.watch(albumsProvider);
    final HomeRecommendationsState recState =
        ref.watch(homeRecommendationsProvider);
    final String userName = ref.watch(
      authProfileProvider.select(
        (AuthProfileState s) => s.profile.displayName,
      ),
    );
    final DajovTrack activeTrack = ref.watch(
      playerUiProvider.select((PlayerUiState s) => s.currentTrack),
    );
    final bool isPlaying = ref.watch(
      playerUiProvider.select((PlayerUiState s) => s.isPlaying),
    );
    final bool isLoadingTrending = ref.watch(
      searchControllerProvider.select((SearchState s) => s.isLoadingTrending),
    );

    final bool isAll = _selectedFilter == 'Todo';
    final bool isOnlyMine = _selectedFilter == 'Tus álbumes';

    final List<DajovAlbum> staticFilteredMixes = isAll
        ? albumsState.dailyMixes
        : albumsState.dailyMixes
            .where((DajovAlbum a) => a.genre == _selectedFilter)
            .toList(growable: false);

    final List<DajovAlbum> filteredMixes = <DajovAlbum>[
      ...staticFilteredMixes,
      if (!isOnlyMine && recState.activeGenre == _selectedFilter)
        ...recState.dynamicMixes,
    ];

    final List<DajovAlbum> staticFilteredAlbums = isAll
        ? albumsState.recommendedAlbums
        : albumsState.recommendedAlbums
            .where((DajovAlbum a) => a.genre == _selectedFilter)
            .toList(growable: false);

    final List<DajovAlbum> filteredAlbums = <DajovAlbum>[
      ...staticFilteredAlbums,
      if (!isOnlyMine && recState.activeGenre == _selectedFilter)
        ...recState.dynamicAlbums,
    ];

    final List<DajovTrack> liveTracks =
        (isAll || recState.activeGenre == _selectedFilter)
            ? recState.tracks
            : const <DajovTrack>[];

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final bool isMobile =
            constraints.maxWidth < AppBreakpoints.mobileMaxWidth;
        final double hPad = isMobile ? 16 : 24;
        final double cardWidth = isMobile ? 156 : 176;
        final double carouselHeight = cardWidth + 68;

        // Grilla superior adaptable según el ancho real disponible de la columna central.
        final int quickGridCols = constraints.maxWidth >= 860
            ? 3
            : (constraints.maxWidth >= 500 ? 2 : 1);
        final int exploreTrackCols = constraints.maxWidth >= 1060
            ? 4
            : (constraints.maxWidth >= 760
                ? 3
                : (constraints.maxWidth >= 480 ? 2 : 1));
        final int youtubeSongCardCols = constraints.maxWidth >= 1140
            ? 5
            : (constraints.maxWidth >= 860
                ? 4
                : (constraints.maxWidth >= 560 ? 3 : 2));
        final int genreBannerCols = constraints.maxWidth >= 980
            ? 4
            : (constraints.maxWidth >= 560 ? 2 : 2);

        final List<DajovAlbum> quickShortcuts = <DajovAlbum>[
          ...albumsState.userAlbums.take(2),
          ...albumsState.dailyMixes,
        ].take(6).toList(growable: false);

        return CustomScrollView(
          physics: const BouncingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics(),
          ),
          slivers: <Widget>[
            SliverPadding(
              padding: EdgeInsets.fromLTRB(hPad, isMobile ? 14 : 20, hPad, 32),
              sliver: SliverList.list(
                children: <Widget>[
                  if (isMobile) ...<Widget>[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: <Widget>[
                        Expanded(
                          child: Row(
                            children: <Widget>[
                              const AccountAvatarButton(size: 38),
                              const SizedBox(width: 10),
                              const DajovBrandLogo(
                                size: 30,
                                showWordmark: false,
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: <Widget>[
                                    Text(
                                      'DAJOV',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium
                                          ?.copyWith(
                                            color: DajovColors.textPrimary,
                                            fontWeight: FontWeight.w800,
                                            letterSpacing: 2.0,
                                          ),
                                    ),
                                    Text(
                                      'HD AUDIO & VIDEO',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: Theme.of(context)
                                          .textTheme
                                          .labelSmall
                                          ?.copyWith(
                                            color: DajovColors.cyan,
                                            fontSize: 9.5,
                                            letterSpacing: 1.0,
                                            fontWeight: FontWeight.w700,
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        _CreateAlbumPillButton(
                          compact: true,
                          onPressed: _openCreateAlbum,
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    ClipRect(
                      child: ShaderMask(
                        shaderCallback: (Rect rect) {
                          return const LinearGradient(
                            begin: Alignment.centerLeft,
                            end: Alignment.centerRight,
                            colors: <Color>[
                              Colors.white,
                              Colors.white,
                              Colors.transparent,
                            ],
                            stops: <double>[0.0, 0.92, 1.0],
                          ).createShader(rect);
                        },
                        blendMode: BlendMode.dstIn,
                        child: SingleChildScrollView(
                          clipBehavior: Clip.hardEdge,
                          scrollDirection: Axis.horizontal,
                          physics: const BouncingScrollPhysics(),
                          padding: const EdgeInsets.only(right: 20),
                          child: Row(
                            children: _feedFilters.map((String label) {
                              return Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: _FilterPill(
                                  label: label,
                                  selected: _selectedFilter == label,
                                  onTap: () => _selectFilter(label),
                                ),
                              );
                            }).toList(growable: false),
                          ),
                        ),
                      ),
                    ),
                  ] else ...<Widget>[
                    // Cabecera superior de Escritorio/Tablet separada de los filtros
                    // para evitar cualquier recorte o superposición en ventanas medianas.
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Text(
                                _desktopGreeting(userName),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context)
                                    .textTheme
                                    .headlineSmall
                                    ?.copyWith(
                                      color: DajovColors.textPrimary,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: -0.3,
                                    ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Audio de alta fidelidad y videoclips 1080p HD al instante',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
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
                        const SizedBox(width: 12),
                        _CreateAlbumPillButton(
                          compact: constraints.maxWidth < 640,
                          onPressed: _openCreateAlbum,
                        ),
                        const SizedBox(width: 10),
                        const AccountAvatarButton(size: 38),
                      ],
                    ),
                    const SizedBox(height: 14),
                    // Píldoras de género fluidas con Wrap: 100% visibles sin cortarse ni superponerse.
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _feedFilters.map((String label) {
                        return _FilterPill(
                          label: label,
                          selected: _selectedFilter == label,
                          onTap: () => _selectFilter(label),
                        );
                      }).toList(growable: false),
                    ),
                  ],
                  const SizedBox(height: 18),

                  if (!isAll && !isOnlyMine) ...<Widget>[
                    // Vista dedicada por género (estilo YouTube / YouTube Music):
                    // decenas de canciones individuales al frente ocupando el 100% del ancho.
                    _GenreDiscoveryHeader(
                      genre: _selectedFilter,
                      trackCount: liveTracks.length,
                      isRefreshing: recState.isRefreshing,
                      compact: isMobile,
                      onPlayAll: liveTracks.isEmpty
                          ? null
                          : () => unawaited(
                                ref
                                    .read(playerUiProvider.notifier)
                                    .selectTrack(
                                      liveTracks.first,
                                      queue: liveTracks,
                                    ),
                              ),
                      onRefreshFresh: recState.isRefreshing
                          ? null
                          : () => unawaited(
                                ref
                                    .read(
                                      homeRecommendationsProvider.notifier,
                                    )
                                    .refresh(
                                      genre: _selectedFilter,
                                      forceFresh: true,
                                    ),
                              ),
                    ),
                    const SizedBox(height: 16),
                    if (liveTracks.isEmpty && recState.isRefreshing)
                      GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: youtubeSongCardCols,
                          mainAxisSpacing: 14,
                          crossAxisSpacing: 14,
                          childAspectRatio: 0.77,
                        ),
                        itemCount: youtubeSongCardCols * 2,
                        itemBuilder: (BuildContext context, int index) {
                          return const _LoadingSongGridPlaceholder();
                        },
                      )
                    else if (liveTracks.isNotEmpty) ...<Widget>[
                      GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: youtubeSongCardCols,
                          mainAxisSpacing: 14,
                          crossAxisSpacing: 14,
                          childAspectRatio: 0.77,
                        ),
                        itemCount: liveTracks.length,
                        itemBuilder: (BuildContext context, int index) {
                          final DajovTrack track = liveTracks[index];
                          final bool isCurrent = track.id == activeTrack.id;
                          return _MobileSongGridCard(
                            track: track,
                            isCurrent: isCurrent,
                            isPlaying: isCurrent && isPlaying,
                            onTap: () => unawaited(
                              ref.read(playerUiProvider.notifier).selectTrack(
                                    track,
                                    queue: liveTracks,
                                  ),
                            ),
                            onAddToAlbum: () => unawaited(
                              showAddToAlbumDialog(context, track: track),
                            ),
                          );
                        },
                      ),
                      if (liveTracks.length < 120) ...<Widget>[
                        const SizedBox(height: 16),
                        Center(
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: DajovColors.cyanBright,
                              side: BorderSide(
                                color: DajovColors.cyan.withValues(alpha: 0.5),
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 22,
                                vertical: 11,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(22),
                              ),
                            ),
                            onPressed: recState.isLoadingMore
                                ? null
                                : () => unawaited(
                                      ref
                                          .read(
                                            homeRecommendationsProvider
                                                .notifier,
                                          )
                                          .loadMore(),
                                    ),
                            icon: recState.isLoadingMore
                                ? SizedBox(
                                    width: 15,
                                    height: 15,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: DajovColors.cyanBright,
                                    ),
                                  )
                                : const Icon(
                                    Icons.auto_awesome_rounded,
                                    size: 17,
                                  ),
                            label: Text(
                              recState.isLoadingMore
                                  ? 'Extrayendo más de $_selectedFilter...'
                                  : 'Cargar más canciones de $_selectedFilter',
                            ),
                          ),
                        ),
                      ],
                    ],
                  ] else if (isMobile) ...<Widget>[
                    // Móvil («Todo» o «Tus álbumes»): tarjeta fluida + canciones 2 por línea
                    LavaWelcomeCard(
                      compact: true,
                      userName: userName,
                      isRefreshing: recState.isRefreshing,
                      onShuffleDiscover: () => unawaited(
                        ref
                            .read(homeRecommendationsProvider.notifier)
                            .refresh(forceFresh: true),
                      ),
                    ),
                    const WrappedHomeBanner(compact: true),
                    if (!isOnlyMine && liveTracks.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 18),
                      _SectionHeader(
                        title: 'Recomendadas para ti',
                        actionLabel:
                            recState.isRefreshing ? 'Mezclando...' : 'Mezclar',
                        onAction: recState.isRefreshing
                            ? null
                            : () => unawaited(
                                  ref
                                      .read(
                                        homeRecommendationsProvider.notifier,
                                      )
                                      .refresh(forceFresh: true),
                                ),
                      ),
                      const SizedBox(height: 12),
                      GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          mainAxisSpacing: 12,
                          crossAxisSpacing: 12,
                          childAspectRatio: 0.77,
                        ),
                        itemCount: liveTracks.length,
                        itemBuilder: (BuildContext context, int index) {
                          final DajovTrack track = liveTracks[index];
                          final bool isCurrent = track.id == activeTrack.id;
                          return _MobileSongGridCard(
                            track: track,
                            isCurrent: isCurrent,
                            isPlaying: isCurrent && isPlaying,
                            onTap: () => unawaited(
                              ref.read(playerUiProvider.notifier).selectTrack(
                                    track,
                                    queue: liveTracks,
                                  ),
                            ),
                            onAddToAlbum: () => unawaited(
                              showAddToAlbumDialog(context, track: track),
                            ),
                          );
                        },
                      ),
                      if (liveTracks.length < 120) ...<Widget>[
                        const SizedBox(height: 14),
                        Center(
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: DajovColors.cyanBright,
                              side: BorderSide(
                                color: DajovColors.cyan.withValues(alpha: 0.5),
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 20,
                                vertical: 10,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(22),
                              ),
                            ),
                            onPressed: recState.isLoadingMore
                                ? null
                                : () => unawaited(
                                      ref
                                          .read(
                                            homeRecommendationsProvider
                                                .notifier,
                                          )
                                          .loadMore(),
                                    ),
                            icon: recState.isLoadingMore
                                ? SizedBox(
                                    width: 14,
                                    height: 14,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: DajovColors.cyanBright,
                                    ),
                                  )
                                : const Icon(Icons.auto_awesome_rounded,
                                    size: 16),
                            label: Text(
                              recState.isLoadingMore
                                  ? 'Descubriendo más...'
                                  : 'Cargar más recomendaciones',
                            ),
                          ),
                        ),
                      ],
                    ],
                  ] else ...<Widget>[
                    // Desktop/Tablet («Todo» o «Tus álbumes»): bienvenida + accesos rápidos
                    LavaWelcomeCard(
                      compact: false,
                      userName: userName,
                      isRefreshing: recState.isRefreshing,
                      onShuffleDiscover: () => unawaited(
                        ref
                            .read(homeRecommendationsProvider.notifier)
                            .refresh(forceFresh: true),
                      ),
                    ),
                    const WrappedHomeBanner(compact: false),
                    const SizedBox(height: 18),
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: quickGridCols,
                        mainAxisSpacing: 10,
                        crossAxisSpacing: 10,
                        mainAxisExtent: 64,
                      ),
                      itemCount: quickShortcuts.length,
                      itemBuilder: (BuildContext context, int index) {
                        final DajovAlbum album = quickShortcuts[index];
                        return _QuickShortcutTile(
                          album: album,
                          onTap: () => unawaited(
                            showAlbumDetailModal(context, albumId: album.id),
                          ),
                          onPlay: () => _playAlbum(album),
                        );
                      },
                    ),
                  ],

                  if (!isOnlyMine && filteredMixes.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 26),
                    _HorizontalCardCarousel(
                      title: isAll
                          ? 'Tus mixes más escuchados'
                          : 'Mixes de $_selectedFilter',
                      actionLabel: isLoadingTrending
                          ? 'Actualizando...'
                          : 'Tendencias en vivo',
                      onAction: isLoadingTrending
                          ? null
                          : () => unawaited(
                                ref
                                    .read(searchControllerProvider.notifier)
                                    .refreshTrending(),
                              ),
                      height: carouselHeight,
                      showScrollArrows: !isMobile,
                      itemCount: filteredMixes.length,
                      itemBuilder: (BuildContext context, int index) {
                        final DajovAlbum mix = filteredMixes[index];
                        return AlbumCoverCard(
                          album: mix,
                          width: cardWidth,
                          showMixStrip: true,
                          onTap: () => unawaited(
                            showAlbumDetailModal(
                              context,
                              albumId: mix.id,
                              initialAlbum: mix,
                            ),
                          ),
                          onPlayPressed: () => _playAlbum(mix),
                        );
                      },
                    ),
                  ],

                  if (!isOnlyMine &&
                      (isAll
                          ? filteredAlbums.isNotEmpty
                          : filteredAlbums.length >= 3)) ...<Widget>[
                    const SizedBox(height: 26),
                    _HorizontalCardCarousel(
                      title: isAll
                          ? 'Álbumes recomendados para ti'
                          : 'Álbumes destacados de $_selectedFilter',
                      actionLabel: isAll ? null : 'Ver todos',
                      onAction: isAll
                          ? null
                          : () => _selectFilter('Todo'),
                      height: carouselHeight,
                      showScrollArrows: !isMobile,
                      itemCount: filteredAlbums.length,
                      itemBuilder: (BuildContext context, int index) {
                        final DajovAlbum album = filteredAlbums[index];
                        return AlbumCoverCard(
                          album: album,
                          width: cardWidth,
                          showMixStrip: false,
                          onTap: () => unawaited(
                            showAlbumDetailModal(
                              context,
                              albumId: album.id,
                              initialAlbum: album,
                            ),
                          ),
                          onPlayPressed: () => _playAlbum(album),
                        );
                      },
                    ),
                  ],

                  if (!isMobile && isAll && liveTracks.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 26),
                    _SectionHeader(
                      title: isAll
                          ? 'Recomendadas aleatorias para ti'
                          : 'Lo mejor de $_selectedFilter',
                      actionLabel: recState.isRefreshing
                          ? 'Buscando nuevas...'
                          : 'Mezclar nuevas',
                      onAction: recState.isRefreshing
                          ? null
                          : () => unawaited(
                                ref
                                    .read(homeRecommendationsProvider.notifier)
                                    .refresh(forceFresh: true),
                              ),
                    ),
                    const SizedBox(height: 12),
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: exploreTrackCols,
                        mainAxisSpacing: 12,
                        crossAxisSpacing: 12,
                        mainAxisExtent: 76,
                      ),
                      itemCount: liveTracks.length,
                      itemBuilder: (BuildContext context, int index) {
                        final DajovTrack track = liveTracks[index];
                        final bool isCurrent = track.id == activeTrack.id;
                        return _GenreTrackTile(
                          track: track,
                          isCurrent: isCurrent,
                          isPlaying: isCurrent && isPlaying,
                          onTap: () => unawaited(
                            ref.read(playerUiProvider.notifier).selectTrack(
                                  track,
                                  queue: liveTracks,
                                ),
                          ),
                          onAddToAlbum: () => unawaited(
                            showAddToAlbumDialog(context, track: track),
                          ),
                        );
                      },
                    ),
                    if (liveTracks.length < 96) ...<Widget>[
                      const SizedBox(height: 16),
                      Center(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: DajovColors.cyanBright,
                            side: BorderSide(
                              color: DajovColors.cyan.withValues(alpha: 0.5),
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 24,
                              vertical: 12,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(22),
                            ),
                          ),
                          onPressed: recState.isLoadingMore
                              ? null
                              : () => unawaited(
                                    ref
                                        .read(
                                          homeRecommendationsProvider.notifier,
                                        )
                                        .loadMore(),
                                  ),
                          icon: recState.isLoadingMore
                              ? SizedBox(
                                  width: 15,
                                  height: 15,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: DajovColors.cyanBright,
                                  ),
                                )
                              : const Icon(Icons.auto_awesome_rounded,
                                  size: 18),
                          label: Text(
                            recState.isLoadingMore
                                ? 'Buscando más canciones...'
                                : (isAll
                                    ? 'Cargar más recomendaciones'
                                    : 'Cargar más canciones de $_selectedFilter'),
                          ),
                        ),
                      ),
                    ],
                  ],

                  if (isAll) ...<Widget>[
                    const SizedBox(height: 26),
                    const _SectionHeader(
                      title: 'Explorar por género',
                      actionLabel: null,
                      onAction: null,
                    ),
                    const SizedBox(height: 12),
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: genreBannerCols,
                        mainAxisSpacing: 12,
                        crossAxisSpacing: 12,
                        mainAxisExtent: 82,
                      ),
                      itemCount: _genreCards.length,
                      itemBuilder: (BuildContext context, int index) {
                        final _GenreBannerSpec spec = _genreCards[index];
                        return _GenreBannerCard(
                          spec: spec,
                          onTap: () => _selectFilter(spec.genre),
                        );
                      },
                    ),
                  ],

                  if (isAll || isOnlyMine) ...<Widget>[
                    const SizedBox(height: 26),
                    _HorizontalCardCarousel(
                      title: 'Tus álbumes',
                      actionLabel: '+ Nuevo álbum',
                      onAction: _openCreateAlbum,
                      height: carouselHeight,
                      showScrollArrows: !isMobile,
                      itemCount: albumsState.userAlbums.length + 1,
                      itemBuilder: (BuildContext context, int index) {
                        if (index == 0) {
                          return _CreateAlbumCard(
                            width: cardWidth,
                            onTap: _openCreateAlbum,
                          );
                        }
                        final DajovAlbum album =
                            albumsState.userAlbums[index - 1];
                        return AlbumCoverCard(
                          album: album,
                          width: cardWidth,
                          showMixStrip: false,
                          onTap: () => unawaited(
                            showAlbumDetailModal(context, albumId: album.id),
                          ),
                          onPlayPressed: () => _playAlbum(album),
                        );
                      },
                    ),
                  ],

                  if (isAll) ...<Widget>[
                    const SizedBox(height: 26),
                    _HorizontalCardCarousel(
                      title: 'Recientes',
                      actionLabel: null,
                      onAction: null,
                      height: cardWidth + 56,
                      showScrollArrows: !isMobile,
                      itemCount: albumsState.recentTracks.length,
                      itemBuilder: (BuildContext context, int index) {
                        final DajovTrack track =
                            albumsState.recentTracks[index];
                        final bool isCurrent = track.id == activeTrack.id;
                        return _RecentTrackCard(
                          track: track,
                          width: cardWidth,
                          isCurrent: isCurrent,
                          isPlaying: isCurrent && isPlaying,
                          onPlay: () => unawaited(
                            ref.read(playerUiProvider.notifier).selectTrack(
                                  track,
                                  queue: albumsState.recentTracks,
                                ),
                          ),
                          onAddToAlbum: () => unawaited(
                            showAddToAlbumDialog(context, track: track),
                          ),
                        );
                      },
                    ),
                  ],
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  static const List<_GenreBannerSpec> _genreCards = <_GenreBannerSpec>[
    _GenreBannerSpec(
      genre: 'Urbano',
      subtitle: 'Reggaetón y trap latino',
      color: Color(0xFFFF5E00),
      icon: Icons.local_fire_department_rounded,
    ),
    _GenreBannerSpec(
      genre: 'Pop',
      subtitle: 'Éxitos globales HD',
      color: Color(0xFFFF6B9D),
      icon: Icons.star_rounded,
    ),
    _GenreBannerSpec(
      genre: 'Rock',
      subtitle: 'Alternativo e indie',
      color: Color(0xFFFFC857),
      icon: Icons.electric_bolt_rounded,
    ),
    _GenreBannerSpec(
      genre: 'Electrónica',
      subtitle: 'House, EDM y synthwave',
      color: Color(0xFF2CE5A7),
      icon: Icons.graphic_eq_rounded,
    ),
    _GenreBannerSpec(
      genre: 'Hip-Hop',
      subtitle: 'Rap y R&B moderno',
      color: Color(0xFF7B8CDE),
      icon: Icons.headphones_rounded,
    ),
    _GenreBannerSpec(
      genre: 'Latino',
      subtitle: 'Bachata y sabor tropical',
      color: Color(0xFF42E2B8),
      icon: Icons.music_note_rounded,
    ),
    _GenreBannerSpec(
      genre: 'Clásicos',
      subtitle: 'Himnos legendarios',
      color: Color(0xFFFF8A5B),
      icon: Icons.album_rounded,
    ),
    _GenreBannerSpec(
      genre: 'Tus álbumes',
      subtitle: 'Tu colección personal',
      color: Color(0xFFFF9248),
      icon: Icons.library_music_rounded,
    ),
  ];
}

class _HorizontalCardCarousel extends StatefulWidget {
  const _HorizontalCardCarousel({
    required this.title,
    required this.actionLabel,
    required this.onAction,
    required this.height,
    required this.showScrollArrows,
    required this.itemCount,
    required this.itemBuilder,
  });

  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;
  final double height;
  final bool showScrollArrows;
  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;

  @override
  State<_HorizontalCardCarousel> createState() =>
      _HorizontalCardCarouselState();
}

class _HorizontalCardCarouselState extends State<_HorizontalCardCarousel> {
  late final ScrollController _scrollController;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollBy(double delta) {
    if (!_scrollController.hasClients) return;
    final double target = (_scrollController.offset + delta).clamp(
      0.0,
      _scrollController.position.maxScrollExtent,
    );
    unawaited(
      _scrollController.animateTo(
        target,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                widget.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            if (widget.actionLabel != null) ...<Widget>[
              const SizedBox(width: 8),
              TextButton(
                onPressed: widget.onAction,
                child: Text(
                  widget.actionLabel!,
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: DajovColors.cyanBright,
                      ),
                ),
              ),
            ],
            if (widget.showScrollArrows && widget.itemCount > 3) ...<Widget>[
              const SizedBox(width: 4),
              IconButton(
                tooltip: 'Desplazar izquierda',
                visualDensity: VisualDensity.compact,
                onPressed: () => _scrollBy(-380),
                icon: const Icon(
                  Icons.chevron_left_rounded,
                  color: DajovColors.textSecondary,
                ),
              ),
              IconButton(
                tooltip: 'Desplazar derecha',
                visualDensity: VisualDensity.compact,
                onPressed: () => _scrollBy(380),
                icon: const Icon(
                  Icons.chevron_right_rounded,
                  color: DajovColors.textSecondary,
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: widget.height,
          child: ListView.separated(
            controller: _scrollController,
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: widget.itemCount,
            separatorBuilder: (_, __) => const SizedBox(width: 14),
            itemBuilder: widget.itemBuilder,
          ),
        ),
      ],
    );
  }
}

class _GenreBannerSpec {
  const _GenreBannerSpec({
    required this.genre,
    required this.subtitle,
    required this.color,
    required this.icon,
  });

  final String genre;
  final String subtitle;
  final Color color;
  final IconData icon;
}

class _GenreBannerCard extends StatelessWidget {
  const _GenreBannerCard({
    required this.spec,
    required this.onTap,
  });

  final _GenreBannerSpec spec;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: <Color>[
              spec.color.withValues(alpha: 0.28),
              DajovColors.petrolDark.withValues(alpha: 0.9),
            ],
          ),
          border: Border.all(
            color: spec.color.withValues(alpha: 0.42),
          ),
        ),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    spec.genre,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          color: DajovColors.textPrimary,
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    spec.subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: DajovColors.textSecondary,
                        ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: spec.color.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(spec.icon, color: spec.color, size: 22),
            ),
          ],
        ),
      ),
    );
  }
}

class _GenreTrackTile extends StatelessWidget {
  const _GenreTrackTile({
    required this.track,
    required this.isCurrent,
    required this.isPlaying,
    required this.onTap,
    required this.onAddToAlbum,
  });

  final DajovTrack track;
  final bool isCurrent;
  final bool isPlaying;
  final VoidCallback onTap;
  final VoidCallback onAddToAlbum;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: isCurrent
              ? DajovColors.cyan.withValues(alpha: 0.14)
              : DajovColors.petrolDark.withValues(alpha: 0.58),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isCurrent ? DajovColors.cyan : DajovColors.hairlineBorder,
          ),
        ),
        child: Row(
          children: <Widget>[
            TrackArtwork(
              track: track,
              size: 52,
              borderRadius: 11,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    track.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          color: isCurrent
                              ? DajovColors.cyanBright
                              : DajovColors.textPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${track.artist} • ${track.genre} • ${DurationFormatter.format(track.duration)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: DajovColors.textSecondary,
                        ),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Añadir a un álbum',
              visualDensity: VisualDensity.compact,
              onPressed: onAddToAlbum,
              icon: const Icon(
                Icons.playlist_add_rounded,
                size: 18,
                color: DajovColors.textSecondary,
              ),
            ),
            Icon(
              isPlaying ? Icons.equalizer_rounded : Icons.play_arrow_rounded,
              color: isCurrent ? DajovColors.cyan : DajovColors.textPrimary,
              size: 20,
            ),
          ],
        ),
      ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected
              ? DajovColors.cyan
              : DajovColors.petrolElevated.withValues(alpha: 0.72),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? DajovColors.cyan : DajovColors.hairlineBorder,
          ),
        ),
        child: Text(
          label,
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: selected
                    ? DajovColors.petrolDark
                    : DajovColors.textPrimary,
                fontWeight: FontWeight.w700,
              ),
        ),
      ),
    );
  }
}

class _CreateAlbumPillButton extends StatelessWidget {
  const _CreateAlbumPillButton({
    required this.compact,
    required this.onPressed,
  });

  final bool compact;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return FilledButton.icon(
      style: FilledButton.styleFrom(
        backgroundColor: DajovColors.cyan,
        foregroundColor: DajovColors.petrolDark,
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 12 : 16,
          vertical: 10,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
      ),
      onPressed: onPressed,
      icon: const Icon(Icons.add_rounded, size: 18),
      label: Text(compact ? 'Álbum' : 'Crear álbum'),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    required this.actionLabel,
    required this.onAction,
  });

  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleLarge,
          ),
        ),
        if (actionLabel != null) ...<Widget>[
          const SizedBox(width: 8),
          TextButton(
            onPressed: onAction,
            child: Text(
              actionLabel!,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: DajovColors.cyanBright,
                  ),
            ),
          ),
        ],
      ],
    );
  }
}

class _QuickShortcutTile extends StatelessWidget {
  const _QuickShortcutTile({
    required this.album,
    required this.onTap,
    required this.onPlay,
  });

  final DajovAlbum album;
  final VoidCallback onTap;
  final VoidCallback onPlay;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: DajovGlassContainer(
        style: GlassStyle(
          blurSigma: 12,
          tintColor: DajovColors.petrolElevated.withValues(alpha: 0.62),
          borderColor: DajovColors.hairlineBorder,
          borderRadius: const BorderRadius.all(Radius.circular(14)),
        ),
        padding: const EdgeInsets.only(right: 8),
        child: Row(
          children: <Widget>[
            AlbumArtThumbnail(
              album: album,
              size: 64,
              borderRadius: 12,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                album.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: DajovColors.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
              ),
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
              tooltip: 'Reproducir',
              onPressed: onPlay,
              icon: Icon(
                Icons.play_circle_fill_rounded,
                color: DajovColors.cyan,
                size: 28,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CreateAlbumCard extends StatelessWidget {
  const _CreateAlbumCard({
    required this.width,
    required this.onTap,
  });

  final double width;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final double coverSize = width - 12;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: width,
        padding: const EdgeInsets.all(6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Container(
              width: coverSize,
              height: coverSize,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: DajovColors.cyan.withValues(alpha: 0.38),
                ),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: <Color>[
                    DajovColors.cyan.withValues(alpha: 0.22),
                    DajovColors.petrol,
                  ],
                ),
              ),
              child: Center(
                child: Icon(
                  Icons.add_rounded,
                  size: 46,
                  color: DajovColors.cyanBright,
                ),
              ),
            ),
            const SizedBox(height: 11),
            Text(
              'Crear álbum',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: DajovColors.cyanBright,
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 3),
            Text(
              'Organiza tus canciones y videoclips',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: DajovColors.textSecondary,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RecentTrackCard extends StatelessWidget {
  const _RecentTrackCard({
    required this.track,
    required this.width,
    required this.isCurrent,
    required this.isPlaying,
    required this.onPlay,
    required this.onAddToAlbum,
  });

  final DajovTrack track;
  final double width;
  final bool isCurrent;
  final bool isPlaying;
  final VoidCallback onPlay;
  final VoidCallback onAddToAlbum;

  @override
  Widget build(BuildContext context) {
    final double coverSize = width - 12;
    return InkWell(
      onTap: onPlay,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: width,
        padding: const EdgeInsets.all(6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Stack(
              children: <Widget>[
                TrackArtwork(
                  track: track,
                  size: coverSize,
                  borderRadius: 10,
                  showBorder: false,
                ),
                Positioned(
                  top: 6,
                  right: 6,
                  child: Material(
                    color: DajovColors.petrolDark.withValues(alpha: 0.8),
                    borderRadius: BorderRadius.circular(16),
                    child: InkWell(
                      onTap: onAddToAlbum,
                      borderRadius: BorderRadius.circular(16),
                      child: Padding(
                        padding: const EdgeInsets.all(5),
                        child: Icon(
                          Icons.playlist_add_rounded,
                          size: 18,
                          color: DajovColors.cyanBright,
                        ),
                      ),
                    ),
                  ),
                ),
                if (isPlaying)
                  Positioned(
                    bottom: 8,
                    right: 8,
                    child: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: DajovColors.cyan,
                      ),
                      child: const Icon(
                        Icons.equalizer_rounded,
                        size: 16,
                        color: DajovColors.petrolDark,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              track.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: isCurrent
                        ? DajovColors.cyanBright
                        : DajovColors.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 2),
            Text(
              track.artist,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: DajovColors.textSecondary,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MobileSongGridCard extends StatelessWidget {
  const _MobileSongGridCard({
    required this.track,
    required this.isCurrent,
    required this.isPlaying,
    required this.onTap,
    required this.onAddToAlbum,
  });

  final DajovTrack track;
  final bool isCurrent;
  final bool isPlaying;
  final VoidCallback onTap;
  final VoidCallback onAddToAlbum;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints box) {
          final double coverSize = box.maxWidth;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              SizedBox(
                width: coverSize,
                height: coverSize,
                child: Stack(
                  children: <Widget>[
                    TrackArtwork(
                      track: track,
                      size: coverSize,
                      borderRadius: 10,
                      showBorder: false,
                    ),
                    Positioned(
                      top: 6,
                      right: 6,
                      child: Material(
                        color: DajovColors.canvas.withValues(alpha: 0.72),
                        borderRadius: BorderRadius.circular(14),
                        child: InkWell(
                          onTap: onAddToAlbum,
                          borderRadius: BorderRadius.circular(14),
                          child: Padding(
                            padding: const EdgeInsets.all(5),
                            child: Icon(
                              Icons.playlist_add_rounded,
                              size: 16,
                              color: DajovColors.cyanBright,
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (isCurrent || isPlaying)
                      Positioned(
                        right: 8,
                        bottom: 8,
                        child: Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: DajovColors.cyanGlowGradient,
                            boxShadow: <BoxShadow>[
                              BoxShadow(
                                color: DajovColors.cyan.withValues(alpha: 0.45),
                                blurRadius: 12,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                          child: Icon(
                            isPlaying
                                ? Icons.pause_rounded
                                : Icons.play_arrow_rounded,
                            color: DajovColors.petrolDark,
                            size: 20,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Text(
                track.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      color: isCurrent
                          ? DajovColors.cyanBright
                          : DajovColors.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
              ),
            const SizedBox(height: 2),
            Text(
              track.artist,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: DajovColors.textSecondary,
                  ),
            ),
          ],
        );
      },
    ),
  );
  }
}

class _GenreDiscoveryHeader extends StatelessWidget {
  const _GenreDiscoveryHeader({
    required this.genre,
    required this.trackCount,
    required this.isRefreshing,
    required this.compact,
    required this.onPlayAll,
    required this.onRefreshFresh,
  });

  final String genre;
  final int trackCount;
  final bool isRefreshing;
  final bool compact;
  final VoidCallback? onPlayAll;
  final VoidCallback? onRefreshFresh;

  @override
  Widget build(BuildContext context) {
    return DajovGlassContainer.panel(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 14 : 20,
        vertical: compact ? 12 : 16,
      ),
      child: Row(
        children: <Widget>[
          Container(
            width: compact ? 42 : 48,
            height: compact ? 42 : 48,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              gradient: DajovColors.cyanGlowGradient,
            ),
            alignment: Alignment.center,
            child: Icon(
              Icons.auto_awesome_rounded,
              color: DajovColors.petrolDark,
              size: compact ? 22 : 26,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Descubrimiento de $genre',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: (compact
                          ? Theme.of(context).textTheme.titleMedium
                          : Theme.of(context).textTheme.titleLarge)
                      ?.copyWith(
                    color: DajovColors.textPrimary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  isRefreshing && trackCount == 0
                      ? 'Extrayendo canciones recomendadas en vivo...'
                      : '$trackCount canciones individuales seleccionadas para ti',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: DajovColors.textSecondary,
                      ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (!compact && onPlayAll != null) ...<Widget>[
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: DajovColors.cyan,
                foregroundColor: DajovColors.petrolDark,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
              ),
              onPressed: onPlayAll,
              icon: const Icon(Icons.play_arrow_rounded, size: 20),
              label: const Text('Reproducir todo'),
            ),
            const SizedBox(width: 8),
          ],
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: DajovColors.cyanBright,
              side: BorderSide(
                color: DajovColors.cyan.withValues(alpha: 0.55),
              ),
              padding: EdgeInsets.symmetric(
                horizontal: compact ? 12 : 14,
                vertical: 10,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
            ),
            onPressed: onRefreshFresh,
            icon: isRefreshing
                ? SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: DajovColors.cyanBright,
                    ),
                  )
                : const Icon(Icons.shuffle_rounded, size: 17),
            label: Text(compact ? 'Nuevas' : 'Nuevas recomendaciones'),
          ),
        ],
      ),
    );
  }
}

class _LoadingSongGridPlaceholder extends StatelessWidget {
  const _LoadingSongGridPlaceholder();

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints box) {
        final double size = box.maxWidth;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                color: DajovColors.petrolElevated.withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(10),
              ),
              alignment: Alignment.center,
              child: SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2.2,
                  color: DajovColors.cyan,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Container(
              width: size * 0.78,
              height: 13,
              decoration: BoxDecoration(
                color: DajovColors.petrolElevated.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(6),
              ),
            ),
            const SizedBox(height: 5),
            Container(
              width: size * 0.52,
              height: 11,
              decoration: BoxDecoration(
                color: DajovColors.petrolElevated.withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(6),
              ),
            ),
          ],
        );
      },
    );
  }
}
