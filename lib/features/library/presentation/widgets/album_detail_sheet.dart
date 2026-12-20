import 'dart:async';

import 'package:dajov/app/navigation/app_destination.dart';
import 'package:dajov/app/navigation/navigation_provider.dart';
import 'package:dajov/core/constants/app_breakpoints.dart';
import 'package:dajov/core/layout/widgets/mobile_mini_player.dart';
import 'package:dajov/core/layout/widgets/track_artwork.dart';
import 'package:dajov/core/theme/dajov_colors.dart';
import 'package:dajov/core/theme/dajov_glass.dart';
import 'package:dajov/core/utils/duration_formatter.dart';
import 'package:dajov/features/library/domain/entities/dajov_album.dart';
import 'package:dajov/features/library/presentation/providers/albums_provider.dart';
import 'package:dajov/features/library/presentation/widgets/album_cover_card.dart';
import 'package:dajov/features/offline/presentation/providers/offline_downloads_provider.dart';
import 'package:dajov/features/player/domain/entities/dajov_track.dart';
import 'package:dajov/features/player/presentation/providers/player_ui_provider.dart';
import 'package:dajov/features/profile/presentation/providers/auth_profile_provider.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

Future<void> showAlbumDetailModal(
  BuildContext context, {
  required String albumId,
  DajovAlbum? initialAlbum,
}) {
  return Navigator.of(context).push<void>(
    PageRouteBuilder<void>(
      transitionDuration: const Duration(milliseconds: 300),
      reverseTransitionDuration: const Duration(milliseconds: 240),
      pageBuilder: (
        BuildContext routeContext,
        Animation<double> animation,
        Animation<double> secondaryAnimation,
      ) {
        return _AlbumDetailScreen(
          albumId: albumId,
          initialAlbum: initialAlbum,
        );
      },
      transitionsBuilder: (
        BuildContext routeContext,
        Animation<double> animation,
        Animation<double> secondaryAnimation,
        Widget child,
      ) {
        final Animation<double> curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
          reverseCurve: Curves.easeInCubic,
        );
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.04),
              end: Offset.zero,
            ).animate(curved),
            child: child,
          ),
        );
      },
    ),
  );
}

class _AlbumDetailScreen extends ConsumerStatefulWidget {
  const _AlbumDetailScreen({
    required this.albumId,
    this.initialAlbum,
  });

  final String albumId;
  final DajovAlbum? initialAlbum;

  @override
  ConsumerState<_AlbumDetailScreen> createState() => _AlbumDetailScreenState();
}

class _AlbumDetailScreenState extends ConsumerState<_AlbumDetailScreen> {
  final ScrollController _scrollController = ScrollController();
  final TextEditingController _filterController = TextEditingController();
  double _scrollOffset = 0.0;
  String _filterQuery = '';

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final DajovAlbum? album = ref
              .read(albumsProvider)
              .allAlbums
              .cast<DajovAlbum?>()
              .firstWhere(
                (DajovAlbum? item) => item?.id == widget.albumId,
                orElse: () => null,
              ) ??
          widget.initialAlbum;
      if (album != null && album.tracks.isNotEmpty) {
        final PlayerUiNotifier player = ref.read(playerUiProvider.notifier);
        for (final DajovTrack t in album.tracks.take(2)) {
          unawaited(player.prefetchTrack(t));
        }
      }
    });
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _filterController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!mounted) return;
    setState(() {
      _scrollOffset = _scrollController.offset;
    });
  }

  String _formatAlbumTotalDuration(List<DajovTrack> tracks) {
    final Duration total = tracks.fold<Duration>(
      Duration.zero,
      (Duration acc, DajovTrack t) => acc + t.duration,
    );
    if (total <= Duration.zero) {
      return '${tracks.length} ${tracks.length == 1 ? 'pista' : 'pistas'}';
    }
    final int hours = total.inHours;
    final int minutes = total.inMinutes.remainder(60);
    if (hours > 0) {
      return '${tracks.length} pistas • $hours h $minutes min';
    }
    return '${tracks.length} pistas • $minutes min';
  }

  Future<void> _confirmDeleteAlbum(DajovAlbum album) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: const Text('Eliminar álbum'),
          content: Text(
            '¿Seguro que quieres eliminar "${album.title}" de tu biblioteca?',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: DajovColors.error,
                foregroundColor: DajovColors.textPrimary,
              ),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Eliminar'),
            ),
          ],
        );
      },
    );

    if (confirmed == true && mounted) {
      await ref.read(albumsProvider.notifier).deleteAlbum(album.id);
      if (mounted) {
        Navigator.of(context).pop();
      }
    }
  }

  Future<void> _handleAlbumDownloadTap(
    DajovAlbum album,
    OfflineDownloadsState offlineState,
  ) async {
    if (kIsWeb) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: DajovColors.petrolElevated,
          content: Text(
            'El modo offline está disponible en la app de Android (.apk) y Windows (.exe).',
            style: TextStyle(color: DajovColors.textPrimary),
          ),
        ),
      );
      return;
    }
    if (album.tracks.isEmpty) return;

    if (offlineState.isAlbumDownloaded(album)) {
      final bool? remove = await showDialog<bool>(
        context: context,
        builder: (BuildContext dialogContext) {
          return AlertDialog(
            title: const Text('Quitar descargas offline'),
            content: Text(
              '¿Deseas eliminar los archivos offline de "${album.title}" de este dispositivo? El álbum seguirá guardado en tu cuenta.',
            ),
            actions: <Widget>[
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: DajovColors.error,
                  foregroundColor: DajovColors.textPrimary,
                ),
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: const Text('Quitar descargas'),
              ),
            ],
          );
        },
      );
      if (remove == true && mounted) {
        await ref
            .read(offlineDownloadsProvider.notifier)
            .removeAlbumDownloads(album);
      }
      return;
    }

    if (offlineState.isAlbumDownloading(album)) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: DajovColors.petrolElevated,
        content: Text(
          'Descargando "${album.title}" para escuchar sin internet...',
          style: const TextStyle(color: DajovColors.textPrimary),
        ),
      ),
    );
    await ref.read(offlineDownloadsProvider.notifier).downloadAlbum(album);
  }

  void _playOrToggleAlbum(DajovAlbum album) {
    if (album.tracks.isEmpty) return;
    final PlayerUiState playerState = ref.read(playerUiProvider);
    final PlayerUiNotifier notifier = ref.read(playerUiProvider.notifier);

    final bool isPlayingFromThisAlbum = album.tracks.any(
      (DajovTrack t) => t.id == playerState.currentTrack.id,
    );

    if (isPlayingFromThisAlbum && playerState.hasActiveStream) {
      unawaited(notifier.togglePlayPause());
    } else {
      unawaited(
        notifier.selectTrack(
          album.tracks.first,
          queue: album.tracks,
        ),
      );
    }
  }

  void _playFirstVideoTrack(DajovAlbum album) {
    final DajovTrack? videoTrack = album.tracks
        .cast<DajovTrack?>()
        .firstWhere(
          (DajovTrack? t) => t?.hasOfficialVideo ?? false,
          orElse: () => album.tracks.isNotEmpty ? album.tracks.first : null,
        );
    if (videoTrack == null) return;
    Navigator.of(context).pop();
    unawaited(
      ref.read(playerUiProvider.notifier).selectTrack(
            videoTrack,
            queue: album.tracks,
            preferredMode: PlaybackMode.video,
          ),
    );
    ref.read(navigationProvider.notifier).setPlayerExpanded(true);
  }

  @override
  Widget build(BuildContext context) {
    final AlbumsState albumsState = ref.watch(albumsProvider);
    final DajovAlbum? album = albumsState.allAlbums
            .cast<DajovAlbum?>()
            .firstWhere(
              (DajovAlbum? item) => item?.id == widget.albumId,
              orElse: () => null,
            ) ??
        widget.initialAlbum;

    if (album == null) {
      return const Scaffold(
        backgroundColor: DajovColors.canvas,
        body: SizedBox.shrink(),
      );
    }

    final DajovTrack activeTrack = ref.watch(
      playerUiProvider.select((PlayerUiState s) => s.currentTrack),
    );
    final bool isPlaying = ref.watch(
      playerUiProvider.select((PlayerUiState s) => s.isPlaying),
    );
    final bool isShuffleEnabled = ref.watch(
      playerUiProvider.select((PlayerUiState s) => s.isShuffleEnabled),
    );
    final String userName = ref.watch(
      authProfileProvider.select((AuthProfileState s) => s.profile.displayName),
    );
    final OfflineDownloadsState offlineState =
        ref.watch(offlineDownloadsProvider);
    final bool isAlbumDownloaded = offlineState.isAlbumDownloaded(album);
    final bool isAlbumDownloading = offlineState.isAlbumDownloading(album);
    final double albumDownloadProgress =
        offlineState.albumDownloadProgress(album);

    final bool isAlbumActive = album.tracks.any(
      (DajovTrack t) => t.id == activeTrack.id,
    );
    final bool showPauseIcon = isAlbumActive && isPlaying;

    final String cleanQuery = _filterQuery.trim().toLowerCase();
    final List<DajovTrack> visibleTracks = cleanQuery.isEmpty
        ? album.tracks
        : album.tracks
            .where(
              (DajovTrack t) =>
                  t.title.toLowerCase().contains(cleanQuery) ||
                  t.artist.toLowerCase().contains(cleanQuery),
            )
            .toList(growable: false);

    final Color dominant = Color(album.dominantColorValue);
    final Color accent = Color(album.accentColorValue);
    final Color headerTint = Color.lerp(dominant, accent, 0.28) ?? dominant;

    final double topInset = MediaQuery.paddingOf(context).top;
    const double pinnedBarHeight = 58.0;

    // Progreso de scroll para encoger/desvanecer portada, mostrar título en barra superior
    // y acoplar el botón circular de Play en la esquina derecha (efecto Spotify).
    final double artCollapseT = ((_scrollOffset - 24) / 185).clamp(0.0, 1.0);
    final double titleOpacity = ((_scrollOffset - 235) / 65).clamp(0.0, 1.0);
    final double appBarBgOpacity = ((_scrollOffset - 160) / 110).clamp(0.0, 1.0);
    final double floatingPlayT = ((_scrollOffset - 315) / 55).clamp(0.0, 1.0);

    return Scaffold(
      backgroundColor: DajovColors.canvas,
      body: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final bool isMobile =
              constraints.maxWidth < AppBreakpoints.mobileMaxWidth;
          final double contentMaxWidth = isMobile ? double.infinity : 920.0;
          final double artSize = isMobile ? 222.0 : 244.0;
          final double artScale = 1.0 - (artCollapseT * 0.42);
          final double artOpacity = (1.0 - (artCollapseT * 1.15)).clamp(0.0, 1.0);

          return Stack(
            children: <Widget>[
              // Fondo degradado dinámico superior que se desvanece suavemente hacia negro profundo.
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: <Color>[
                        headerTint.withValues(alpha: 0.92),
                        dominant.withValues(alpha: 0.65),
                        DajovColors.canvas,
                        DajovColors.canvas,
                      ],
                      stops: const <double>[0.0, 0.28, 0.56, 1.0],
                    ),
                  ),
                ),
              ),

              Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: contentMaxWidth),
                  child: CustomScrollView(
                    controller: _scrollController,
                    physics: const BouncingScrollPhysics(
                      parent: AlwaysScrollableScrollPhysics(),
                    ),
                    slivers: <Widget>[
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(
                            isMobile ? 16 : 28,
                            topInset + pinnedBarHeight + 6,
                            isMobile ? 16 : 28,
                            0,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: <Widget>[
                              // Barra de búsqueda interna estilo Spotify ("Buscar en el álbum").
                              Container(
                                height: 42,
                                decoration: BoxDecoration(
                                  color: DajovColors.textPrimary
                                      .withValues(alpha: 0.09),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: DajovColors.textPrimary
                                        .withValues(alpha: 0.1),
                                  ),
                                ),
                                child: TextField(
                                  controller: _filterController,
                                  onChanged: (String value) {
                                    setState(() {
                                      _filterQuery = value;
                                    });
                                  },
                                  style: Theme.of(context).textTheme.bodyMedium,
                                  decoration: InputDecoration(
                                    isDense: true,
                                    border: InputBorder.none,
                                    enabledBorder: InputBorder.none,
                                    focusedBorder: InputBorder.none,
                                    filled: false,
                                    contentPadding: const EdgeInsets.symmetric(
                                      vertical: 10,
                                    ),
                                    prefixIcon: const Icon(
                                      Icons.search_rounded,
                                      size: 20,
                                      color: DajovColors.textSecondary,
                                    ),
                                    hintText: 'Buscar en el álbum',
                                    hintStyle: Theme.of(context)
                                        .textTheme
                                        .bodyMedium
                                        ?.copyWith(
                                          color: DajovColors.textSecondary,
                                        ),
                                    suffixIcon: _filterQuery.isNotEmpty
                                        ? IconButton(
                                            icon: const Icon(
                                              Icons.close_rounded,
                                              size: 18,
                                            ),
                                            onPressed: () {
                                              _filterController.clear();
                                              setState(() {
                                                _filterQuery = '';
                                              });
                                            },
                                          )
                                        : null,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 22),

                              // Portada grande centrada con encogimiento y fade al hacer scroll.
                              Center(
                                child: Opacity(
                                  opacity: artOpacity,
                                  child: Transform.scale(
                                    scale: artScale,
                                    alignment: Alignment.bottomCenter,
                                    child: Container(
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(12),
                                        boxShadow: <BoxShadow>[
                                          BoxShadow(
                                            color: Colors.black
                                                .withValues(alpha: 0.58),
                                            blurRadius: 34,
                                            spreadRadius: 2,
                                            offset: const Offset(0, 16),
                                          ),
                                        ],
                                      ),
                                      child: AlbumArtThumbnail(
                                        album: album,
                                        size: artSize,
                                        borderRadius: 10,
                                        showMixStrip:
                                            album.category == AlbumCategory.mix,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 22),

                              // Título grande del álbum.
                              Text(
                                album.title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context)
                                    .textTheme
                                    .headlineMedium
                                    ?.copyWith(
                                      fontSize: isMobile ? 25 : 32,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: -0.4,
                                    ),
                              ),
                              const SizedBox(height: 10),

                              // Fila de creador / subtítulo.
                              Row(
                                children: <Widget>[
                                  Container(
                                    width: 24,
                                    height: 24,
                                    decoration: const BoxDecoration(
                                      shape: BoxShape.circle,
                                      gradient: DajovColors.cyanGlowGradient,
                                    ),
                                    alignment: Alignment.center,
                                    child: Text(
                                      album.isUserCreated &&
                                              userName.trim().isNotEmpty
                                          ? userName.trim()[0].toUpperCase()
                                          : 'D',
                                      style: const TextStyle(
                                        color: DajovColors.textPrimary,
                                        fontWeight: FontWeight.w800,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      album.isUserCreated
                                          ? userName
                                          : album.subtitle,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleSmall
                                          ?.copyWith(
                                            fontWeight: FontWeight.w700,
                                          ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),

                              // Contador de canciones + duración total.
                              Row(
                                children: <Widget>[
                                  const Icon(
                                    Icons.graphic_eq_rounded,
                                    size: 16,
                                    color: DajovColors.textSecondary,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    _formatAlbumTotalDuration(album.tracks),
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall
                                        ?.copyWith(
                                          color: DajovColors.textSecondary,
                                        ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 14),

                              // Barra de acciones (Mini portada + acciones + Aleatorio + Play gigante).
                              Row(
                                children: <Widget>[
                                  AlbumArtThumbnail(
                                    album: album,
                                    size: 36,
                                    borderRadius: 6,
                                    showMixStrip: false,
                                  ),
                                  const SizedBox(width: 8),
                                  if (isAlbumDownloading)
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                      ),
                                      child: SizedBox(
                                        width: 24,
                                        height: 24,
                                        child: CircularProgressIndicator(
                                          value: albumDownloadProgress > 0.02
                                              ? albumDownloadProgress
                                              : null,
                                          strokeWidth: 2.6,
                                          color: DajovColors.cyanBright,
                                          backgroundColor: DajovColors.cyan
                                              .withValues(alpha: 0.2),
                                        ),
                                      ),
                                    )
                                  else
                                    IconButton(
                                      tooltip: isAlbumDownloaded
                                          ? 'Descargado offline (toca para gestionar)'
                                          : 'Descargar álbum para escuchar sin internet',
                                      onPressed: album.tracks.isEmpty
                                          ? null
                                          : () => unawaited(
                                                _handleAlbumDownloadTap(
                                                  album,
                                                  offlineState,
                                                ),
                                              ),
                                      icon: Icon(
                                        isAlbumDownloaded
                                            ? Icons
                                                .download_for_offline_rounded
                                            : Icons
                                                .download_for_offline_outlined,
                                        size: 26,
                                        color: isAlbumDownloaded
                                            ? DajovColors.cyanBright
                                            : DajovColors.textSecondary,
                                      ),
                                    ),
                                  if (album.isUserCreated)
                                    IconButton(
                                      tooltip: 'Añadir canciones',
                                      onPressed: () {
                                        Navigator.of(context).pop();
                                        ref
                                            .read(navigationProvider.notifier)
                                            .setDestination(
                                              AppDestination.search,
                                            );
                                      },
                                      icon: const Icon(
                                        Icons.add_circle_outline_rounded,
                                        color: DajovColors.textSecondary,
                                      ),
                                    ),
                                  if (album.isUserCreated)
                                    IconButton(
                                      tooltip: 'Eliminar álbum',
                                      onPressed: () =>
                                          unawaited(_confirmDeleteAlbum(album)),
                                      icon: const Icon(
                                        Icons.delete_outline_rounded,
                                        color: DajovColors.textSecondary,
                                      ),
                                    ),
                                  const Spacer(),
                                  IconButton(
                                    tooltip: 'Modo aleatorio',
                                    onPressed: () => ref
                                        .read(playerUiProvider.notifier)
                                        .toggleShuffle(),
                                    icon: Icon(
                                      Icons.shuffle_rounded,
                                      size: 24,
                                      color: isShuffleEnabled
                                          ? DajovColors.cyanBright
                                          : DajovColors.textSecondary,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Opacity(
                                    opacity:
                                        (1.0 - floatingPlayT).clamp(0.0, 1.0),
                                    child: _CircularPlayButton(
                                      size: 54,
                                      isPlaying: showPauseIcon,
                                      enabled: album.tracks.isNotEmpty,
                                      onPressed: () =>
                                          _playOrToggleAlbum(album),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),

                              // Chips de acciones rápidas estilo Spotify (+ Agregar, Aleatorio, Video HD, Eliminar).
                              SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                physics: const BouncingScrollPhysics(),
                                child: Row(
                                  children: <Widget>[
                                    if (album.isUserCreated) ...<Widget>[
                                      _ActionChipPill(
                                        icon: Icons.add_rounded,
                                        label: 'Agregar',
                                        onTap: () {
                                          Navigator.of(context).pop();
                                          ref
                                              .read(navigationProvider.notifier)
                                              .setDestination(
                                                AppDestination.search,
                                              );
                                        },
                                      ),
                                      const SizedBox(width: 8),
                                    ],
                                    _ActionChipPill(
                                      icon: Icons.shuffle_rounded,
                                      label: 'Aleatorio',
                                      isActive: isShuffleEnabled,
                                      onTap: () => ref
                                          .read(playerUiProvider.notifier)
                                          .toggleShuffle(),
                                    ),
                                    if (album.tracks.any(
                                      (DajovTrack t) => t.hasOfficialVideo,
                                    )) ...<Widget>[
                                      const SizedBox(width: 8),
                                      _ActionChipPill(
                                        icon: Icons.videocam_rounded,
                                        label: 'Video HD',
                                        onTap: () => _playFirstVideoTrack(album),
                                      ),
                                    ],
                                    if (album.isUserCreated) ...<Widget>[
                                      const SizedBox(width: 8),
                                      _ActionChipPill(
                                        icon: Icons.delete_outline_rounded,
                                        label: 'Eliminar',
                                        onTap: () => unawaited(
                                          _confirmDeleteAlbum(album),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              const SizedBox(height: 14),
                            ],
                          ),
                        ),
                      ),

                      // Lista limpia de canciones sin bordes pesados, estilo Spotify.
                      if (album.tracks.isEmpty)
                        SliverPadding(
                          padding: EdgeInsets.fromLTRB(
                            isMobile ? 16 : 28,
                            18,
                            isMobile ? 16 : 28,
                            120,
                          ),
                          sliver: SliverToBoxAdapter(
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
                                    style:
                                        Theme.of(context).textTheme.titleMedium,
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Usa el botón "+" en cualquier canción para añadirla aquí.',
                                    textAlign: TextAlign.center,
                                    style:
                                        Theme.of(context).textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        )
                      else if (visibleTracks.isEmpty)
                        SliverPadding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 24,
                            vertical: 32,
                          ),
                          sliver: SliverToBoxAdapter(
                            child: Center(
                              child: Text(
                                'No hay canciones que coincidan con "$_filterQuery".',
                                style: Theme.of(context)
                                    .textTheme
                                    .bodyMedium
                                    ?.copyWith(color: DajovColors.textSecondary),
                              ),
                            ),
                          ),
                        )
                      else
                        SliverPadding(
                          padding: EdgeInsets.fromLTRB(
                            isMobile ? 8 : 20,
                            0,
                            isMobile ? 8 : 20,
                            isMobile ? 100 : 36,
                          ),
                          sliver: SliverList(
                            delegate: SliverChildBuilderDelegate(
                              (BuildContext context, int index) {
                                final DajovTrack track = visibleTracks[index];
                                final bool isCurrent =
                                    track.id == activeTrack.id;
                                final bool isTrackDownloaded =
                                    offlineState.isTrackDownloaded(track.id);
                                final bool isTrackDownloading =
                                    offlineState.isTrackDownloading(track.id);
                                final double? trackProgress =
                                    offlineState.progressForTrack(track.id);

                                return InkWell(
                                  onTap: () => unawaited(
                                    ref
                                        .read(playerUiProvider.notifier)
                                        .selectTrack(
                                          track,
                                          queue: album.tracks,
                                        ),
                                  ),
                                  borderRadius: BorderRadius.circular(10),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 8,
                                    ),
                                    child: Row(
                                      children: <Widget>[
                                        TrackArtwork(
                                          track: track,
                                          size: 50,
                                          borderRadius: 6,
                                          showBorder: false,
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
                                                          ? DajovColors
                                                              .cyanBright
                                                          : DajovColors
                                                              .textPrimary,
                                                      fontWeight: isCurrent
                                                          ? FontWeight.w700
                                                          : FontWeight.w600,
                                                    ),
                                              ),
                                              const SizedBox(height: 3),
                                              Row(
                                                children: <Widget>[
                                                  if (isTrackDownloaded) ...<Widget>[
                                                    const Icon(
                                                      Icons
                                                          .download_for_offline_rounded,
                                                      size: 14,
                                                      color: DajovColors
                                                          .cyanBright,
                                                    ),
                                                    const SizedBox(width: 5),
                                                  ],
                                                  if (track
                                                      .hasOfficialVideo) ...<Widget>[
                                                    Container(
                                                      padding:
                                                          const EdgeInsets
                                                              .symmetric(
                                                        horizontal: 5,
                                                        vertical: 1.5,
                                                      ),
                                                      decoration: BoxDecoration(
                                                        color: DajovColors.cyan
                                                            .withValues(
                                                          alpha: 0.2,
                                                        ),
                                                        borderRadius:
                                                            BorderRadius
                                                                .circular(4),
                                                      ),
                                                      child: const Text(
                                                        'Video',
                                                        style: TextStyle(
                                                          color: DajovColors
                                                              .cyanBright,
                                                          fontSize: 10,
                                                          fontWeight:
                                                              FontWeight.w700,
                                                        ),
                                                      ),
                                                    ),
                                                    const SizedBox(width: 6),
                                                  ],
                                                  Expanded(
                                                    child: Text(
                                                      track.artist,
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: Theme.of(context)
                                                          .textTheme
                                                          .bodySmall
                                                          ?.copyWith(
                                                            color: DajovColors
                                                                .textSecondary,
                                                          ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ],
                                          ),
                                        ),
                                        if (isCurrent && isPlaying)
                                          const Padding(
                                            padding: EdgeInsets.only(right: 4),
                                            child: Icon(
                                              Icons.equalizer_rounded,
                                              size: 18,
                                              color: DajovColors.cyanBright,
                                            ),
                                          ),
                                        if (!kIsWeb)
                                          isTrackDownloading
                                              ? Padding(
                                                  padding: const EdgeInsets.all(
                                                    10,
                                                  ),
                                                  child: SizedBox(
                                                    width: 16,
                                                    height: 16,
                                                    child:
                                                        CircularProgressIndicator(
                                                      value: trackProgress !=
                                                                  null &&
                                                              trackProgress >
                                                                  0.02
                                                          ? trackProgress
                                                          : null,
                                                      strokeWidth: 2.2,
                                                      color: DajovColors
                                                          .cyanBright,
                                                    ),
                                                  ),
                                                )
                                              : IconButton(
                                                  tooltip: isTrackDownloaded
                                                      ? 'Quitar descarga offline'
                                                      : 'Descargar para escuchar offline',
                                                  visualDensity:
                                                      VisualDensity.compact,
                                                  onPressed: () {
                                                    final OfflineDownloadsNotifier
                                                        dl = ref.read(
                                                      offlineDownloadsProvider
                                                          .notifier,
                                                    );
                                                    if (isTrackDownloaded) {
                                                      unawaited(
                                                        dl.removeTrackDownload(
                                                          track.id,
                                                        ),
                                                      );
                                                    } else {
                                                      unawaited(
                                                        dl.downloadTrack(track),
                                                      );
                                                    }
                                                  },
                                                  icon: Icon(
                                                    isTrackDownloaded
                                                        ? Icons
                                                            .download_done_rounded
                                                        : Icons
                                                            .download_rounded,
                                                    size: 19,
                                                    color: isTrackDownloaded
                                                        ? DajovColors.cyanBright
                                                        : DajovColors
                                                            .textSecondary,
                                                  ),
                                                ),
                                        if (track.hasOfficialVideo)
                                          IconButton(
                                            tooltip: 'Ver en Video HD',
                                            visualDensity:
                                                VisualDensity.compact,
                                            onPressed: () {
                                              Navigator.of(context).pop();
                                              unawaited(
                                                ref
                                                    .read(
                                                      playerUiProvider.notifier,
                                                    )
                                                    .selectTrack(
                                                      track,
                                                      queue: album.tracks,
                                                      preferredMode:
                                                          PlaybackMode.video,
                                                    ),
                                              );
                                              ref
                                                  .read(
                                                    navigationProvider.notifier,
                                                  )
                                                  .setPlayerExpanded(true);
                                            },
                                            icon: const Icon(
                                              Icons.videocam_rounded,
                                              size: 19,
                                              color: DajovColors.cyan,
                                            ),
                                          )
                                        else
                                          Text(
                                            DurationFormatter.format(
                                              track.duration,
                                            ),
                                            style: Theme.of(context)
                                                .textTheme
                                                .labelSmall,
                                          ),
                                        if (album.isUserCreated)
                                          IconButton(
                                            tooltip: 'Quitar del álbum',
                                            visualDensity:
                                                VisualDensity.compact,
                                            onPressed: () => unawaited(
                                              ref
                                                  .read(albumsProvider.notifier)
                                                  .removeTrackFromAlbum(
                                                    albumId: album.id,
                                                    trackId: track.id,
                                                  ),
                                            ),
                                            icon: const Icon(
                                              Icons
                                                  .remove_circle_outline_rounded,
                                              size: 18,
                                              color: DajovColors.textMuted,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                              childCount: visibleTracks.length,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),

              // Barra superior fija con flecha atrás + título que aparece al hacer scroll.
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: Container(
                  height: topInset + pinnedBarHeight,
                  padding: EdgeInsets.only(top: topInset, left: 6, right: 12),
                  decoration: BoxDecoration(
                    color: Color.lerp(
                      Colors.transparent,
                      headerTint.withValues(alpha: 0.94),
                      appBarBgOpacity,
                    ),
                  ),
                  child: Row(
                    children: <Widget>[
                      IconButton(
                        tooltip: 'Volver',
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(
                          Icons.arrow_back_rounded,
                          color: DajovColors.textPrimary,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Opacity(
                          opacity: titleOpacity,
                          child: Text(
                            album.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(fontWeight: FontWeight.w800),
                          ),
                        ),
                      ),
                      if (album.isUserCreated)
                        IconButton(
                          tooltip: 'Eliminar álbum',
                          onPressed: () =>
                              unawaited(_confirmDeleteAlbum(album)),
                          icon: const Icon(
                            Icons.more_vert_rounded,
                            color: DajovColors.textPrimary,
                          ),
                        ),
                    ],
                  ),
                ),
              ),

              // Botón flotante de Play/Pausa que se acopla en el borde de la barra superior al bajar.
              if (floatingPlayT > 0.02 && album.tracks.isNotEmpty)
                Positioned(
                  top: topInset + pinnedBarHeight - 24,
                  right: isMobile ? 16 : 28,
                  child: Opacity(
                    opacity: floatingPlayT,
                    child: Transform.scale(
                      scale: 0.8 + (0.2 * floatingPlayT),
                      child: _CircularPlayButton(
                        size: 50,
                        isPlaying: showPauseIcon,
                        enabled: true,
                        onPressed: () => _playOrToggleAlbum(album),
                      ),
                    ),
                  ),
                ),

              // Mini-reproductor inferior persistente en móvil (como en Spotify).
              if (isMobile)
                Positioned(
                  left: 12,
                  right: 12,
                  bottom: MediaQuery.paddingOf(context).bottom + 10,
                  child: MobileMiniPlayer(
                    onTap: () {
                      Navigator.of(context).pop();
                      ref
                          .read(navigationProvider.notifier)
                          .setPlayerExpanded(true);
                    },
                    onVerticalDragUpdate: (_) {},
                    onVerticalDragEnd: (DragEndDetails details) {
                      if ((details.primaryVelocity ?? 0) < -240) {
                        Navigator.of(context).pop();
                        ref
                            .read(navigationProvider.notifier)
                            .setPlayerExpanded(true);
                      }
                    },
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _CircularPlayButton extends StatelessWidget {
  const _CircularPlayButton({
    required this.size,
    required this.isPlaying,
    required this.enabled,
    required this.onPressed,
  });

  final double size;
  final bool isPlaying;
  final bool enabled;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: enabled ? onPressed : null,
        customBorder: const CircleBorder(),
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: enabled
                ? DajovColors.cyan
                : DajovColors.cyan.withValues(alpha: 0.35),
            boxShadow: enabled
                ? <BoxShadow>[
                    BoxShadow(
                      color: DajovColors.cyan.withValues(alpha: 0.42),
                      blurRadius: 16,
                      offset: const Offset(0, 5),
                    ),
                  ]
                : const <BoxShadow>[],
          ),
          alignment: Alignment.center,
          child: Icon(
            isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
            size: size * 0.56,
            color: DajovColors.petrolDark,
          ),
        ),
      ),
    );
  }
}

class _ActionChipPill extends StatelessWidget {
  const _ActionChipPill({
    required this.icon,
    required this.label,
    required this.onTap,
    this.isActive = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool isActive;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: isActive
          ? DajovColors.cyan.withValues(alpha: 0.22)
          : DajovColors.textPrimary.withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isActive
                  ? DajovColors.cyan.withValues(alpha: 0.65)
                  : DajovColors.textPrimary.withValues(alpha: 0.08),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(
                icon,
                size: 16,
                color:
                    isActive ? DajovColors.cyanBright : DajovColors.textPrimary,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: isActive
                          ? DajovColors.cyanBright
                          : DajovColors.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
