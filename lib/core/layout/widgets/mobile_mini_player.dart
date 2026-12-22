import 'dart:async';

import 'package:dajov/core/constants/app_breakpoints.dart';
import 'package:dajov/core/layout/widgets/track_artwork.dart';
import 'package:dajov/core/theme/dajov_colors.dart';
import 'package:dajov/core/theme/dajov_glass.dart';
import 'package:dajov/features/player/domain/entities/dajov_track.dart';
import 'package:dajov/features/player/presentation/providers/player_ui_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class MobileMiniPlayer extends ConsumerWidget {
  const MobileMiniPlayer({
    super.key,
    required this.onTap,
    required this.onVerticalDragUpdate,
    required this.onVerticalDragEnd,
  });

  final VoidCallback onTap;
  final GestureDragUpdateCallback onVerticalDragUpdate;
  final GestureDragEndCallback onVerticalDragEnd;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final DajovTrack track = ref.watch(
      playerUiProvider.select((PlayerUiState s) => s.currentTrack),
    );
    final bool isPlaying = ref.watch(
      playerUiProvider.select((PlayerUiState s) => s.isPlaying),
    );
    final bool isBusy = ref.watch(
      playerUiProvider.select((PlayerUiState s) => s.isBusy),
    );
    final PlaybackMode mode = ref.watch(
      playerUiProvider.select((PlayerUiState s) => s.mode),
    );
    final String? qualityLabel = ref.watch(
      playerUiProvider.select((PlayerUiState s) => s.videoQualityLabel),
    );
    final double progress = ref.watch(
      playerUiProvider.select((PlayerUiState s) => s.progress),
    );
    final PlayerUiNotifier notifier = ref.read(playerUiProvider.notifier);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      onVerticalDragUpdate: onVerticalDragUpdate,
      onVerticalDragEnd: onVerticalDragEnd,
      child: DajovGlassContainer(
        height: AppBreakpoints.mobileMiniPlayerHeight,
        style: GlassStyle.pill.copyWithStyle(
          blurSigma: 0.0,
          borderRadius: 20,
        ),
        padding: const EdgeInsets.fromLTRB(10, 6, 8, 4),
        child: Column(
          children: <Widget>[
            Container(
              width: 34,
              height: 3.5,
              decoration: BoxDecoration(
                color: DajovColors.textPrimary.withValues(alpha: 0.25),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 4),
            Expanded(
              child: Row(
                children: <Widget>[
                  TrackArtwork(
                    track: track,
                    size: 42,
                    borderRadius: 11,
                  ),
                  const SizedBox(width: 10),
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
                            if (mode == PlaybackMode.video) ...<Widget>[
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 5,
                                  vertical: 1.5,
                                ),
                                decoration: BoxDecoration(
                                  color:
                                      DajovColors.cyan.withValues(alpha: 0.2),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  qualityLabel ?? 'HD',
                                  style: Theme.of(context)
                                      .textTheme
                                      .labelSmall
                                      ?.copyWith(
                                        color: DajovColors.cyanBright,
                                        fontSize: 9,
                                        fontWeight: FontWeight.w800,
                                      ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        Text(
                          track.artist,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style:
                              Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: DajovColors.textSecondary,
                                  ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: () => unawaited(notifier.togglePlayPause()),
                    icon: isBusy
                        ? SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.2,
                              color: DajovColors.cyanBright,
                            ),
                          )
                        : Icon(
                            isPlaying
                                ? Icons.pause_rounded
                                : Icons.play_arrow_rounded,
                            color: DajovColors.cyanBright,
                            size: 26,
                          ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: () => unawaited(notifier.nextTrack()),
                    icon: const Icon(
                      Icons.skip_next_rounded,
                      color: DajovColors.textPrimary,
                      size: 24,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 3),
            ClipRRect(
              borderRadius: BorderRadius.circular(2),
              child: LinearProgressIndicator(
                value: isBusy ? null : progress,
                minHeight: 2.5,
                backgroundColor:
                    DajovColors.textPrimary.withValues(alpha: 0.12),
                valueColor:
                    AlwaysStoppedAnimation<Color>(DajovColors.cyan),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

extension on GlassStyle {
  GlassStyle copyWithStyle({
    double? blurSigma,
    required double borderRadius,
  }) {
    return GlassStyle(
      blurSigma: blurSigma ?? this.blurSigma,
      tintColor: tintColor,
      borderColor: borderColor,
      borderWidth: borderWidth,
      borderRadius: BorderRadius.circular(borderRadius),
      boxShadow: boxShadow,
    );
  }
}
