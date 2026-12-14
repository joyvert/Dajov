import 'dart:async';

import 'package:dajov/app/navigation/navigation_provider.dart';
import 'package:dajov/core/layout/widgets/track_artwork.dart';
import 'package:dajov/core/theme/dajov_colors.dart';
import 'package:dajov/core/theme/dajov_glass.dart';
import 'package:dajov/features/dedications/domain/entities/track_dedication.dart';
import 'package:dajov/features/dedications/presentation/providers/dedications_provider.dart';
import 'package:dajov/features/dedications/presentation/widgets/dedication_sheets.dart';
import 'package:dajov/features/library/presentation/widgets/add_to_album_dialog.dart';
import 'package:dajov/features/player/domain/entities/dajov_track.dart';
import 'package:dajov/features/player/presentation/providers/player_ui_provider.dart';
import 'package:dajov/features/profile/presentation/screens/google_auth_gate_screen.dart';
import 'package:dajov/features/share_cards/presentation/widgets/share_card_studio_sheet.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class DesktopNowPlayingPanel extends ConsumerWidget {
  const DesktopNowPlayingPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final PlayerUiState playerState = ref.watch(playerUiProvider);
    final DajovTrack track = playerState.currentTrack;
    final TrackDedication? dedication = ref.watch(
      dedicationsProvider.select(
        (Map<String, TrackDedication> map) => map[track.id],
      ),
    );
    final DajovTrack? nextTrack = _resolveNextTrack(playerState);

    return Container(
      width: 312,
      decoration: BoxDecoration(
        color: DajovColors.petrolDark.withValues(alpha: 0.72),
        border: const Border(
          left: BorderSide(color: DajovColors.hairlineBorder),
        ),
      ),
      child: SafeArea(
        left: false,
        bottom: false,
        child: ListView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    track.album,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          color: DajovColors.cyanBright,
                        ),
                  ),
                ),
                IconButton(
                  tooltip: 'Ocultar panel derecho',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => ref
                      .read(navigationProvider.notifier)
                      .toggleNowPlayingPanel(),
                  icon: const Icon(
                    Icons.close_rounded,
                    size: 18,
                    color: DajovColors.textSecondary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Center(
              child: GestureDetector(
                onTap: () => ref
                    .read(navigationProvider.notifier)
                    .setPlayerExpanded(true),
                child: TrackArtwork(
                  track: track,
                  size: 276,
                  borderRadius: 18,
                  showAmbientGlow: true,
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        track.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleMedium,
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
                IconButton(
                  tooltip: 'Añadir a un álbum',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => unawaited(
                    showAddToAlbumDialog(context, track: track),
                  ),
                  icon: const Icon(
                    Icons.playlist_add_rounded,
                    color: DajovColors.cyanBright,
                  ),
                ),
                IconButton(
                  tooltip: playerState.isCurrentFavorite
                      ? 'Quitar de favoritos'
                      : 'Añadir a favoritos',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => unawaited(() async {
                    final bool allowed = await requireCloudSignIn(
                      context,
                      actionDescription:
                          'Inicia sesión para guardar canciones en tus favoritas.',
                    );
                    if (allowed) {
                      ref
                          .read(playerUiProvider.notifier)
                          .toggleFavorite(track.id);
                    }
                  }()),
                  icon: Icon(
                    playerState.isCurrentFavorite
                        ? Icons.favorite_rounded
                        : Icons.favorite_border_rounded,
                    color: playerState.isCurrentFavorite
                        ? DajovColors.cyan
                        : DajovColors.textSecondary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: DajovColors.cyanBright,
                  side: const BorderSide(color: DajovColors.glassBorder),
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: () => ref
                    .read(navigationProvider.notifier)
                    .openPlayerWithLyrics(),
                icon: const Icon(Icons.lyrics_outlined, size: 18),
                label: const Text('Letras sincronizadas'),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: <Widget>[
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: dedication != null
                          ? DajovColors.cyanBright
                          : DajovColors.textSecondary,
                      side: BorderSide(
                        color: dedication != null
                            ? DajovColors.cyan
                            : DajovColors.hairlineBorder,
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: () {
                      if (dedication != null) {
                        unawaited(
                          showDedicationViewerSheet(
                            context,
                            track: track,
                            dedication: dedication,
                          ),
                        );
                      } else {
                        unawaited(
                          showDedicationEditorSheet(context, track: track),
                        );
                      }
                    },
                    icon: const Icon(Icons.auto_awesome_rounded, size: 16),
                    label: Text(dedication != null ? 'Ver nota' : 'Dedicar'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: DajovColors.textPrimary,
                      side: const BorderSide(color: DajovColors.hairlineBorder),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: () =>
                        unawaited(showShareCardStudioSheet(context)),
                    icon: const Icon(Icons.share_rounded, size: 16),
                    label: const Text('Tarjeta'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            // Tarjeta: Información sobre el artista (estilo Spotify)
            DajovGlassContainer.panel(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'Información sobre el artista',
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: <Widget>[
                      CircleAvatar(
                        radius: 20,
                        backgroundColor:
                            DajovColors.cyan.withValues(alpha: 0.18),
                        child: Text(
                          track.artist.isNotEmpty
                              ? track.artist[0].toUpperCase()
                              : 'D',
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(color: DajovColors.cyanBright),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Row(
                          children: <Widget>[
                            Flexible(
                              child: Text(
                                track.artist,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.titleSmall
                                    ?.copyWith(
                                      color: DajovColors.textPrimary,
                                    ),
                              ),
                            ),
                            const SizedBox(width: 5),
                            const Icon(
                              Icons.verified_rounded,
                              size: 16,
                              color: DajovColors.cyan,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Disponible en Dajov con audio de alta fidelidad${track.hasOfficialVideo ? ' y videoclip oficial en HD.' : '.'}',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: DajovColors.textSecondary,
                        ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            // Tarjeta: Créditos y calidad
            DajovGlassContainer.panel(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'Créditos y flujo',
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                  const SizedBox(height: 10),
                  _CreditRow(label: 'Artista principal', value: track.artist),
                  const SizedBox(height: 6),
                  _CreditRow(label: 'Álbum', value: track.album),
                  const SizedBox(height: 6),
                  _CreditRow(
                    label: 'Calidad activa',
                    value: playerState.mode == PlaybackMode.video
                        ? (playerState.videoQualityLabel ?? 'Video HD')
                        : (playerState.audioBitrateKbps != null
                            ? 'Audio ${playerState.audioBitrateKbps} kbps'
                            : 'Audio HQ'),
                  ),
                ],
              ),
            ),
            if (nextTrack != null) ...<Widget>[
              const SizedBox(height: 14),
              DajovGlassContainer.panel(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'A continuación',
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                    const SizedBox(height: 10),
                    InkWell(
                      onTap: () => unawaited(
                        ref
                            .read(playerUiProvider.notifier)
                            .selectTrack(nextTrack),
                      ),
                      borderRadius: BorderRadius.circular(12),
                      child: Row(
                        children: <Widget>[
                          TrackArtwork(
                            track: nextTrack,
                            size: 44,
                            borderRadius: 10,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  nextTrack.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context)
                                      .textTheme
                                      .labelLarge
                                      ?.copyWith(
                                        color: DajovColors.textPrimary,
                                      ),
                                ),
                                Text(
                                  nextTrack.artist,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  DajovTrack? _resolveNextTrack(PlayerUiState state) {
    if (state.queue.length <= 1) return null;
    final int currentIndex = state.queue.indexWhere(
      (DajovTrack item) => item.id == state.currentTrack.id,
    );
    final int nextIndex =
        currentIndex < 0 ? 0 : (currentIndex + 1) % state.queue.length;
    return state.queue[nextIndex];
  }
}

class _CreditRow extends StatelessWidget {
  const _CreditRow({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: DajovColors.textPrimary,
                    ),
              ),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: DajovColors.textMuted,
                    ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
