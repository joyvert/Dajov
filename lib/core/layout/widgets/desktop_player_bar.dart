import 'dart:async';

import 'package:dajov/app/navigation/navigation_provider.dart';
import 'package:dajov/core/constants/app_breakpoints.dart';
import 'package:dajov/core/constants/app_durations.dart';
import 'package:dajov/core/layout/widgets/track_artwork.dart';
import 'package:dajov/core/theme/dajov_colors.dart';
import 'package:dajov/core/theme/dajov_glass.dart';
import 'package:dajov/core/theme/dajov_typography.dart';
import 'package:dajov/core/utils/duration_formatter.dart';
import 'package:dajov/features/dedications/domain/entities/track_dedication.dart';
import 'package:dajov/features/dedications/presentation/providers/dedications_provider.dart';
import 'package:dajov/features/dedications/presentation/widgets/dedication_sheets.dart';
import 'package:dajov/features/library/presentation/widgets/add_to_album_dialog.dart';
import 'package:dajov/features/library/presentation/widgets/save_to_library_sheet.dart';
import 'package:dajov/features/player/domain/entities/dajov_track.dart';
import 'package:dajov/features/player/presentation/providers/player_ui_provider.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class DesktopPlayerBar extends ConsumerWidget {
  const DesktopPlayerBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final DajovTrack track = ref.watch(
      playerUiProvider.select((PlayerUiState s) => s.currentTrack),
    );
    final bool isFavorite = ref.watch(
      playerUiProvider.select((PlayerUiState s) => s.isCurrentFavorite),
    );
    final TrackDedication? dedication = ref.watch(
      dedicationsProvider.select(
        (Map<String, TrackDedication> map) => map[track.id],
      ),
    );

    return DajovGlassContainer.dock(
      height: AppBreakpoints.desktopPlayerBarHeight,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      child: Row(
        children: <Widget>[
          Expanded(
            flex: 3,
            child: _TrackMetadataSection(
              track: track,
              dedication: dedication,
              isFavorite: isFavorite,
              onToggleFavorite: () => unawaited(
                showSaveToLibrarySheet(
                  context,
                  ref,
                  track: track,
                  autoAddFavoriteIfMissing: true,
                ),
              ),
              onOpenExpanded: () =>
                  ref.read(navigationProvider.notifier).setPlayerExpanded(true),
            ),
          ),
          const Expanded(
            flex: 4,
            child: _CenterTransportSection(),
          ),
          const Expanded(
            flex: 3,
            child: _RightUtilitySection(),
          ),
        ],
      ),
    );
  }
}

class _TrackMetadataSection extends StatelessWidget {
  const _TrackMetadataSection({
    required this.track,
    required this.dedication,
    required this.isFavorite,
    required this.onToggleFavorite,
    required this.onOpenExpanded,
  });

  final DajovTrack track;
  final TrackDedication? dedication;
  final bool isFavorite;
  final VoidCallback onToggleFavorite;
  final VoidCallback onOpenExpanded;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Expanded(
          child: InkWell(
            onTap: onOpenExpanded,
            borderRadius: BorderRadius.circular(14),
            child: Row(
              children: <Widget>[
                TrackArtwork(
                  track: track,
                  size: 54,
                  borderRadius: 14,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Flexible(
                            child: Text(
                              track.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context)
                                  .textTheme
                                  .titleSmall
                                  ?.copyWith(
                                    color: DajovColors.textPrimary,
                                    fontWeight: FontWeight.w700,
                                  ),
                            ),
                          ),
                          if (dedication != null) ...<Widget>[
                            const SizedBox(width: 6),
                            Tooltip(
                              message: 'Abrir dedicatoria oculta',
                              child: InkWell(
                                onTap: () => unawaited(
                                  showDedicationViewerSheet(
                                    context,
                                    track: track,
                                    dedication: dedication!,
                                  ),
                                ),
                                borderRadius: BorderRadius.circular(10),
                                child: const Icon(
                                  Icons.auto_awesome_rounded,
                                  size: 15,
                                  color: DajovColors.cyan,
                                ),
                              ),
                            ),
                          ],
                        ],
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
              ],
            ),
          ),
        ),
        const SizedBox(width: 4),
        IconButton(
          visualDensity: VisualDensity.compact,
          tooltip: 'Añadir a un álbum',
          onPressed: () => unawaited(
            showAddToAlbumDialog(context, track: track),
          ),
          icon: const Icon(
            Icons.playlist_add_rounded,
            size: 20,
            color: DajovColors.textSecondary,
          ),
        ),
        IconButton(
          visualDensity: VisualDensity.compact,
          tooltip: isFavorite ? 'Quitar de favoritos' : 'Añadir a favoritos',
          onPressed: onToggleFavorite,
          icon: Icon(
            isFavorite
                ? Icons.favorite_rounded
                : Icons.favorite_border_rounded,
            size: 20,
            color: isFavorite ? DajovColors.cyan : DajovColors.textSecondary,
          ),
        ),
      ],
    );
  }
}

class _CenterTransportSection extends ConsumerWidget {
  const _CenterTransportSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool isPlaying = ref.watch(
      playerUiProvider.select((PlayerUiState s) => s.isPlaying),
    );
    final bool isBusy = ref.watch(
      playerUiProvider.select((PlayerUiState s) => s.isBusy),
    );
    final bool isShuffle = ref.watch(
      playerUiProvider.select((PlayerUiState s) => s.isShuffleEnabled),
    );
    final PlaybackRepeatMode repeatMode = ref.watch(
      playerUiProvider.select((PlayerUiState s) => s.repeatMode),
    );
    final Duration position = ref.watch(
      playerUiProvider.select((PlayerUiState s) => s.position),
    );
    final Duration duration = ref.watch(
      playerUiProvider.select((PlayerUiState s) => s.effectiveDuration),
    );
    final double progress = ref.watch(
      playerUiProvider.select((PlayerUiState s) => s.progress),
    );
    final double bufferedProgress = ref.watch(
      playerUiProvider.select((PlayerUiState s) => s.bufferedProgress),
    );
    final PlayerUiNotifier notifier = ref.read(playerUiProvider.notifier);

    final TextStyle? timeStyle = Theme.of(context).textTheme.labelSmall;
    final TextStyle? tabularStyle = timeStyle == null
        ? null
        : DajovTypography.tabularTimestamp(timeStyle);

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            IconButton(
              tooltip: 'Aleatorio',
              iconSize: 22,
              visualDensity: VisualDensity.compact,
              onPressed: notifier.toggleShuffle,
              icon: Icon(
                Icons.shuffle_rounded,
                color:
                    isShuffle ? DajovColors.cyan : DajovColors.textSecondary,
              ),
            ),
            IconButton(
              tooltip: 'Anterior',
              iconSize: 32,
              visualDensity: VisualDensity.compact,
              onPressed: () => unawaited(notifier.previousTrack()),
              icon: const Icon(Icons.skip_previous_rounded),
            ),
            const SizedBox(width: 8),
            InkWell(
              onTap: () => unawaited(notifier.togglePlayPause()),
              borderRadius: BorderRadius.circular(26),
              child: Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: DajovColors.cyanGlowGradient,
                  boxShadow: <BoxShadow>[
                    BoxShadow(
                      color: DajovColors.cyan.withValues(alpha: 0.34),
                      blurRadius: 12,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: isBusy
                    ? const Padding(
                        padding: EdgeInsets.all(13),
                        child: CircularProgressIndicator(
                          strokeWidth: 2.6,
                          color: DajovColors.petrolDark,
                        ),
                      )
                    : Icon(
                        isPlaying
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                        color: DajovColors.petrolDark,
                        size: 32,
                      ),
              ),
            ),
            const SizedBox(width: 8),
            IconButton(
              tooltip: 'Siguiente',
              iconSize: 32,
              visualDensity: VisualDensity.compact,
              onPressed: () => unawaited(notifier.nextTrack()),
              icon: const Icon(Icons.skip_next_rounded),
            ),
            IconButton(
              tooltip: 'Repetir',
              iconSize: 22,
              visualDensity: VisualDensity.compact,
              onPressed: notifier.cycleRepeatMode,
              icon: Icon(
                repeatMode == PlaybackRepeatMode.one
                    ? Icons.repeat_one_rounded
                    : Icons.repeat_rounded,
                color: repeatMode == PlaybackRepeatMode.off
                    ? DajovColors.textSecondary
                    : DajovColors.cyan,
              ),
            ),
          ],
        ),
        Row(
          children: <Widget>[
            SizedBox(
              width: 40,
              child: Text(
                DurationFormatter.format(position),
                textAlign: TextAlign.right,
                style: tabularStyle?.copyWith(color: DajovColors.textSecondary),
              ),
            ),
            Expanded(
              child: SliderTheme(
                data: Theme.of(context).sliderTheme.copyWith(
                      trackHeight: 3,
                      thumbShape:
                          const RoundSliderThumbShape(enabledThumbRadius: 5),
                    ),
                child: Slider(
                  value: progress,
                  secondaryTrackValue: bufferedProgress,
                  onChanged: notifier.seekToFraction,
                ),
              ),
            ),
            SizedBox(
              width: 40,
              child: Text(
                DurationFormatter.format(duration),
                style: tabularStyle?.copyWith(color: DajovColors.textMuted),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _RightUtilitySection extends ConsumerWidget {
  const _RightUtilitySection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final PlaybackMode mode = ref.watch(
      playerUiProvider.select((PlayerUiState s) => s.mode),
    );
    final bool hasVideo = ref.watch(
      playerUiProvider.select((PlayerUiState s) => s.canUseVideo),
    );
    final bool isPlayingOffline = ref.watch(
      playerUiProvider.select((PlayerUiState s) => s.isPlayingOffline),
    );
    final bool isSwitchingMode = ref.watch(
      playerUiProvider.select((PlayerUiState s) => s.isSwitchingMode),
    );
    final String? qualityLabel = ref.watch(
      playerUiProvider.select((PlayerUiState s) => s.videoQualityLabel),
    );
    final double volume = ref.watch(
      playerUiProvider.select((PlayerUiState s) => s.volume),
    );
    final bool isMuted = ref.watch(
      playerUiProvider.select((PlayerUiState s) => s.isMuted),
    );
    final bool isRightPanelOpen = ref.watch(
      navigationProvider.select((NavigationState s) => s.isNowPlayingPanelOpen),
    );
    final bool isLyricsOpen = ref.watch(
      navigationProvider.select((NavigationState s) => s.isLyricsOpen),
    );
    final PlayerUiNotifier notifier = ref.read(playerUiProvider.notifier);

    final bool isVideoActive = mode == PlaybackMode.video;

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final bool showVolumeSlider = constraints.maxWidth >= 370;
        final bool showLyricsButton = constraints.maxWidth >= 290;
        final bool showModeLabel = constraints.maxWidth >= 235;
        final bool showRightPanelToggle = constraints.maxWidth >= 255;

        return Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: <Widget>[
            Tooltip(
              message: isPlayingOffline
                  ? 'Solo audio disponible sin conexión'
                  : (hasVideo
                      ? 'Alternar Audio / Video manteniendo el segundo'
                      : 'Esta pista no dispone de videoclip oficial'),
              child: InkWell(
                onTap: (hasVideo && !isSwitchingMode)
                    ? () {
                        unawaited(notifier.togglePlaybackMode());
                        if (!isVideoActive) {
                          ref
                              .read(navigationProvider.notifier)
                              .setPlayerExpanded(true);
                        }
                      }
                    : null,
                borderRadius: BorderRadius.circular(20),
                child: AnimatedContainer(
                  duration: AppDurations.fast,
                  curve: AppDurations.curveStandard,
                  padding: EdgeInsets.symmetric(
                    horizontal: showModeLabel ? 11 : 9,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: isVideoActive
                        ? DajovColors.cyan.withValues(alpha: 0.20)
                        : DajovColors.petrolElevated.withValues(alpha: 0.75),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: isVideoActive
                          ? DajovColors.cyan
                          : DajovColors.hairlineBorder,
                    ),
                  ),
                  child: AnimatedSwitcher(
                    duration: AppDurations.fast,
                    child: Row(
                      key: ValueKey<String>(
                        '$isVideoActive-$isSwitchingMode-$showModeLabel',
                      ),
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        if (isSwitchingMode)
                          const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: DajovColors.cyanBright,
                            ),
                          )
                        else
                          Icon(
                            isVideoActive
                                ? Icons.videocam_rounded
                                : Icons.music_note_rounded,
                            size: 16,
                            color: hasVideo
                                ? (isVideoActive
                                    ? DajovColors.cyanBright
                                    : DajovColors.textPrimary)
                                : DajovColors.textMuted,
                          ),
                        if (showModeLabel) ...<Widget>[
                          const SizedBox(width: 6),
                          Text(
                            isVideoActive
                                ? (qualityLabel ?? 'Video HD')
                                : 'Audio',
                            style: Theme.of(context)
                                .textTheme
                                .labelMedium
                                ?.copyWith(
                                  color: hasVideo
                                      ? (isVideoActive
                                          ? DajovColors.cyanBright
                                          : DajovColors.textPrimary)
                                      : DajovColors.textMuted,
                                  fontWeight: FontWeight.w600,
                                ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 4),
            IconButton(
              tooltip: isMuted ? 'Activar sonido' : 'Silenciar',
              visualDensity: VisualDensity.compact,
              onPressed: notifier.toggleMute,
              icon: Icon(
                isMuted || volume == 0
                    ? Icons.volume_off_rounded
                    : volume < 0.5
                        ? Icons.volume_down_rounded
                        : Icons.volume_up_rounded,
                size: 20,
                color: DajovColors.textSecondary,
              ),
            ),
            if (showVolumeSlider)
              Tooltip(
                message: 'Volumen: ${(volume * 100).round()}%',
                child: SizedBox(
                  width: 96,
                  child: Slider(
                    min: 0.0,
                    max: kIsWeb ? 1.0 : 1.25,
                    activeColor: volume > 1.0
                        ? DajovColors.cyanBright
                        : DajovColors.cyan,
                    value: (isMuted ? 0.0 : volume)
                        .clamp(0.0, kIsWeb ? 1.0 : 1.25),
                    onChanged: notifier.setVolume,
                  ),
                ),
              ),
            if (showLyricsButton)
              IconButton(
                tooltip: 'Letras sincronizadas (LRCLIB)',
                visualDensity: VisualDensity.compact,
                onPressed: () => ref
                    .read(navigationProvider.notifier)
                    .openPlayerWithLyrics(),
                icon: Icon(
                  isLyricsOpen ? Icons.lyrics_rounded : Icons.lyrics_outlined,
                  size: 19,
                  color: isLyricsOpen
                      ? DajovColors.cyan
                      : DajovColors.textSecondary,
                ),
              ),
            if (showRightPanelToggle)
              IconButton(
                tooltip: isRightPanelOpen
                    ? 'Ocultar panel Ahora sonando'
                    : 'Mostrar panel Ahora sonando',
                visualDensity: VisualDensity.compact,
                onPressed: () => ref
                    .read(navigationProvider.notifier)
                    .toggleNowPlayingPanel(),
                icon: Icon(
                  Icons.view_sidebar_outlined,
                  size: 19,
                  color: isRightPanelOpen
                      ? DajovColors.cyan
                      : DajovColors.textSecondary,
                ),
              ),
            IconButton(
              tooltip: 'Vista inmersiva',
              visualDensity: VisualDensity.compact,
              onPressed: () =>
                  ref.read(navigationProvider.notifier).setPlayerExpanded(true),
              icon: const Icon(
                Icons.open_in_full_rounded,
                size: 19,
                color: DajovColors.textSecondary,
              ),
            ),
          ],
        );
      },
    );
  }
}
