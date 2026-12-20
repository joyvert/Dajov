import 'dart:async';

import 'package:dajov/core/theme/dajov_colors.dart';
import 'package:dajov/features/library/domain/entities/dajov_album.dart';
import 'package:dajov/features/library/presentation/providers/albums_provider.dart';
import 'package:dajov/features/library/presentation/widgets/album_cover_card.dart';
import 'package:dajov/features/library/presentation/widgets/create_album_dialog.dart';
import 'package:dajov/features/player/domain/entities/dajov_track.dart';
import 'package:dajov/features/player/presentation/providers/player_ui_provider.dart';
import 'package:dajov/features/profile/presentation/screens/google_auth_gate_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Abre la hoja desplegable estilo Spotify («Guardado en») al dar me gusta o
/// al pulsar «Añadir a un álbum», permitiendo marcar o desmarcar en un toque
/// «Tus me gusta» y cualquiera de los álbumes creados por el usuario.
Future<void> showSaveToLibrarySheet(
  BuildContext context,
  WidgetRef ref, {
  required DajovTrack track,
  bool autoAddFavoriteIfMissing = false,
}) {
  return showSaveToLibrarySheetWithContainer(
    context,
    container: ProviderScope.containerOf(context, listen: false),
    track: track,
    autoAddFavoriteIfMissing: autoAddFavoriteIfMissing,
  );
}

Future<void> showSaveToLibrarySheetWithContainer(
  BuildContext context, {
  required ProviderContainer container,
  required DajovTrack track,
  bool autoAddFavoriteIfMissing = false,
}) async {
  final bool allowed = await requireCloudSignIn(
    context,
    actionDescription:
        'Inicia sesión para guardar canciones en tus favoritas y álbumes.',
  );
  if (!allowed || !context.mounted) return;

  if (autoAddFavoriteIfMissing) {
    final bool isAlreadyFav =
        container.read(playerUiProvider).favoriteIds.contains(track.id);
    if (!isAlreadyFav) {
      container.read(playerUiProvider.notifier).toggleFavorite(
            track.id,
            track: track,
          );
    }
  }

  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (BuildContext sheetContext) {
      return _SaveToLibrarySheet(track: track);
    },
  );
}

class _SaveToLibrarySheet extends ConsumerWidget {
  const _SaveToLibrarySheet({required this.track});

  final DajovTrack track;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool isFavorite = ref.watch(
      playerUiProvider.select(
        (PlayerUiState s) => s.favoriteIds.contains(track.id),
      ),
    );
    final int favoritesCount = ref.watch(
      playerUiProvider.select((PlayerUiState s) => s.favoriteIds.length),
    );
    final List<DajovAlbum> userAlbums = ref.watch(
      albumsProvider.select((AlbumsState s) => s.userAlbums),
    );

    final double maxSheetHeight = MediaQuery.sizeOf(context).height * 0.68;

    return Align(
      alignment: Alignment.bottomCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 500,
          maxHeight: maxSheetHeight,
        ),
        child: ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
          child: DecoratedBox(
            decoration: const BoxDecoration(
              color: Color(0xFF141418),
              border: Border(
                top: BorderSide(color: DajovColors.glassBorder),
              ),
            ),
            child: SafeArea(
              top: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  const SizedBox(height: 10),
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: DajovColors.textPrimary.withValues(alpha: 0.28),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 14, 12, 10),
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            'Guardado en',
                            style: Theme.of(context)
                                .textTheme
                                .titleLarge
                                ?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: DajovColors.textPrimary,
                                ),
                          ),
                        ),
                        TextButton(
                          style: TextButton.styleFrom(
                            foregroundColor: DajovColors.cyan,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                          ),
                          onPressed: () => unawaited(
                            _createNewAlbum(context),
                          ),
                          child: const Text(
                            'Nuevo álbum',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Divider(
                    height: 1,
                    color: DajovColors.glassBorder,
                  ),
                  Flexible(
                    child: ListView(
                      shrinkWrap: true,
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      children: <Widget>[
                        _SavedCollectionTile(
                          leading: Container(
                            width: 50,
                            height: 50,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(8),
                              gradient: const LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: <Color>[
                                  Color(0xFFFF9248),
                                  DajovColors.cyan,
                                  Color(0xFF9E2B0E),
                                ],
                              ),
                            ),
                            alignment: Alignment.center,
                            child: const Icon(
                              Icons.favorite_rounded,
                              color: Colors.white,
                              size: 24,
                            ),
                          ),
                          title: 'Tus me gusta',
                          subtitle: favoritesCount == 1
                              ? '1 canción'
                              : '$favoritesCount canciones',
                          isSelected: isFavorite,
                          onTap: () => ref
                              .read(playerUiProvider.notifier)
                              .toggleFavorite(track.id, track: track),
                        ),
                        if (userAlbums.isNotEmpty)
                          const Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: 20,
                              vertical: 4,
                            ),
                            child: Divider(
                              height: 1,
                              color: Color(0x18FFFFFF),
                            ),
                          ),
                        if (userAlbums.isEmpty)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
                            child: Text(
                              'Aún no tienes álbumes creados. Toca «Nuevo álbum» para crear uno y añadir esta canción.',
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(color: DajovColors.textSecondary),
                            ),
                          )
                        else
                          for (final DajovAlbum album in userAlbums)
                            _SavedCollectionTile(
                              leading: AlbumArtThumbnail(
                                album: album,
                                size: 50,
                                borderRadius: 8,
                              ),
                              title: album.title,
                              subtitle: album.tracks.length == 1
                                  ? '1 canción'
                                  : '${album.tracks.length} canciones',
                              isSelected: album.tracks
                                  .any((DajovTrack item) => item.id == track.id),
                              onTap: () => unawaited(
                                _toggleAlbumTrack(
                                  context,
                                  ref,
                                  album: album,
                                ),
                              ),
                            ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 6, 20, 16),
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: DajovColors.cyan,
                        foregroundColor: DajovColors.petrolDark,
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(24),
                        ),
                      ),
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text(
                        'Listo',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _createNewAlbum(BuildContext context) async {
    final DajovAlbum? created = await showCreateAlbumDialog(
      context,
      preselectedTrack: track,
    );
    if (created != null && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: DajovColors.petrolElevated,
          content: Text(
            'Álbum «${created.title}» creado con «${track.title}».',
            style: const TextStyle(color: DajovColors.textPrimary),
          ),
        ),
      );
    }
  }

  Future<void> _toggleAlbumTrack(
    BuildContext context,
    WidgetRef ref, {
    required DajovAlbum album,
  }) async {
    final bool alreadyIn =
        album.tracks.any((DajovTrack item) => item.id == track.id);
    final AlbumsNotifier notifier = ref.read(albumsProvider.notifier);
    if (alreadyIn) {
      await notifier.removeTrackFromAlbum(
        albumId: album.id,
        trackId: track.id,
      );
    } else {
      await notifier.addTrackToAlbum(albumId: album.id, track: track);
    }
  }
}

class _SavedCollectionTile extends StatelessWidget {
  const _SavedCollectionTile({
    required this.leading,
    required this.title,
    required this.subtitle,
    required this.isSelected,
    required this.onTap,
  });

  final Widget leading;
  final String title;
  final String subtitle;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 9),
          child: Row(
            children: <Widget>[
              leading,
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                            fontWeight: FontWeight.w600,
                            color: DajovColors.textPrimary,
                          ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: DajovColors.textSecondary,
                          ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 180),
                transitionBuilder: (Widget child, Animation<double> anim) =>
                    ScaleTransition(scale: anim, child: child),
                child: isSelected
                    ? const Icon(
                        Icons.check_circle_rounded,
                        key: ValueKey<bool>(true),
                        color: DajovColors.cyan,
                        size: 28,
                      )
                    : const Icon(
                        Icons.add_circle_outline_rounded,
                        key: ValueKey<bool>(false),
                        color: DajovColors.textSecondary,
                        size: 28,
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
