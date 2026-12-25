import 'dart:async';
import 'dart:ui' as ui;

import 'package:dajov/app/navigation/app_destination.dart';
import 'package:dajov/app/navigation/navigation_provider.dart';
import 'package:dajov/core/constants/app_durations.dart';
import 'package:dajov/core/layout/widgets/track_artwork.dart';
import 'package:dajov/core/layout/widgets/web_youtube_persistent_overlay.dart';
import 'package:dajov/core/platform/android_background_bridge.dart';
import 'package:dajov/core/theme/ambient_palette_provider.dart';
import 'package:dajov/core/theme/dajov_colors.dart';
import 'package:dajov/core/theme/dajov_glass.dart';
import 'package:dajov/core/theme/dajov_typography.dart';
import 'package:dajov/core/utils/duration_formatter.dart';
import 'package:dajov/features/dedications/domain/entities/track_dedication.dart';
import 'package:dajov/features/dedications/presentation/providers/dedications_provider.dart';
import 'package:dajov/features/dedications/presentation/widgets/dedication_sheets.dart';
import 'package:dajov/features/library/presentation/widgets/save_to_library_sheet.dart';
import 'package:dajov/features/listen_together/presentation/providers/listen_together_provider.dart';
import 'package:dajov/features/listen_together/presentation/widgets/floating_reactions_overlay.dart';
import 'package:dajov/features/lyrics/presentation/widgets/synced_lyrics_view.dart';
import 'package:dajov/features/player/domain/entities/dajov_track.dart';
import 'package:dajov/features/player/presentation/providers/player_engine_providers.dart';
import 'package:dajov/features/player/presentation/providers/player_ui_provider.dart';
import 'package:dajov/features/player/presentation/widgets/equalizer_studio_sheet.dart';
import 'package:dajov/features/share_cards/presentation/widgets/share_card_studio_sheet.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:media_kit_video/media_kit_video.dart';

class ExpandedPlayerSheet extends ConsumerWidget {
  const ExpandedPlayerSheet({
    super.key,
    required this.onCollapse,
    this.onVerticalDragUpdate,
    this.onVerticalDragEnd,
  });

  final VoidCallback onCollapse;
  final GestureDragUpdateCallback? onVerticalDragUpdate;
  final GestureDragEndCallback? onVerticalDragEnd;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final PlayerUiState playerState = ref.watch(playerUiProvider);
    final PlayerUiNotifier notifier = ref.read(playerUiProvider.notifier);
    final VideoController? videoController = ref.watch(videoControllerProvider);
    final bool isLyricsOpen = ref.watch(
      navigationProvider.select((NavigationState s) => s.isLyricsOpen),
    );
    final bool isInListenRoom = ref.watch(
      listenTogetherProvider.select((ListenTogetherState s) => s.isInRoom),
    );
    final DajovTrack track = playerState.currentTrack;
    final TrackDedication? dedication = ref.watch(
      dedicationsProvider.select(
        (Map<String, TrackDedication> map) => map[track.id],
      ),
    );
    final VoidCallback onToggleLyrics =
        ref.read(navigationProvider.notifier).toggleLyrics;
    void onOpenRooms() {
      ref.read(navigationProvider.notifier).setDestination(AppDestination.rooms);
    }

    final bool hasWebDynamicVideoBg = kIsWeb &&
        playerState.hasActiveStream &&
        track.hasOfficialVideo;

    return Material(
      color: hasWebDynamicVideoBg ? Colors.transparent : DajovColors.canvas,
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          AmbientBackdrop(
            intensity: hasWebDynamicVideoBg ? 0.58 : 1.0,
            canvasOpacity: hasWebDynamicVideoBg ? 0.48 : 1.0,
          ),
          if (!kIsWeb &&
              videoController != null &&
              playerState.hasActiveStream &&
              playerState.mode == PlaybackMode.video &&
              playerState.canUseVideo)
            _NativeVideoBackdrop(controller: videoController),
          SafeArea(
            child: LayoutBuilder(
              builder: (BuildContext context, BoxConstraints constraints) {
                final bool isWide = constraints.maxWidth >= 820;
                return Stack(
                  fit: StackFit.expand,
                  children: <Widget>[
                    Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: isWide ? 40 : 20,
                        vertical: 14,
                      ),
                      child: Column(
                        children: <Widget>[
                          GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onVerticalDragUpdate: onVerticalDragUpdate,
                            onVerticalDragEnd: onVerticalDragEnd,
                            child: _SheetTopBar(
                              track: track,
                              mode: playerState.mode,
                              canUseVideo: playerState.canUseVideo,
                              isPlayingOffline: playerState.isPlayingOffline,
                              isSwitchingMode: playerState.isSwitchingMode,
                              qualityLabel: playerState.videoQualityLabel,
                              onCollapse: onCollapse,
                              onToggleMode: () =>
                                  unawaited(notifier.togglePlaybackMode()),
                            ),
                          ),
                          if (playerState.errorMessage != null) ...<Widget>[
                            const SizedBox(height: 10),
                            _ErrorRetryBanner(
                              message: playerState.errorMessage!,
                              onRetry: () =>
                                  unawaited(notifier.retryCurrentTrack()),
                            ),
                          ],
                          const SizedBox(height: 16),
                          Expanded(
                            child: isWide
                                ? _WidePlayerBody(
                                    playerState: playerState,
                                    notifier: notifier,
                                    videoController: videoController,
                                    dedication: dedication,
                                    isLyricsOpen: isLyricsOpen,
                                    isInListenRoom: isInListenRoom,
                                    onToggleLyrics: onToggleLyrics,
                                    onOpenRooms: onOpenRooms,
                                  )
                                : _CompactPlayerBody(
                                    playerState: playerState,
                                    notifier: notifier,
                                    videoController: videoController,
                                    dedication: dedication,
                                    isLyricsOpen: isLyricsOpen,
                                    isInListenRoom: isInListenRoom,
                                    onToggleLyrics: onToggleLyrics,
                                    onOpenRooms: onOpenRooms,
                                  ),
                          ),
                        ],
                      ),
                    ),
                    Positioned(
                      left: isWide ? 40 : 18,
                      bottom: 14,
                      child: const _HeadphonesConnectedBadge(),
                    ),
                  ],
                );
              },
            ),
          ),
          const FloatingReactionsOverlay(),
        ],
      ),
    );
  }
}

class _ErrorRetryBanner extends StatelessWidget {
  const _ErrorRetryBanner({
    required this.message,
    required this.onRetry,
  });

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return DajovGlassContainer(
      style: GlassStyle(
        blurSigma: 14,
        tintColor: DajovColors.error.withValues(alpha: 0.16),
        borderColor: DajovColors.error.withValues(alpha: 0.45),
        borderRadius: const BorderRadius.all(Radius.circular(14)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      child: Row(
        children: <Widget>[
          const Icon(
            Icons.error_outline_rounded,
            size: 18,
            color: DajovColors.error,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: DajovColors.textPrimary,
                  ),
            ),
          ),
          TextButton(
            onPressed: onRetry,
            child: const Text('Reintentar'),
          ),
        ],
      ),
    );
  }
}

class _SheetTopBar extends StatelessWidget {
  const _SheetTopBar({
    required this.track,
    required this.mode,
    required this.canUseVideo,
    required this.isPlayingOffline,
    required this.isSwitchingMode,
    required this.qualityLabel,
    required this.onCollapse,
    required this.onToggleMode,
  });

  final DajovTrack track;
  final PlaybackMode mode;
  final bool canUseVideo;
  final bool isPlayingOffline;
  final bool isSwitchingMode;
  final String? qualityLabel;
  final VoidCallback onCollapse;
  final VoidCallback onToggleMode;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          width: 40,
          height: 4,
          decoration: BoxDecoration(
            color: DajovColors.textPrimary.withValues(alpha: 0.28),
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: <Widget>[
            IconButton(
              tooltip: 'Minimizar reproductor',
              onPressed: onCollapse,
              icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 30),
            ),
            const Spacer(),
            _AudioVideoSwitchPill(
              mode: mode,
              hasOfficialVideo: canUseVideo,
              isOfflineLocked: isPlayingOffline,
              isSwitching: isSwitchingMode,
              qualityLabel: qualityLabel,
              onToggle: onToggleMode,
            ),
            const Spacer(),
            IconButton(
              tooltip: 'Opciones de pista',
              onPressed: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    backgroundColor: DajovColors.petrolElevated,
                    content: Text(
                      'Álbum: ${track.album}',
                      style: const TextStyle(color: DajovColors.textPrimary),
                    ),
                    duration: const Duration(seconds: 2),
                  ),
                );
              },
              icon: const Icon(Icons.more_horiz_rounded),
            ),
          ],
        ),
      ],
    );
  }
}

class _AudioVideoSwitchPill extends StatelessWidget {
  const _AudioVideoSwitchPill({
    required this.mode,
    required this.hasOfficialVideo,
    required this.isOfflineLocked,
    required this.isSwitching,
    required this.qualityLabel,
    required this.onToggle,
  });

  final PlaybackMode mode;
  final bool hasOfficialVideo;
  final bool isOfflineLocked;
  final bool isSwitching;
  final String? qualityLabel;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final String videoLabel = !hasOfficialVideo
        ? 'Sin Video'
        : (qualityLabel != null && mode == PlaybackMode.video
            ? 'Video $qualityLabel'
            : 'Video HD');

    return DajovGlassContainer.pill(
      padding: const EdgeInsets.all(4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          _SwitchSegment(
            label: isOfflineLocked ? 'Audio Local' : 'Audio',
            icon: Icons.music_note_rounded,
            isSelected: mode == PlaybackMode.audio,
            isEnabled: !isSwitching,
            onTap: (mode == PlaybackMode.audio || isSwitching)
                ? null
                : onToggle,
          ),
          if (!isOfflineLocked) ...<Widget>[
            const SizedBox(width: 4),
            _SwitchSegment(
              label: videoLabel,
              icon: Icons.videocam_rounded,
              isSelected: mode == PlaybackMode.video,
              isEnabled: hasOfficialVideo && !isSwitching,
              onTap: (!hasOfficialVideo ||
                      mode == PlaybackMode.video ||
                      isSwitching)
                  ? null
                  : onToggle,
            ),
          ],
        ],
      ),
    );
  }
}

class _SwitchSegment extends StatelessWidget {
  const _SwitchSegment({
    required this.label,
    required this.icon,
    required this.isSelected,
    required this.isEnabled,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool isSelected;
  final bool isEnabled;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: AnimatedContainer(
        duration: AppDurations.fast,
        curve: AppDurations.curveStandard,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: isSelected ? DajovColors.cyanGlowGradient : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              icon,
              size: 16,
              color: !isEnabled
                  ? DajovColors.textMuted
                  : (isSelected
                      ? DajovColors.petrolDark
                      : DajovColors.textSecondary),
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: !isEnabled
                        ? DajovColors.textMuted
                        : (isSelected
                            ? DajovColors.petrolDark
                            : DajovColors.textPrimary),
                    fontWeight: FontWeight.w700,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CompactPlayerBody extends StatelessWidget {
  const _CompactPlayerBody({
    required this.playerState,
    required this.notifier,
    required this.videoController,
    required this.dedication,
    required this.isLyricsOpen,
    required this.isInListenRoom,
    required this.onToggleLyrics,
    required this.onOpenRooms,
  });

  final PlayerUiState playerState;
  final PlayerUiNotifier notifier;
  final VideoController? videoController;
  final TrackDedication? dedication;
  final bool isLyricsOpen;
  final bool isInListenRoom;
  final VoidCallback onToggleLyrics;
  final VoidCallback onOpenRooms;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        Expanded(
          child: AnimatedSwitcher(
            duration: AppDurations.normal,
            switchInCurve: AppDurations.curveStandard,
            switchOutCurve: AppDurations.curveStandard,
            child: isLyricsOpen
                ? const SyncedLyricsView(
                    key: ValueKey<String>('mobile-lyrics'),
                    compact: true,
                  )
                : _MobileSwipeableMediaStage(
                    key: const ValueKey<String>('mobile-stage'),
                    playerState: playerState,
                    videoController: videoController,
                    onModeSwiped: (PlaybackMode targetMode) {
                      unawaited(notifier.setPlaybackMode(targetMode));
                    },
                  ),
          ),
        ),
        const SizedBox(height: 16),
        _ExpandedControlsPanel(
          playerState: playerState,
          notifier: notifier,
          dedication: dedication,
          isLyricsOpen: isLyricsOpen,
          isInListenRoom: isInListenRoom,
          onToggleLyrics: onToggleLyrics,
          onOpenRooms: onOpenRooms,
        ),
      ],
    );
  }
}

class _MobileSwipeableMediaStage extends StatefulWidget {
  const _MobileSwipeableMediaStage({
    super.key,
    required this.playerState,
    required this.videoController,
    required this.onModeSwiped,
  });

  final PlayerUiState playerState;
  final VideoController? videoController;
  final ValueChanged<PlaybackMode> onModeSwiped;

  @override
  State<_MobileSwipeableMediaStage> createState() =>
      _MobileSwipeableMediaStageState();
}

class _MobileSwipeableMediaStageState
    extends State<_MobileSwipeableMediaStage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _slideController;

  double _targetSlideFor(PlayerUiState state) {
    if (!state.canUseVideo) return 0.0;
    return state.mode == PlaybackMode.video ? 1.0 : 0.0;
  }

  @override
  void initState() {
    super.initState();
    _slideController = AnimationController(
      vsync: this,
      value: _targetSlideFor(widget.playerState),
      duration: const Duration(milliseconds: 280),
    );
  }

  @override
  void didUpdateWidget(covariant _MobileSwipeableMediaStage oldWidget) {
    super.didUpdateWidget(oldWidget);
    final double target = _targetSlideFor(widget.playerState);
    if ((target - _slideController.value).abs() > 0.01 &&
        !_slideController.isAnimating) {
      unawaited(
        _slideController.animateTo(
          target,
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOutCubic,
        ),
      );
    }
  }

  @override
  void dispose() {
    _slideController.dispose();
    super.dispose();
  }

  void _animateToMode(PlaybackMode targetMode) {
    final double target = targetMode == PlaybackMode.video ? 1.0 : 0.0;
    unawaited(
      _slideController.animateTo(
        target,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
      ),
    );
    if (widget.playerState.mode != targetMode) {
      widget.onModeSwiped(targetMode);
    }
  }

  @override
  Widget build(BuildContext context) {
    final PlayerUiState playerState = widget.playerState;
    final DajovTrack track = playerState.currentTrack;
    final bool hasVideo = playerState.canUseVideo;
    final Color accent = Color(track.accentColorValue);
    final bool hasLiveVideoReady =
        playerState.mode == PlaybackMode.video &&
        playerState.hasVideoFrame &&
        playerState.isPlaying &&
        !playerState.isSwitchingMode;
    final bool isBufferingVisible = playerState.isSwitchingMode ||
        (!hasLiveVideoReady &&
            playerState.isBuffering &&
            (playerState.mode == PlaybackMode.video ||
                !playerState.isPlaying ||
                playerState.position == Duration.zero ||
                !playerState.hasActiveStream));

    return Column(
      children: <Widget>[
        Expanded(
          child: LayoutBuilder(
            builder: (BuildContext context, BoxConstraints box) {
              final double maxW =
                  box.maxWidth.isFinite ? box.maxWidth : 340.0;
              final double maxH =
                  box.maxHeight.isFinite ? box.maxHeight : 320.0;
              final double squareSize =
                  (box.biggest.shortestSide * 0.88).clamp(180.0, 340.0);

              double videoW = maxW;
              double videoH = videoW * 9.0 / 16.0;
              if (videoH > maxH) {
                videoH = maxH;
                videoW = videoH * 16.0 / 9.0;
              }
              videoW = videoW.clamp(220.0, maxW);
              videoH = videoH.clamp(124.0, maxH);

              // Ambos widgets (Portada y Video) permanecen montados en el Stack
              // para mantener el Video sincronizado en segundo plano a 0 ms sin
              // pantalla negra al deslizar entre música y video.
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onHorizontalDragUpdate: hasVideo
                    ? (DragUpdateDetails details) {
                        final double delta = -details.delta.dx / maxW;
                        _slideController.value =
                            (_slideController.value + delta).clamp(0.0, 1.0);
                      }
                    : null,
                onHorizontalDragEnd: hasVideo
                    ? (DragEndDetails details) {
                        final double vx = details.primaryVelocity ?? 0.0;
                        final PlaybackMode target;
                        if (vx < -280) {
                          target = PlaybackMode.video;
                        } else if (vx > 280) {
                          target = PlaybackMode.audio;
                        } else {
                          target = _slideController.value >= 0.5
                              ? PlaybackMode.video
                              : PlaybackMode.audio;
                        }
                        _animateToMode(target);
                      }
                    : null,
                child: ClipRect(
                  child: AnimatedBuilder(
                    animation: _slideController,
                    builder: (BuildContext context, Widget? _) {
                      final double t = _slideController.value;
                      return Stack(
                        fit: StackFit.expand,
                        children: <Widget>[
                          if (hasVideo)
                            FractionalTranslation(
                              translation: Offset(1.0 - t, 0.0),
                              child: Center(
                                child: _VideoStageCard(
                                  playerState: playerState,
                                  videoController: widget.videoController,
                                  width: videoW,
                                  height: videoH,
                                  accent: accent,
                                  showLoading: isBufferingVisible &&
                                      playerState.mode == PlaybackMode.video,
                                ),
                              ),
                            ),
                          FractionalTranslation(
                            translation: Offset(-t, 0.0),
                            child: Center(
                              child: _ArtworkStageCard(
                                track: track,
                                size: squareSize,
                                accent: accent,
                                audioBitrateKbps: playerState.audioBitrateKbps,
                                showLoading: isBufferingVisible &&
                                    playerState.mode == PlaybackMode.audio,
                                loadingLabel: 'Cargando audio HD...',
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              );
            },
          ),
        ),
        if (hasVideo) ...<Widget>[
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              _StageDot(
                active: playerState.mode == PlaybackMode.audio,
                label: 'Portada',
                onTap: () => _animateToMode(PlaybackMode.audio),
              ),
              const SizedBox(width: 14),
              _StageDot(
                active: playerState.mode == PlaybackMode.video,
                label: 'Video',
                onTap: () => _animateToMode(PlaybackMode.video),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

class _ArtworkStageCard extends StatelessWidget {
  const _ArtworkStageCard({
    required this.track,
    required this.size,
    required this.accent,
    required this.audioBitrateKbps,
    required this.showLoading,
    required this.loadingLabel,
  });

  final DajovTrack track;
  final double size;
  final Color accent;
  final int? audioBitrateKbps;
  final bool showLoading;
  final String loadingLabel;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        color: DajovColors.canvas,
        border: Border.all(
          color: accent.withValues(alpha: 0.42),
          width: 1.2,
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: accent.withValues(alpha: 0.36),
            blurRadius: 34,
            spreadRadius: 2,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(27),
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            TrackArtwork(
              track: track,
              size: size,
              borderRadius: 0,
              showBorder: false,
            ),
            if (audioBitrateKbps != null && audioBitrateKbps! > 0)
              Align(
                alignment: Alignment.bottomCenter,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: DajovColors.petrolDark.withValues(alpha: 0.86),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: DajovColors.glassBorder),
                    ),
                    child: Text(
                      'HQ AUDIO • $audioBitrateKbps kbps',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: DajovColors.cyanBright,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.6,
                          ),
                    ),
                  ),
                ),
              ),
            if (showLoading)
              ColoredBox(
                color: DajovColors.canvas.withValues(alpha: 0.55),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      SizedBox(
                        width: 34,
                        height: 34,
                        child: CircularProgressIndicator(
                          strokeWidth: 3,
                          color: DajovColors.cyan,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        loadingLabel,
                        style: Theme.of(context)
                            .textTheme
                            .labelMedium
                            ?.copyWith(color: DajovColors.cyanBright),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _VideoStageCard extends StatelessWidget {
  const _VideoStageCard({
    required this.playerState,
    required this.videoController,
    required this.width,
    required this.height,
    required this.accent,
    required this.showLoading,
  });

  final PlayerUiState playerState;
  final VideoController? videoController;
  final double width;
  final double height;
  final Color accent;
  final bool showLoading;

  @override
  Widget build(BuildContext context) {
    final bool isVideoMode = playerState.mode == PlaybackMode.video;
    final bool showNativeVideo = !kIsWeb &&
        videoController != null &&
        playerState.hasActiveStream &&
        playerState.currentTrack.hasOfficialVideo;
    final bool awaitingFirstFrame =
        showNativeVideo && !playerState.hasVideoFrame;
    final bool effectiveShowLoading =
        isVideoMode && (showLoading || awaitingFirstFrame);

    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        color: DajovColors.canvas,
        border: Border.all(color: DajovColors.glassBorder, width: 1.2),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: accent.withValues(alpha: 0.22),
            blurRadius: 28,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(19),
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            // Fondo de portada siempre presente hasta que exista un fotograma real
            // del decodificador, evitando cajas negras vacías al cambiar a Video.
            if (!showNativeVideo || awaitingFirstFrame)
              TrackArtwork(
                track: playerState.currentTrack,
                size: width,
                borderRadius: 0,
                showBorder: false,
              ),
            if (kIsWeb && playerState.hasActiveStream && isVideoMode)
              const _WebVideoStageAnchor()
            else if (showNativeVideo)
              Video(
                controller: videoController!,
                controls: null,
                fit: BoxFit.cover,
                fill: Colors.transparent,
                pauseUponEnteringBackgroundMode: false,
              ),
            if (effectiveShowLoading)
              ColoredBox(
                color: DajovColors.canvas.withValues(alpha: 0.58),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      SizedBox(
                        width: 34,
                        height: 34,
                        child: CircularProgressIndicator(
                          strokeWidth: 3,
                          color: DajovColors.cyan,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        playerState.isSwitchingMode ||
                                playerState.position > Duration.zero
                            ? 'Sincronizando en ${DurationFormatter.format(playerState.position)}...'
                            : 'Cargando video HD...',
                        style: Theme.of(context)
                            .textTheme
                            .labelMedium
                            ?.copyWith(color: DajovColors.cyanBright),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _StageDot extends StatelessWidget {
  const _StageDot({
    required this.active,
    required this.label,
    required this.onTap,
  });

  final bool active;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            width: active ? 18 : 6,
            height: 6,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(3),
              color: active
                  ? DajovColors.cyan
                  : DajovColors.textSecondary.withValues(alpha: 0.4),
            ),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: active
                      ? DajovColors.cyanBright
                      : DajovColors.textSecondary,
                  fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                ),
          ),
        ],
      ),
    );
  }
}

class _WidePlayerBody extends StatelessWidget {
  const _WidePlayerBody({
    required this.playerState,
    required this.notifier,
    required this.videoController,
    required this.dedication,
    required this.isLyricsOpen,
    required this.isInListenRoom,
    required this.onToggleLyrics,
    required this.onOpenRooms,
  });

  final PlayerUiState playerState;
  final PlayerUiNotifier notifier;
  final VideoController? videoController;
  final TrackDedication? dedication;
  final bool isLyricsOpen;
  final bool isInListenRoom;
  final VoidCallback onToggleLyrics;
  final VoidCallback onOpenRooms;

  @override
  Widget build(BuildContext context) {
    if (isLyricsOpen) {
      return Row(
        children: <Widget>[
          Expanded(
            flex: 5,
            child: Column(
              children: <Widget>[
                Expanded(
                  child: Center(
                    child: _MediaViewportStage(
                      playerState: playerState,
                      videoController: videoController,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                _ExpandedControlsPanel(
                  playerState: playerState,
                  notifier: notifier,
                  dedication: dedication,
                  isLyricsOpen: isLyricsOpen,
                  isInListenRoom: isInListenRoom,
                  onToggleLyrics: onToggleLyrics,
                  onOpenRooms: onOpenRooms,
                ),
              ],
            ),
          ),
          const SizedBox(width: 28),
          const Expanded(
            flex: 6,
            child: SyncedLyricsView(compact: false),
          ),
        ],
      );
    }

    return Row(
      children: <Widget>[
        Expanded(
          flex: 6,
          child: Center(
            child: _MediaViewportStage(
              playerState: playerState,
              videoController: videoController,
            ),
          ),
        ),
        const SizedBox(width: 36),
        Expanded(
          flex: 5,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: _ExpandedControlsPanel(
                playerState: playerState,
                notifier: notifier,
                dedication: dedication,
                isLyricsOpen: isLyricsOpen,
                isInListenRoom: isInListenRoom,
                onToggleLyrics: onToggleLyrics,
                onOpenRooms: onOpenRooms,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _MediaViewportStage extends StatelessWidget {
  const _MediaViewportStage({
    required this.playerState,
    required this.videoController,
  });

  final PlayerUiState playerState;
  final VideoController? videoController;

  @override
  Widget build(BuildContext context) {
    final DajovTrack track = playerState.currentTrack;
    final bool showVideoStage =
        playerState.mode == PlaybackMode.video && playerState.canUseVideo;
    final Color accent = Color(track.accentColorValue);

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints box) {
        final double maxW = box.maxWidth.isFinite ? box.maxWidth : 560.0;
        final double maxH = box.maxHeight.isFinite ? box.maxHeight : 360.0;

        // Tamaño cuadrado 1:1 para Audio HD
        final double squareSize =
            (box.biggest.shortestSide * 0.84).clamp(180.0, 340.0);

        // Tamaño panorámico 16:9 que cabe en el área disponible para Video HD
        double videoW = maxW;
        double videoH = videoW * 9.0 / 16.0;
        if (videoH > maxH) {
          videoH = maxH;
          videoW = videoH * 16.0 / 9.0;
        }
        videoW = videoW.clamp(220.0, maxW);
        videoH = videoH.clamp(124.0, maxH);

        final double targetW = showVideoStage ? videoW : squareSize;
        final double targetH = showVideoStage ? videoH : squareSize;
        final double targetRadius = showVideoStage ? 20.0 : 28.0;

        return Center(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 420),
            curve: Curves.easeInOutCubicEmphasized,
            width: targetW,
            height: targetH,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(targetRadius),
              color: DajovColors.canvas,
              border: Border.all(
                color: showVideoStage
                    ? DajovColors.glassBorder
                    : accent.withValues(alpha: 0.42),
                width: 1.2,
              ),
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: accent.withValues(alpha: showVideoStage ? 0.22 : 0.36),
                  blurRadius: showVideoStage ? 28 : 34,
                  spreadRadius: showVideoStage ? 0 : 2,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(targetRadius - 1),
              child: Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  // Capa 1: Reproductor de Video (siempre montado en nativo para switch 0 ms)
                  if (kIsWeb && playerState.hasActiveStream && showVideoStage)
                    const _WebVideoStageAnchor()
                  else if (!kIsWeb &&
                      videoController != null &&
                      playerState.hasActiveStream &&
                      track.hasOfficialVideo)
                    Video(
                      controller: videoController!,
                      controls: null,
                      fit: BoxFit.cover,
                      fill: Colors.transparent,
                      pauseUponEnteringBackgroundMode: false,
                    ),

                  // Capa 2: Portada del álbum que se estira y se desvanece suavemente al pasar a Video
                  IgnorePointer(
                    ignoring: showVideoStage && playerState.hasVideoFrame,
                    child: AnimatedOpacity(
                      opacity: (showVideoStage &&
                              (kIsWeb || playerState.hasVideoFrame))
                          ? 0.0
                          : 1.0,
                      duration: const Duration(milliseconds: 280),
                      curve: Curves.easeOutCubic,
                      child: Stack(
                        fit: StackFit.expand,
                        children: <Widget>[
                          TrackArtwork(
                            track: track,
                            size: targetW > targetH ? targetW : targetH,
                            borderRadius: 0,
                            showBorder: false,
                          ),
                          if (playerState.audioBitrateKbps != null &&
                              playerState.audioBitrateKbps! > 0)
                            Align(
                              alignment: Alignment.bottomCenter,
                              child: Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: DajovColors.petrolDark
                                        .withValues(alpha: 0.86),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: DajovColors.glassBorder,
                                    ),
                                  ),
                                  child: Text(
                                    'HQ AUDIO • ${playerState.audioBitrateKbps} kbps',
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelSmall
                                        ?.copyWith(
                                          color: DajovColors.cyanBright,
                                          fontWeight: FontWeight.w700,
                                          letterSpacing: 0.6,
                                        ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),

                  // Capa 3: Indicador de carga cuando está sincronizando o esperando primer fotograma
                  if (playerState.isSwitchingMode ||
                      (showVideoStage &&
                          !kIsWeb &&
                          !playerState.hasVideoFrame) ||
                      (playerState.isBuffering &&
                          !(showVideoStage &&
                              (kIsWeb || playerState.hasVideoFrame) &&
                              playerState.isPlaying) &&
                          (showVideoStage ||
                              !playerState.isPlaying ||
                              playerState.position == Duration.zero ||
                              !playerState.hasActiveStream)))
                    ColoredBox(
                      color: DajovColors.canvas.withValues(alpha: 0.55),
                      child: Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            SizedBox(
                              width: 34,
                              height: 34,
                              child: CircularProgressIndicator(
                                strokeWidth: 3,
                                color: DajovColors.cyan,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              playerState.isSwitchingMode ||
                                      (showVideoStage &&
                                          playerState.position > Duration.zero)
                                  ? 'Sincronizando en ${DurationFormatter.format(playerState.position)}...'
                                  : (showVideoStage
                                      ? 'Cargando video HD...'
                                      : 'Cargando audio HD...'),
                              style: Theme.of(context)
                                  .textTheme
                                  .labelMedium
                                  ?.copyWith(
                                    color: DajovColors.cyanBright,
                                  ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ExpandedControlsPanel extends StatelessWidget {
  const _ExpandedControlsPanel({
    required this.playerState,
    required this.notifier,
    required this.dedication,
    required this.isLyricsOpen,
    required this.isInListenRoom,
    required this.onToggleLyrics,
    required this.onOpenRooms,
  });

  final PlayerUiState playerState;
  final PlayerUiNotifier notifier;
  final TrackDedication? dedication;
  final bool isLyricsOpen;
  final bool isInListenRoom;
  final VoidCallback onToggleLyrics;
  final VoidCallback onOpenRooms;

  @override
  Widget build(BuildContext context) {
    final DajovTrack track = playerState.currentTrack;
    final TextStyle? timeBase = Theme.of(context).textTheme.labelMedium;
    final TextStyle? tabularTime = timeBase == null
        ? null
        : DajovTypography.tabularTimestamp(timeBase);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (dedication != null) ...<Widget>[
          InkWell(
            onTap: () => unawaited(
              showDedicationViewerSheet(
                context,
                track: track,
                dedication: dedication!,
              ),
            ),
            borderRadius: BorderRadius.circular(16),
            child: DajovGlassContainer.pill(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                children: <Widget>[
                  Icon(
                    Icons.auto_awesome_rounded,
                    size: 18,
                    color: DajovColors.cyan,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      dedication!.recipientName != null
                          ? 'Dedicatoria para ${dedication!.recipientName} • Toca para abrir'
                          : 'Dedicatoria oculta disponible • Toca para abrir',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                            color: DajovColors.cyanBright,
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                  ),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 18,
                    color: DajovColors.cyan,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
        ],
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
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${track.artist} • ${track.album}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: DajovColors.textSecondary,
                        ),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: playerState.isCurrentFavorite
                  ? 'Gestionar en favoritos y álbumes'
                  : 'Guardar en favoritos y álbumes',
              onPressed: () => unawaited(
                showSaveToLibrarySheetWithContainer(
                  context,
                  container: ProviderScope.containerOf(context, listen: false),
                  track: track,
                  autoAddFavoriteIfMissing: true,
                ),
              ),
              icon: Icon(
                playerState.isCurrentFavorite
                    ? Icons.favorite_rounded
                    : Icons.favorite_border_rounded,
                color: playerState.isCurrentFavorite
                    ? DajovColors.cyan
                    : DajovColors.textSecondary,
                size: 26,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Slider(
          value: playerState.progress,
          secondaryTrackValue: playerState.bufferedProgress,
          onChanged: notifier.seekToFraction,
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Text(
                DurationFormatter.format(playerState.position),
                style: tabularTime?.copyWith(color: DajovColors.textSecondary),
              ),
              Text(
                DurationFormatter.format(playerState.effectiveDuration),
                style: tabularTime?.copyWith(color: DajovColors.textMuted),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: <Widget>[
            IconButton(
              iconSize: 30,
              onPressed: notifier.toggleShuffle,
              icon: Icon(
                Icons.shuffle_rounded,
                color: playerState.isShuffleEnabled
                    ? DajovColors.cyan
                    : DajovColors.textSecondary,
              ),
            ),
            IconButton(
              iconSize: 50,
              onPressed: () => unawaited(notifier.previousTrack()),
              icon: const Icon(Icons.skip_previous_rounded),
            ),
            InkWell(
              onTap: () => unawaited(notifier.togglePlayPause()),
              borderRadius: BorderRadius.circular(48),
              child: Container(
                width: 90,
                height: 90,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: DajovColors.cyanGlowGradient,
                  boxShadow: <BoxShadow>[
                    BoxShadow(
                      color: DajovColors.cyan.withValues(alpha: 0.48),
                      blurRadius: 30,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: playerState.isBusy
                    ? const Padding(
                        padding: EdgeInsets.all(26),
                        child: CircularProgressIndicator(
                          strokeWidth: 3.2,
                          color: DajovColors.petrolDark,
                        ),
                      )
                    : Icon(
                        playerState.isPlaying
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                        color: DajovColors.petrolDark,
                        size: 54,
                      ),
              ),
            ),
            IconButton(
              iconSize: 50,
              onPressed: () => unawaited(notifier.nextTrack()),
              icon: const Icon(Icons.skip_next_rounded),
            ),
            IconButton(
              iconSize: 30,
              onPressed: notifier.cycleRepeatMode,
              icon: Icon(
                playerState.repeatMode == PlaybackRepeatMode.one
                    ? Icons.repeat_one_rounded
                    : Icons.repeat_rounded,
                color: playerState.repeatMode == PlaybackRepeatMode.off
                    ? DajovColors.textSecondary
                    : DajovColors.cyan,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Wrap(
          alignment: WrapAlignment.spaceEvenly,
          spacing: 6,
          runSpacing: 6,
          children: <Widget>[
            _QuickFeatureChip(
              icon: isLyricsOpen
                  ? Icons.lyrics_rounded
                  : Icons.lyrics_outlined,
              label: 'Letras',
              isActive: isLyricsOpen,
              onTap: onToggleLyrics,
            ),
            _QuickFeatureChip(
              icon: Icons.group_rounded,
              label: isInListenRoom ? 'En Sala' : 'Juntos',
              isActive: isInListenRoom,
              onTap: onOpenRooms,
            ),
            _QuickFeatureChip(
              icon: dedication != null
                  ? Icons.auto_awesome_rounded
                  : Icons.auto_awesome_outlined,
              label: dedication != null ? 'Nota' : 'Dedicar',
              isActive: dedication != null,
              onTap: () {
                if (dedication != null) {
                  unawaited(
                    showDedicationViewerSheet(
                      context,
                      track: track,
                      dedication: dedication!,
                    ),
                  );
                } else {
                  unawaited(showDedicationEditorSheet(context, track: track));
                }
              },
            ),
            if (!kIsWeb)
              _QuickFeatureChip(
                icon: Icons.equalizer_rounded,
                label: 'Sonido',
                isActive: playerState.eqConfig.enabled,
                onTap: () => unawaited(showEqualizerStudioSheet(context)),
              ),
            _QuickFeatureChip(
              icon: Icons.share_rounded,
              label: 'Tarjeta',
              isActive: false,
              onTap: () => unawaited(showShareCardStudioSheet(context)),
            ),
          ],
        ),
      ],
    );
  }
}

class _HeadphonesConnectedBadge extends StatelessWidget {
  const _HeadphonesConnectedBadge();

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: ValueListenableBuilder<bool>(
        valueListenable: AndroidBackgroundBridge.instance.headphonesConnected,
        builder: (BuildContext context, bool connected, Widget? _) {
          return AnimatedSwitcher(
            duration: AppDurations.fast,
            child: !connected
                ? const SizedBox.shrink()
                : Tooltip(
                    key: const ValueKey<String>('headphones-on'),
                    message: 'Audífonos conectados',
                    child: Container(
                      padding: const EdgeInsets.all(7),
                      decoration: BoxDecoration(
                        color: DajovColors.cyan.withValues(alpha: 0.14),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: DajovColors.cyan.withValues(alpha: 0.45),
                          width: 1,
                        ),
                      ),
                      child: Icon(
                        Icons.headphones_rounded,
                        size: 16,
                        color: DajovColors.cyanBright,
                      ),
                    ),
                  ),
          );
        },
      ),
    );
  }
}

class _NativeVideoBackdrop extends StatelessWidget {
  const _NativeVideoBackdrop({required this.controller});

  final VideoController controller;

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: IgnorePointer(
        child: RepaintBoundary(
          child: Stack(
            fit: StackFit.expand,
            children: <Widget>[
              Opacity(
                opacity: 0.42,
                child: ImageFiltered(
                  imageFilter: ui.ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                  child: Transform.scale(
                    scale: 1.15,
                    // Reutilizar directamente el Texture ID del VideoController sin montar
                    // un segundo widget Video para evitar contención de SurfaceTexture.
                    child: ValueListenableBuilder<int?>(
                      valueListenable: controller.id,
                      builder: (BuildContext context, int? textureId, _) {
                        if (textureId == null) {
                          return const SizedBox.shrink();
                        }
                        return ValueListenableBuilder<Rect?>(
                          valueListenable: controller.rect,
                          builder: (BuildContext context, Rect? rect, _) {
                            final double w =
                                (rect != null && rect.width > 0) ? rect.width : 16;
                            final double h =
                                (rect != null && rect.height > 0) ? rect.height : 9;
                            return FittedBox(
                              fit: BoxFit.cover,
                              child: SizedBox(
                                width: w,
                                height: h,
                                child: Texture(
                                  textureId: textureId,
                                  filterQuality: FilterQuality.low,
                                ),
                              ),
                            );
                          },
                        );
                      },
                    ),
                  ),
                ),
              ),
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: <Color>[
                      DajovColors.canvas.withValues(alpha: 0.25),
                      DajovColors.canvas.withValues(alpha: 0.55),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WebVideoStageAnchor extends StatefulWidget {
  const _WebVideoStageAnchor();

  @override
  State<_WebVideoStageAnchor> createState() => _WebVideoStageAnchorState();
}

class _WebVideoStageAnchorState extends State<_WebVideoStageAnchor> {
  final GlobalKey _anchorKey = GlobalKey();
  Timer? _syncTimer;

  @override
  void initState() {
    super.initState();
    _scheduleRectUpdate();
    // Re-sincroniza suavemente durante la transición de apertura (340 ms) y redimensionados.
    _syncTimer = Timer.periodic(
      const Duration(milliseconds: 120),
      (_) => _updateRect(),
    );
  }

  @override
  void dispose() {
    _syncTimer?.cancel();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      webVideoStageRectNotifier.value = null;
    });
    super.dispose();
  }

  void _scheduleRectUpdate() {
    WidgetsBinding.instance.addPostFrameCallback((_) => _updateRect());
  }

  void _updateRect() {
    if (!mounted) return;
    final RenderObject? box = _anchorKey.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return;
    final Offset topLeft = box.localToGlobal(Offset.zero);
    final Rect nextRect = topLeft & box.size;
    if (webVideoStageRectNotifier.value != nextRect) {
      webVideoStageRectNotifier.value = nextRect;
    }
  }

  @override
  Widget build(BuildContext context) {
    _scheduleRectUpdate();
    return ColoredBox(
      key: _anchorKey,
      color: DajovColors.canvas,
    );
  }
}

class _QuickFeatureChip extends StatelessWidget {
  const _QuickFeatureChip({
    required this.icon,
    required this.label,
    required this.isActive,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool isActive;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: AnimatedContainer(
        duration: AppDurations.fast,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isActive
              ? DajovColors.cyan.withValues(alpha: 0.16)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isActive
                ? DajovColors.cyan.withValues(alpha: 0.45)
                : Colors.transparent,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              icon,
              size: 18,
              color:
                  isActive ? DajovColors.cyanBright : DajovColors.textSecondary,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: isActive
                        ? DajovColors.cyanBright
                        : DajovColors.textSecondary,
                    fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}
