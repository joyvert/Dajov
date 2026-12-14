import 'dart:async';

import 'package:dajov/core/constants/app_durations.dart';
import 'package:dajov/core/theme/dajov_colors.dart';
import 'package:dajov/core/theme/dajov_glass.dart';
import 'package:dajov/core/theme/dajov_typography.dart';
import 'package:dajov/core/utils/duration_formatter.dart';
import 'package:dajov/features/lyrics/domain/entities/lyric_line.dart';
import 'package:dajov/features/lyrics/presentation/providers/lyrics_provider.dart';
import 'package:dajov/features/player/domain/entities/dajov_track.dart';
import 'package:dajov/features/player/presentation/providers/player_ui_provider.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class SyncedLyricsView extends ConsumerStatefulWidget {
  const SyncedLyricsView({
    super.key,
    this.compact = false,
  });

  final bool compact;

  @override
  ConsumerState<SyncedLyricsView> createState() => _SyncedLyricsViewState();
}

class _SyncedLyricsViewState extends ConsumerState<SyncedLyricsView> {
  late final ScrollController _scrollController;
  final Map<int, GlobalKey> _lineKeys = <int, GlobalKey>{};
  Timer? _autoScrollResumeTimer;

  String? _lastTrackId;
  int _lastScrolledIndex = -1;
  bool _userManualScroll = false;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
  }

  @override
  void dispose() {
    _autoScrollResumeTimer?.cancel();
    _scrollController.dispose();
    super.dispose();
  }

  GlobalKey _keyForIndex(int index) {
    return _lineKeys.putIfAbsent(index, GlobalKey.new);
  }

  void _resetForTrack(String trackId) {
    if (_lastTrackId == trackId) return;
    _lastTrackId = trackId;
    _lastScrolledIndex = -1;
    _userManualScroll = false;
    _autoScrollResumeTimer?.cancel();
    _lineKeys.clear();
    if (_scrollController.hasClients) {
      _scrollController.jumpTo(0);
    }
  }

  void _scheduleAutoScroll(int activeIndex) {
    if (_userManualScroll || activeIndex < 0 || activeIndex == _lastScrolledIndex) {
      return;
    }
    _lastScrolledIndex = activeIndex;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _userManualScroll) return;
      _scrollToLine(activeIndex, animated: true);
    });
  }

  void _scrollToLine(int index, {required bool animated}) {
    final BuildContext? lineContext = _lineKeys[index]?.currentContext;
    if (lineContext == null || !lineContext.mounted) return;
    unawaited(
      Scrollable.ensureVisible(
        lineContext,
        alignment: 0.36,
        duration: animated
            ? const Duration(milliseconds: 360)
            : Duration.zero,
        curve: AppDurations.curveStandard,
      ),
    );
  }

  void _onUserScrollStarted() {
    if (!_userManualScroll) {
      setState(() => _userManualScroll = true);
    }
    _autoScrollResumeTimer?.cancel();
    _autoScrollResumeTimer = Timer(const Duration(seconds: 5), () {
      if (!mounted) return;
      setState(() => _userManualScroll = false);
      if (_lastScrolledIndex >= 0) {
        _scrollToLine(_lastScrolledIndex, animated: true);
      }
    });
  }

  void _recenterNow(int activeIndex) {
    _autoScrollResumeTimer?.cancel();
    setState(() => _userManualScroll = false);
    if (activeIndex >= 0) {
      _lastScrolledIndex = activeIndex;
      _scrollToLine(activeIndex, animated: true);
    }
  }

  Future<void> _openManualSearchDialog(DajovTrack track) async {
    final TextEditingController controller = TextEditingController(
      text: '${track.artist} ${track.title}',
    );
    final String? customQuery = await showDialog<String>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: const Row(
            children: <Widget>[
              Icon(Icons.lyrics_outlined, color: DajovColors.cyan),
              SizedBox(width: 10),
              Expanded(child: Text('Buscar letra en LRCLIB')),
            ],
          ),
          content: TextField(
            controller: controller,
            autofocus: true,
            textInputAction: TextInputAction.search,
            onSubmitted: (String val) => Navigator.of(dialogContext).pop(val),
            decoration: const InputDecoration(
              labelText: 'Artista y título',
              hintText: 'Ej. Alan Walker Fade',
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: DajovColors.cyan,
                foregroundColor: DajovColors.petrolDark,
              ),
              onPressed: () =>
                  Navigator.of(dialogContext).pop(controller.text.trim()),
              child: const Text('Buscar'),
            ),
          ],
        );
      },
    );
    controller.dispose();

    if (customQuery != null && customQuery.isNotEmpty && mounted) {
      await ref.read(lyricsProvider.notifier).refresh(customQuery: customQuery);
    }
  }

  @override
  Widget build(BuildContext context) {
    final LyricsState lyricsState = ref.watch(lyricsProvider);
    final DajovTrack currentTrack = ref.watch(
      playerUiProvider.select((PlayerUiState s) => s.currentTrack),
    );
    final Duration playbackPosition = ref.watch(
      playerUiProvider.select((PlayerUiState s) => s.position),
    );

    _resetForTrack(currentTrack.id);

    final TrackLyrics? lyrics = lyricsState.lyrics;
    final Duration adjustedPosition =
        playbackPosition + lyricsState.syncOffset;
    final Duration safeAdjusted =
        adjustedPosition.isNegative ? Duration.zero : adjustedPosition;
    final int activeIndex =
        lyrics != null && lyrics.isSynced
            ? lyrics.activeLineIndexAt(safeAdjusted)
            : -1;

    if (lyrics != null && lyrics.isSynced && activeIndex >= 0) {
      _scheduleAutoScroll(activeIndex);
    }

    return DajovGlassContainer.panel(
      padding: EdgeInsets.all(widget.compact ? 14 : 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _LyricsHeaderBar(
            lyricsState: lyricsState,
            onAdjustOffset: (int deltaMs) =>
                ref.read(lyricsProvider.notifier).adjustSyncOffset(deltaMs),
            onResetOffset: () =>
                ref.read(lyricsProvider.notifier).resetSyncOffset(),
            onManualSearch: () =>
                unawaited(_openManualSearchDialog(currentTrack)),
            onRefresh: () => unawaited(ref.read(lyricsProvider.notifier).refresh()),
          ),
          const SizedBox(height: 12),
          const Divider(color: DajovColors.hairlineBorder, height: 1),
          const SizedBox(height: 8),
          Expanded(
            child: _buildContent(
              context: context,
              lyricsState: lyricsState,
              activeIndex: activeIndex,
              track: currentTrack,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildContent({
    required BuildContext context,
    required LyricsState lyricsState,
    required int activeIndex,
    required DajovTrack track,
  }) {
    if (lyricsState.status == LyricsLoadStatus.loading ||
        lyricsState.status == LyricsLoadStatus.idle) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            CircularProgressIndicator(color: DajovColors.cyan),
            SizedBox(height: 14),
            Text('Sincronizando letras desde LRCLIB...'),
          ],
        ),
      );
    }

    if (lyricsState.status == LyricsLoadStatus.error) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Icon(
              Icons.cloud_off_rounded,
              size: 38,
              color: DajovColors.error,
            ),
            const SizedBox(height: 10),
            Text(
              lyricsState.errorMessage ?? 'Error al cargar letras.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: DajovColors.cyan,
                foregroundColor: DajovColors.petrolDark,
              ),
              onPressed: () =>
                  unawaited(ref.read(lyricsProvider.notifier).refresh()),
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Reintentar'),
            ),
          ],
        ),
      );
    }

    final TrackLyrics? lyrics = lyricsState.lyrics;
    if (lyrics == null ||
        lyricsState.status == LyricsLoadStatus.notFound ||
        !lyrics.hasAnyLyrics) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Icon(
              Icons.lyrics_outlined,
              size: 40,
              color: DajovColors.cyan,
            ),
            const SizedBox(height: 10),
            Text(
              'Letra no encontrada automáticamente',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            Text(
              'Puedes refinar el título o artista en LRCLIB manualmente.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 14),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: DajovColors.cyanBright,
                side: const BorderSide(color: DajovColors.cyan),
              ),
              onPressed: () => unawaited(_openManualSearchDialog(track)),
              icon: const Icon(Icons.search_rounded, size: 18),
              label: const Text('Buscar letra manualmente'),
            ),
          ],
        ),
      );
    }

    if (lyrics.isInstrumental) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: DajovColors.cyan.withValues(alpha: 0.16),
                border: Border.all(
                  color: DajovColors.cyan.withValues(alpha: 0.45),
                ),
              ),
              child: const Icon(
                Icons.music_note_rounded,
                size: 32,
                color: DajovColors.cyanBright,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'Pista instrumental',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 4),
            Text(
              'Disfruta el sonido de alta fidelidad sin voces.',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ],
        ),
      );
    }

    // Fallback: letra plana (no sincronizada)
    if (!lyrics.isSynced && lyrics.hasPlainLyrics) {
      return ShaderMask(
        shaderCallback: (Rect bounds) => const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            Colors.transparent,
            Colors.white,
            Colors.white,
            Colors.transparent,
          ],
          stops: <double>[0.0, 0.06, 0.92, 1.0],
        ).createShader(bounds),
        blendMode: BlendMode.dstIn,
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 20),
          child: SelectableText(
            lyrics.plainLyrics!,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: DajovColors.textPrimary.withValues(alpha: 0.88),
                  height: 1.7,
                  fontWeight: FontWeight.w500,
                ),
          ),
        ),
      );
    }

    // Vista karaoke sincronizada en tiempo real (auto-scroll + tap-to-seek)
    return Stack(
      children: <Widget>[
        ShaderMask(
          shaderCallback: (Rect bounds) => const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[
              Colors.transparent,
              Colors.white,
              Colors.white,
              Colors.transparent,
            ],
            stops: <double>[0.0, 0.10, 0.88, 1.0],
          ).createShader(bounds),
          blendMode: BlendMode.dstIn,
          child: NotificationListener<UserScrollNotification>(
            onNotification: (UserScrollNotification notification) {
              if (notification.direction != ScrollDirection.idle) {
                _onUserScrollStarted();
              }
              return false;
            },
            child: SingleChildScrollView(
              controller: _scrollController,
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(4, 36, 4, 96),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: List<Widget>.generate(lyrics.lines.length, (int idx) {
                  final LyricLine line = lyrics.lines[idx];
                  final bool isActive = idx == activeIndex;
                  final bool isPast = activeIndex >= 0 && idx < activeIndex;

                  return _KaraokeLineTile(
                    key: _keyForIndex(idx),
                    line: line,
                    isActive: isActive,
                    isPast: isPast,
                    compact: widget.compact,
                    onTap: () {
                      final Duration seekTarget =
                          line.timestamp - lyricsState.syncOffset;
                      ref.read(playerUiProvider.notifier).seekTo(
                            seekTarget.isNegative ? Duration.zero : seekTarget,
                          );
                      _recenterNow(idx);
                    },
                  );
                }),
              ),
            ),
          ),
        ),
        if (_userManualScroll && activeIndex >= 0)
          Positioned(
            right: 8,
            bottom: 8,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: DajovColors.cyan,
                foregroundColor: DajovColors.petrolDark,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 9,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
              ),
              onPressed: () => _recenterNow(activeIndex),
              icon: const Icon(Icons.my_location_rounded, size: 16),
              label: const Text('Sincronizar'),
            ),
          ),
      ],
    );
  }
}

class _LyricsHeaderBar extends StatelessWidget {
  const _LyricsHeaderBar({
    required this.lyricsState,
    required this.onAdjustOffset,
    required this.onResetOffset,
    required this.onManualSearch,
    required this.onRefresh,
  });

  final LyricsState lyricsState;
  final ValueChanged<int> onAdjustOffset;
  final VoidCallback onResetOffset;
  final VoidCallback onManualSearch;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    final TrackLyrics? lyrics = lyricsState.lyrics;
    final bool isSynced = lyrics != null && lyrics.isSynced;
    final String statusLabel = switch (lyricsState.status) {
      LyricsLoadStatus.loading || LyricsLoadStatus.idle => 'Buscando...',
      LyricsLoadStatus.loaded when isSynced => 'Karaoke • LRCLIB',
      LyricsLoadStatus.loaded when lyrics?.isInstrumental == true =>
        'Instrumental',
      LyricsLoadStatus.loaded => 'Letra plana',
      LyricsLoadStatus.notFound => 'Sin letra',
      LyricsLoadStatus.error => 'Sin conexión',
    };

    final double offsetSec = lyricsState.syncOffsetMs / 1000.0;
    final String offsetText = offsetSec == 0
        ? '0.0s'
        : '${offsetSec > 0 ? '+' : ''}${offsetSec.toStringAsFixed(1)}s';

    return Row(
      children: <Widget>[
        const Icon(
          Icons.lyrics_rounded,
          size: 18,
          color: DajovColors.cyanBright,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            statusLabel,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: isSynced
                      ? DajovColors.cyanBright
                      : DajovColors.textSecondary,
                ),
          ),
        ),
        if (isSynced) ...<Widget>[
          Tooltip(
            message: 'Adelantar/retrasar sincronización (-0.5s / +0.5s)',
            child: Container(
              decoration: BoxDecoration(
                color: DajovColors.petrolDark.withValues(alpha: 0.72),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: DajovColors.hairlineBorder),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  InkWell(
                    onTap: () => onAdjustOffset(-500),
                    borderRadius: BorderRadius.circular(14),
                    child: const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 7, vertical: 4),
                      child: Icon(
                        Icons.remove_rounded,
                        size: 14,
                        color: DajovColors.textSecondary,
                      ),
                    ),
                  ),
                  InkWell(
                    onTap: onResetOffset,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Text(
                        offsetText,
                        style: DajovTypography.tabularTimestamp(
                          Theme.of(context).textTheme.labelSmall ??
                              const TextStyle(fontSize: 11),
                        ).copyWith(
                          color: lyricsState.syncOffsetMs == 0
                              ? DajovColors.textSecondary
                              : DajovColors.cyanBright,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  InkWell(
                    onTap: () => onAdjustOffset(500),
                    borderRadius: BorderRadius.circular(14),
                    child: const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 7, vertical: 4),
                      child: Icon(
                        Icons.add_rounded,
                        size: 14,
                        color: DajovColors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 4),
        ],
        IconButton(
          tooltip: 'Buscar otra versión de la letra',
          visualDensity: VisualDensity.compact,
          onPressed: onManualSearch,
          icon: const Icon(
            Icons.search_rounded,
            size: 18,
            color: DajovColors.textSecondary,
          ),
        ),
        IconButton(
          tooltip: 'Recargar letra',
          visualDensity: VisualDensity.compact,
          onPressed: onRefresh,
          icon: const Icon(
            Icons.refresh_rounded,
            size: 18,
            color: DajovColors.textSecondary,
          ),
        ),
      ],
    );
  }
}

class _KaraokeLineTile extends StatelessWidget {
  const _KaraokeLineTile({
    super.key,
    required this.line,
    required this.isActive,
    required this.isPast,
    required this.compact,
    required this.onTap,
  });

  final LyricLine line;
  final bool isActive;
  final bool isPast;
  final bool compact;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final TextStyle baseStyle = (compact
            ? Theme.of(context).textTheme.titleMedium
            : Theme.of(context).textTheme.headlineSmall) ??
        const TextStyle(fontSize: 20);

    final TextStyle targetStyle = baseStyle.copyWith(
      fontSize: isActive ? (compact ? 21 : 25) : (compact ? 17 : 20),
      fontWeight: isActive ? FontWeight.w800 : FontWeight.w600,
      height: 1.35,
      color: isActive
          ? DajovColors.textPrimary
          : isPast
              ? DajovColors.textSecondary.withValues(alpha: 0.42)
              : DajovColors.textPrimary.withValues(alpha: 0.66),
      shadows: isActive
          ? <Shadow>[
              Shadow(
                color: DajovColors.cyan.withValues(alpha: 0.50),
                blurRadius: 18,
              ),
            ]
          : const <Shadow>[],
    );

    return RepaintBoundary(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: AnimatedContainer(
            duration: AppDurations.fast,
            curve: AppDurations.curveStandard,
            margin: const EdgeInsets.symmetric(vertical: 4),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: isActive
                  ? DajovColors.cyan.withValues(alpha: 0.12)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: isActive
                    ? DajovColors.cyan.withValues(alpha: 0.35)
                    : Colors.transparent,
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                AnimatedContainer(
                  duration: AppDurations.fast,
                  width: 3.5,
                  height: isActive ? 26 : 0,
                  margin: EdgeInsets.only(right: isActive ? 10 : 0, top: 3),
                  decoration: BoxDecoration(
                    color: DajovColors.cyan,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                Expanded(
                  child: AnimatedDefaultTextStyle(
                    duration: AppDurations.fast,
                    curve: AppDurations.curveStandard,
                    style: targetStyle,
                    child: Text(line.text),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  DurationFormatter.format(line.timestamp),
                  style: DajovTypography.tabularTimestamp(
                    Theme.of(context).textTheme.labelSmall ??
                        const TextStyle(fontSize: 11),
                  ).copyWith(
                    color: isActive
                        ? DajovColors.cyanBright
                        : DajovColors.textMuted.withValues(alpha: 0.55),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
