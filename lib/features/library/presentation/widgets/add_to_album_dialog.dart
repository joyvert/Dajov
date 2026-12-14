import 'package:dajov/core/theme/dajov_colors.dart';
import 'package:dajov/features/library/domain/entities/dajov_album.dart';
import 'package:dajov/features/library/presentation/providers/albums_provider.dart';
import 'package:dajov/features/library/presentation/widgets/album_cover_card.dart';
import 'package:dajov/features/library/presentation/widgets/create_album_dialog.dart';
import 'package:dajov/features/player/domain/entities/dajov_track.dart';
import 'package:dajov/features/profile/presentation/screens/google_auth_gate_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

Future<void> showAddToAlbumDialog(
  BuildContext context, {
  required DajovTrack track,
}) async {
  final bool allowed = await requireCloudSignIn(
    context,
    actionDescription:
        'Inicia sesión para guardar canciones en tus álbumes personales.',
  );
  if (!allowed || !context.mounted) return;

  return showDialog<void>(
    context: context,
    builder: (BuildContext dialogContext) {
      return _AddToAlbumDialog(track: track);
    },
  );
}

class _AddToAlbumDialog extends ConsumerWidget {
  const _AddToAlbumDialog({required this.track});

  final DajovTrack track;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final List<DajovAlbum> userAlbums = ref.watch(
      albumsProvider.select((AlbumsState s) => s.userAlbums),
    );

    return AlertDialog(
      title: const Text('Añadir a un álbum'),
      content: SizedBox(
        width: 380,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              '${track.title} • ${track.artist}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: DajovColors.cyanBright,
                  ),
            ),
            const SizedBox(height: 14),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: DajovColors.cyanBright,
                side: const BorderSide(color: DajovColors.cyan),
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onPressed: () async {
                Navigator.of(context).pop();
                final DajovAlbum? created = await showCreateAlbumDialog(
                  context,
                  preselectedTrack: track,
                );
                if (created != null && context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      backgroundColor: DajovColors.petrolElevated,
                      content: Text(
                        'Álbum "${created.title}" creado con "${track.title}".',
                        style: const TextStyle(color: DajovColors.textPrimary),
                      ),
                    ),
                  );
                }
              },
              icon: const Icon(Icons.add_rounded),
              label: const Text('Crear nuevo álbum con esta pista'),
            ),
            const SizedBox(height: 12),
            if (userAlbums.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  'Aún no tienes álbumes propios. Crea el primero arriba.',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              )
            else
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 240),
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: userAlbums.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 6),
                  itemBuilder: (BuildContext context, int index) {
                    final DajovAlbum album = userAlbums[index];
                    final bool alreadyIn = album.tracks
                        .any((DajovTrack item) => item.id == track.id);

                    return ListTile(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      tileColor:
                          DajovColors.petrolElevated.withValues(alpha: 0.45),
                      leading: AlbumArtThumbnail(
                        album: album,
                        size: 42,
                        borderRadius: 8,
                      ),
                      title: Text(
                        album.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text('${album.tracks.length} pistas'),
                      trailing: Icon(
                        alreadyIn
                            ? Icons.check_circle_rounded
                            : Icons.add_circle_outline_rounded,
                        color: alreadyIn
                            ? DajovColors.success
                            : DajovColors.cyan,
                      ),
                      onTap: () async {
                        final bool added = await ref
                            .read(albumsProvider.notifier)
                            .addTrackToAlbum(albumId: album.id, track: track);
                        if (!context.mounted) return;
                        Navigator.of(context).pop();
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            backgroundColor: DajovColors.petrolElevated,
                            content: Text(
                              added
                                  ? 'Añadida a "${album.title}".'
                                  : 'Esta pista ya está en "${album.title}".',
                              style: const TextStyle(
                                color: DajovColors.textPrimary,
                              ),
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cerrar'),
        ),
      ],
    );
  }
}
