import 'dart:async';
import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:dajov/core/theme/dajov_colors.dart';
import 'package:dajov/features/home/presentation/providers/home_recommendations_provider.dart';
import 'package:dajov/features/library/domain/entities/dajov_album.dart';
import 'package:dajov/features/library/presentation/providers/albums_provider.dart';
import 'package:dajov/features/player/domain/entities/dajov_track.dart';
import 'package:dajov/features/player/presentation/providers/player_engine_providers.dart';
import 'package:dajov/features/player/presentation/providers/player_ui_provider.dart';
import 'package:dajov/features/profile/presentation/providers/auth_profile_provider.dart';
import 'package:dajov/features/share_cards/data/services/share_card_exporter.dart';
import 'package:dajov/features/wrapped/domain/entities/listening_stats.dart';
import 'package:dajov/features/wrapped/presentation/providers/listening_stats_provider.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:media_kit_video/media_kit_video.dart';

Future<void> showDajovWrappedSheet(
  BuildContext context, {
  bool? forceDemo,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: false,
    enableDrag: false,
    backgroundColor: Colors.transparent,
    builder: (BuildContext sheetContext) {
      return DajovWrappedStoriesSheet(forceDemo: forceDemo);
    },
  );
}

class DajovWrappedStoriesSheet extends ConsumerStatefulWidget {
  const DajovWrappedStoriesSheet({super.key, this.forceDemo});

  final bool? forceDemo;

  @override
  ConsumerState<DajovWrappedStoriesSheet> createState() =>
      _DajovWrappedStoriesSheetState();
}

class _DajovWrappedStoriesSheetState
    extends ConsumerState<DajovWrappedStoriesSheet>
    with TickerProviderStateMixin {
  static const int _chapterCount = 9;

  late final PageController _verticalController;
  late final AnimationController _waveController;
  late final AnimationController _chapterTimer;
  final GlobalKey _storyCaptureKey = GlobalKey();

  int _currentChapter = 0;
  bool _useDemo = false;
  bool _isExporting = false;
  bool _hideChromeForCapture = false;
  bool _chapter4VideoActive = false;

  static const List<int> _chapterSeconds = <int>[
    7, // 0: Intro ondas + globo
    9, // 1: Minutos escuchados con palabras ascendentes
    9, // 2: Top géneros interactivos
    8, // 3: Química musical (corazón 3D iridiscente)
    15, // 4: Matriz de portadas -> zoom #1 -> video clip de fondo
    9, // 5: Lista Top 5 canciones
    8, // 6: Pila de álbumes 2026
    20, // 7: Sobre sellado realista deslizable + tarjetas 3D
    14, // 8: Gran final «Uf, qué año»
  ];

  @override
  void initState() {
    super.initState();
    final ListeningStats real = ref.read(listeningStatsProvider);
    _useDemo = widget.forceDemo ?? !real.hasRealData;

    _verticalController = PageController();
    _waveController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 10),
    )..repeat();

    _chapterTimer = AnimationController(
      vsync: this,
      duration: Duration(seconds: _chapterSeconds[0]),
    )..addStatusListener((AnimationStatus status) {
        if (status == AnimationStatus.completed &&
            mounted &&
            _currentChapter < _chapterCount - 1 &&
            _currentChapter != 7) {
          // El capítulo 7 (sobre sellado deslizable) espera a que el usuario lo abra
          _goToChapter(_currentChapter + 1);
        }
      });
    unawaited(_chapterTimer.forward());
  }

  @override
  void dispose() {
    _chapterTimer.dispose();
    _waveController.dispose();
    _verticalController.dispose();
    super.dispose();
  }

  void _startTimerForChapter(int index) {
    final int secs = _chapterSeconds[index.clamp(0, _chapterCount - 1)];
    _chapterTimer.duration = Duration(seconds: secs);
    if (index == 7) {
      // Pausado en el sobre sellado para que el usuario deslice con calma
      _chapterTimer.stop();
      _chapterTimer.value = 0.0;
    } else {
      _chapterTimer.forward(from: 0);
    }
  }

  void _goToChapter(int index) {
    final int target = index.clamp(0, _chapterCount - 1);
    if (target == _currentChapter) return;
    setState(() {
      _currentChapter = target;
      if (target != 4) _chapter4VideoActive = false;
    });
    _startTimerForChapter(target);
    unawaited(
      _verticalController.animateToPage(
        target,
        duration: const Duration(milliseconds: 560),
        curve: Curves.easeOutCubic,
      ),
    );
  }

  List<DajovTrack> _buildTracksFromStats(ListeningStats stats) {
    return stats.topTracks.map((WrappedTrackStat t) {
      final int avgSec = t.playCount > 0
          ? (t.totalSeconds ~/ t.playCount).clamp(120, 420)
          : 200;
      return DajovTrack(
        id: t.trackId,
        title: t.title,
        artist: t.artist,
        album: t.album.isNotEmpty ? t.album : 'Dajov Wrapped ${stats.year}',
        duration: Duration(seconds: avgSec),
        artworkUrl: t.artworkUrl,
        genre: t.genre.isNotEmpty ? t.genre : 'Pop',
        dominantColorValue: DajovColors.cyan.toARGB32(),
        hasOfficialVideo: true,
      );
    }).toList(growable: false);
  }

  void _playWrappedTrackAt(
    ListeningStats stats,
    int index, {
    PlaybackMode? preferredMode,
  }) {
    final List<DajovTrack> queue = _buildTracksFromStats(stats);
    if (queue.isEmpty) return;
    final int safeIndex = index.clamp(0, queue.length - 1);
    unawaited(
      ref.read(playerUiProvider.notifier).selectTrack(
            queue[safeIndex],
            queue: queue,
            preferredMode: preferredMode,
          ),
    );
  }

  List<String> _collectMatrixArtworks(ListeningStats stats) {
    final Set<String> urls = <String>{};
    for (final WrappedTrackStat t in stats.topTracks) {
      if (t.artworkUrl.trim().isNotEmpty) urls.add(t.artworkUrl.trim());
    }
    try {
      final AlbumsState albums = ref.read(albumsProvider);
      for (final DajovAlbum a in albums.allAlbums) {
        for (final DajovTrack t in a.tracks) {
          final String? u = t.artworkUrl;
          if (u != null && u.trim().isNotEmpty) urls.add(u.trim());
        }
      }
      final HomeRecommendationsState recs =
          ref.read(homeRecommendationsProvider);
      for (final DajovTrack t in recs.tracks) {
        final String? u = t.artworkUrl;
        if (u != null && u.trim().isNotEmpty) urls.add(u.trim());
      }
    } catch (_) {}

    // Portadas HD de respaldo para garantizar una matriz visual rica de 35 celdas
    const List<String> fallbackArt = <String>[
      'https://i.ytimg.com/vi/4NRXx6U8ABQ/hqdefault.jpg',
      'https://i.ytimg.com/vi/_ovdm2yX4MA/hqdefault.jpg',
      'https://i.ytimg.com/vi/H5v3kku4y6Q/hqdefault.jpg',
      'https://i.ytimg.com/vi/Cr8K88UcO0s/hqdefault.jpg',
      'https://i.ytimg.com/vi/a5uQMwRMHcs/hqdefault.jpg',
      'https://i.ytimg.com/vi/XXYlFuWEuKI/hqdefault.jpg',
      'https://i.ytimg.com/vi/kTJczUoc26U/hqdefault.jpg',
      'https://i.ytimg.com/vi/TUVcZfQe-Kw/hqdefault.jpg',
      'https://i.ytimg.com/vi/fHI8X4OXluQ/hqdefault.jpg',
      'https://i.ytimg.com/vi/UceaB4D0jpo/hqdefault.jpg',
      'https://i.ytimg.com/vi/JGwWNGJdvx8/hqdefault.jpg',
      'https://i.ytimg.com/vi/DyDfgMOUjCI/hqdefault.jpg',
      'https://i.ytimg.com/vi/09R8_2nJtjg/hqdefault.jpg',
      'https://i.ytimg.com/vi/SlPhMPnQ58k/hqdefault.jpg',
      'https://i.ytimg.com/vi/60ItHLz5WEA/hqdefault.jpg',
      'https://i.ytimg.com/vi/hT_nvWreIhg/hqdefault.jpg',
      'https://i.ytimg.com/vi/OPf0YbXqDm0/hqdefault.jpg',
      'https://i.ytimg.com/vi/bpOSxM0rNPM/hqdefault.jpg',
      'https://i.ytimg.com/vi/34Na4j8AVgA/hqdefault.jpg',
      'https://i.ytimg.com/vi/fJ9rUzIMcZQ/hqdefault.jpg',
      'https://i.ytimg.com/vi/pRpeEdMmmQ0/hqdefault.jpg',
      'https://i.ytimg.com/vi/QcIy9NiNbmo/hqdefault.jpg',
      'https://i.ytimg.com/vi/2Vv-BfVoq4g/hqdefault.jpg',
      'https://i.ytimg.com/vi/e-ORhEE9VVg/hqdefault.jpg',
    ];
    for (final String f in fallbackArt) {
      if (urls.length >= 35) break;
      urls.add(f);
    }
    return urls.toList(growable: false);
  }

  Future<void> _shareCurrentStory(ListeningStats stats) async {
    if (_isExporting) return;
    _chapterTimer.stop();
    setState(() {
      _isExporting = true;
      _hideChromeForCapture = true;
    });
    await Future<void>.delayed(const Duration(milliseconds: 60));

    try {
      final WrappedTrackStat? top =
          stats.topTracks.isNotEmpty ? stats.topTracks.first : null;
      final DajovTrack stubTrack = DajovTrack(
        id: 'wrapped-${stats.year}-ch$_currentChapter',
        title: 'Dajov Wrapped ${stats.year}',
        artist: top?.artist ?? 'Dajov',
        album: 'Wrapped ${stats.year}',
        duration: Duration(seconds: stats.totalSeconds),
        artworkUrl: top?.artworkUrl ?? '',
        genre: 'Wrapped',
        dominantColorValue: DajovColors.cyan.toARGB32(),
      );
      final result = await ShareCardExporter.saveCardPng(
        boundaryKey: _storyCaptureKey,
        track: stubTrack,
        pixelRatio: 2.6,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          content: Text(
            'Historia guardada en PNG (${(result.byteLength / 1024).round()} KB)',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          content: Text('No se pudo compartir esta historia: $e'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isExporting = false;
          _hideChromeForCapture = false;
        });
      }
    }
  }

  bool get _chapterShowsSharePill =>
      _currentChapter == 1 ||
      _currentChapter == 2 ||
      _currentChapter == 3 ||
      _currentChapter == 4 ||
      _currentChapter == 5 ||
      _currentChapter == 6 ||
      _currentChapter == 7 ||
      _currentChapter == 8;

  @override
  Widget build(BuildContext context) {
    final ListeningStats realStats = ref.watch(listeningStatsProvider);
    final ListeningStats stats =
        _useDemo ? ListeningStats.demo(realStats.year) : realStats;
    final String rawUserName = ref.watch(
      authProfileProvider.select((AuthProfileState s) => s.profile.displayName),
    );
    final String firstName = _resolveFirstName(rawUserName);
    final PlayerUiState playerState = ref.watch(playerUiProvider);
    final VideoController? videoController = ref.watch(videoControllerProvider);

    final Size screen = MediaQuery.sizeOf(context);
    final bool isDesktop = screen.width >= 760;

    final WrappedTrackStat? pillTrack = stats.topTracks.isNotEmpty
        ? stats.topTracks[_currentChapter % stats.topTracks.length]
        : null;
    final String nowPlayingLabel = playerState.hasActiveStream
        ? '${playerState.currentTrack.title} • ${playerState.currentTrack.artist}'
        : (pillTrack != null
            ? '${pillTrack.title} • ${pillTrack.artist}'
            : 'Dajov Wrapped ${stats.year}');

    final bool transparentForWebVideo =
        kIsWeb && _currentChapter == 4 && _chapter4VideoActive;

    final Widget viewport = ClipRRect(
      borderRadius: BorderRadius.circular(isDesktop ? 28 : 0),
      child: RepaintBoundary(
        key: _storyCaptureKey,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: transparentForWebVideo
                ? Colors.transparent
                : const Color(0xFF0A0A0D),
          ),
          child: Stack(
            fit: StackFit.expand,
            children: <Widget>[
              // Fondo de ondas sonoras cromáticas iridiscentes (oculto cuando el video de fondo toma el escenario)
              if (!(_currentChapter == 4 && _chapter4VideoActive))
                AnimatedBuilder(
                  animation: _waveController,
                  builder: (BuildContext context, Widget? _) {
                    return CustomPaint(
                      painter: _ChromaticWaveBackgroundPainter(
                        progress: _waveController.value,
                        chapter: _currentChapter,
                        primary: DajovColors.cyan,
                        bright: DajovColors.cyanBright,
                        deep: DajovColors.cyanDeep,
                      ),
                    );
                  },
                ),

              // Recorrido vertical fluido por capítulos
              PageView(
                controller: _verticalController,
                scrollDirection: Axis.vertical,
                physics: const BouncingScrollPhysics(),
                onPageChanged: (int page) {
                  setState(() {
                    _currentChapter = page;
                    if (page != 4) _chapter4VideoActive = false;
                  });
                  _startTimerForChapter(page);
                },
                children: <Widget>[
                  _Chapter0Intro(
                    firstName: firstName,
                    stats: stats,
                    waveProgress: _waveController,
                  ),
                  _Chapter1Minutes(stats: stats),
                  _Chapter2TopGenres(
                    stats: stats,
                    onPlayGenreIndex: (int idx) =>
                        _playWrappedTrackAt(stats, idx),
                  ),
                  _Chapter3SoundChemistry(
                    stats: stats,
                    waveProgress: _waveController,
                  ),
                  _Chapter4CoverMatrixVideoReveal(
                    stats: stats,
                    artworkPool: _collectMatrixArtworks(stats),
                    videoController: videoController,
                    playerState: playerState,
                    onLockedOnTopTrack: () {
                      if (mounted && _currentChapter == 4) {
                        setState(() => _chapter4VideoActive = true);
                      }
                      _playWrappedTrackAt(
                        stats,
                        0,
                        preferredMode: PlaybackMode.video,
                      );
                    },
                  ),
                  _Chapter5TopSongsList(
                    stats: stats,
                    onSelectSong: (int idx) => _playWrappedTrackAt(stats, idx),
                  ),
                  _Chapter6AlbumsStack(stats: stats),
                  _Chapter7HolographicArtistPack(
                    stats: stats,
                    shimmerAnimation: _waveController,
                    onPauseAutoAdvance: () => _chapterTimer.stop(),
                  ),
                  _Chapter8Finale(
                    stats: stats,
                    firstName: firstName,
                    onPlayMix: () => _playWrappedTrackAt(stats, 0),
                  ),
                ],
              ),

              // Barra superior (← | cápsula musical | 🔊 + Demo/Real)
              if (!_hideChromeForCapture)
                SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 10, 14, 0),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            _CircleChromeButton(
                              icon: Icons.arrow_back_rounded,
                              tooltip: 'Cerrar Wrapped',
                              onTap: () => Navigator.of(context).pop(),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Center(
                                child: GestureDetector(
                                  onTap: () => _playWrappedTrackAt(
                                    stats,
                                    _currentChapter %
                                        math.max(1, stats.topTracks.length),
                                  ),
                                  child: Container(
                                    constraints:
                                        const BoxConstraints(maxWidth: 230),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 7,
                                    ),
                                    decoration: BoxDecoration(
                                      color:
                                          Colors.black.withValues(alpha: 0.56),
                                      borderRadius: BorderRadius.circular(20),
                                      border: Border.all(
                                        color: Colors.white
                                            .withValues(alpha: 0.14),
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: <Widget>[
                                        _AnimatedMiniEqualizer(
                                          animation: _waveController,
                                          isActive: playerState.isPlaying,
                                        ),
                                        const SizedBox(width: 7),
                                        Flexible(
                                          child: Text(
                                            nowPlayingLabel,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            _CircleChromeButton(
                              icon: playerState.isMuted
                                  ? Icons.volume_off_rounded
                                  : Icons.volume_up_rounded,
                              tooltip: playerState.isMuted
                                  ? 'Activar sonido'
                                  : 'Silenciar',
                              onTap: () => ref
                                  .read(playerUiProvider.notifier)
                                  .toggleMute(),
                            ),
                          ],
                        ),
                        if (_useDemo || realStats.hasRealData)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: <Widget>[
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color:
                                        Colors.black.withValues(alpha: 0.50),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: DajovColors.cyan
                                          .withValues(alpha: 0.42),
                                    ),
                                  ),
                                  child: Text(
                                    _useDemo
                                        ? 'MUESTRA DEMO • ${_currentChapter + 1}/$_chapterCount'
                                        : 'WRAPPED ${stats.year} • ${_currentChapter + 1}/$_chapterCount',
                                    style: TextStyle(
                                      color: DajovColors.cyanBright,
                                      fontSize: 9.8,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 0.8,
                                    ),
                                  ),
                                ),
                                if (realStats.hasRealData) ...<Widget>[
                                  const SizedBox(width: 6),
                                  GestureDetector(
                                    onTap: () =>
                                        setState(() => _useDemo = !_useDemo),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 9,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.white
                                            .withValues(alpha: 0.14),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Text(
                                        _useDemo ? 'Ver mis datos' : 'Ver demo',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 9.8,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ),

              // Barra inferior estilo Spotify Wrapped: «Siguiente ↓» + «Compartir esta historia» + línea de progreso
              if (!_hideChromeForCapture)
                Positioned(
                  left: 16,
                  right: 16,
                  bottom: 14,
                  child: SafeArea(
                    top: false,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: <Widget>[
                            if (_currentChapter < _chapterCount - 1)
                              Column(
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  Text(
                                    'Siguiente',
                                    style: TextStyle(
                                      color:
                                          Colors.white.withValues(alpha: 0.84),
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 5),
                                  _CircleChromeButton(
                                    icon: Icons.arrow_downward_rounded,
                                    tooltip: 'Siguiente historia',
                                    onTap: () =>
                                        _goToChapter(_currentChapter + 1),
                                  ),
                                ],
                              )
                            else
                              _CircleChromeButton(
                                icon: Icons.replay_rounded,
                                tooltip: 'Volver al inicio',
                                onTap: () => _goToChapter(0),
                              ),
                            const Spacer(),
                            if (_chapterShowsSharePill)
                              Material(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(26),
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(26),
                                  onTap: _isExporting
                                      ? null
                                      : () => unawaited(
                                            _shareCurrentStory(stats),
                                          ),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 20,
                                      vertical: 11,
                                    ),
                                    child: Text(
                                      _isExporting
                                          ? 'Guardando...'
                                          : 'Compartir esta historia',
                                      style: const TextStyle(
                                        color: Color(0xFF0A0A0D),
                                        fontSize: 12.8,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            const Spacer(),
                            const SizedBox(width: 40),
                          ],
                        ),
                        const SizedBox(height: 10),
                        AnimatedBuilder(
                          animation: _chapterTimer,
                          builder: (BuildContext context, Widget? _) {
                            final double progress =
                                ((_currentChapter + _chapterTimer.value) /
                                        _chapterCount)
                                    .clamp(0.04, 1.0);
                            return ClipRRect(
                              borderRadius: BorderRadius.circular(3),
                              child: Container(
                                height: 3,
                                width: double.infinity,
                                color: Colors.white.withValues(alpha: 0.16),
                                alignment: Alignment.centerLeft,
                                child: FractionallySizedBox(
                                  widthFactor: progress,
                                  child: Container(color: Colors.white),
                                ),
                              ),
                            );
                          },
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

    if (!isDesktop) {
      return SizedBox.expand(child: viewport);
    }

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: SizedBox(
          width: 420,
          height: math.min(820, screen.height - 40),
          child: viewport,
        ),
      ),
    );
  }

  static String _resolveFirstName(String raw) {
    final String clean = raw.trim();
    if (clean.isEmpty || clean.toLowerCase() == 'invitado') {
      return 'amante de la música';
    }
    return clean.split(' ').first;
  }
}

class _CircleChromeButton extends StatelessWidget {
  const _CircleChromeButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black.withValues(alpha: 0.52),
      shape: CircleBorder(
        side: BorderSide(color: Colors.white.withValues(alpha: 0.18)),
      ),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Tooltip(
          message: tooltip,
          child: SizedBox(
            width: 38,
            height: 38,
            child: Icon(icon, color: Colors.white, size: 19),
          ),
        ),
      ),
    );
  }
}

class _AnimatedMiniEqualizer extends StatelessWidget {
  const _AnimatedMiniEqualizer({
    required this.animation,
    required this.isActive,
  });

  final Animation<double> animation;
  final bool isActive;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: animation,
      builder: (BuildContext context, Widget? _) {
        final double t = animation.value * math.pi * 8;
        return SizedBox(
          width: 13,
          height: 12,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: List<Widget>.generate(3, (int i) {
              final double h = isActive
                  ? 4.0 + 7.5 * (0.5 + 0.5 * math.sin(t + i * 1.7))
                  : (i == 1 ? 10.0 : 6.0);
              return Container(
                width: 2.6,
                height: h,
                decoration: BoxDecoration(
                  color: DajovColors.cyanBright,
                  borderRadius: BorderRadius.circular(2),
                ),
              );
            }),
          ),
        );
      },
    );
  }
}

/// Pintor de ondas sonoras concéntricas iridiscentes (arriba y abajo) con
/// centro negro profundo.
class _ChromaticWaveBackgroundPainter extends CustomPainter {
  const _ChromaticWaveBackgroundPainter({
    required this.progress,
    required this.chapter,
    required this.primary,
    required this.bright,
    required this.deep,
  });

  final double progress;
  final int chapter;
  final Color primary;
  final Color bright;
  final Color deep;

  static Color _shiftHue(Color c, double deg, {double satBoost = 0.0}) {
    final HSLColor hsl = HSLColor.fromColor(c);
    final double h = (hsl.hue + deg) % 360.0;
    return hsl
        .withHue(h < 0 ? h + 360.0 : h)
        .withSaturation((hsl.saturation + satBoost).clamp(0.35, 1.0))
        .toColor();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final Rect bounds = Offset.zero & size;
    canvas.drawRect(bounds, Paint()..color = const Color(0xFF0A0A0E));

    final double phase = progress * math.pi * 2.0;
    final Color prismA = _shiftHue(primary, 0, satBoost: 0.15);
    final Color prismB = _shiftHue(bright, 68, satBoost: 0.18);
    final Color prismC = _shiftHue(primary, -58, satBoost: 0.18);

    if (chapter == 7) {
      final Paint nebula = Paint()
        ..shader = RadialGradient(
          center: const Alignment(0.0, -0.2),
          radius: 1.05,
          colors: <Color>[
            prismC.withValues(alpha: 0.34),
            deep.withValues(alpha: 0.24),
            const Color(0xFF08080C),
          ],
        ).createShader(bounds);
      canvas.drawRect(bounds, nebula);
      return;
    }

    final int ringCount = (chapter == 0 || chapter == 8) ? 5 : 4;
    final Offset topOrigin = Offset(
      size.width * (0.5 + 0.12 * math.sin(phase + chapter)),
      -size.height * 0.08,
    );
    final Offset bottomOrigin = Offset(
      size.width * (0.5 - 0.14 * math.cos(phase + chapter * 0.7)),
      size.height * 1.08,
    );

    _drawIridescentWaveStack(
      canvas: canvas,
      origin: topOrigin,
      maxRadius: size.height * 0.44,
      rings: ringCount,
      phase: progress,
      c1: prismA,
      c2: prismB,
      c3: prismC,
    );
    _drawIridescentWaveStack(
      canvas: canvas,
      origin: bottomOrigin,
      maxRadius: size.height * 0.44,
      rings: ringCount,
      phase: (progress + 0.5) % 1.0,
      c1: prismC,
      c2: prismA,
      c3: prismB,
    );

    final Paint centerVignette = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: <Color>[
          Colors.transparent,
          const Color(0xFF0A0A0E).withValues(alpha: 0.86),
          const Color(0xFF0A0A0E).withValues(alpha: 0.92),
          Colors.transparent,
        ],
        stops: const <double>[0.0, 0.30, 0.70, 1.0],
      ).createShader(bounds);
    canvas.drawRect(bounds, centerVignette);
  }

  void _drawIridescentWaveStack({
    required Canvas canvas,
    required Offset origin,
    required double maxRadius,
    required int rings,
    required double phase,
    required Color c1,
    required Color c2,
    required Color c3,
  }) {
    for (int i = 0; i < rings; i++) {
      final double t = ((i / rings) + phase) % 1.0;
      final double r = maxRadius * (0.20 + 0.80 * t);
      final double fade = math.sin(t * math.pi).clamp(0.0, 1.0);
      final double stroke = 20.0 + 18.0 * (1.0 - t);

      final List<(Color, double)> layers = <(Color, double)>[
        (c3, -7.0),
        (c2, 7.0),
        (c1, 0.0),
      ];
      for (final (Color col, double offset) in layers) {
        final Paint ringPaint = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14)
          ..color = col.withValues(alpha: 0.34 * fade);
        canvas.drawOval(
          Rect.fromCenter(
            center: origin.translate(offset, 0),
            width: r * 2.15,
            height: r * 1.35,
          ),
          ringPaint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _ChromaticWaveBackgroundPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.chapter != chapter ||
        oldDelegate.primary != primary;
  }
}

// ============================================================================
// CAPÍTULO 0: INTRO («Prepárate, <Nombre>» -> Globo Wrapped)
// ============================================================================
class _Chapter0Intro extends StatefulWidget {
  const _Chapter0Intro({
    required this.firstName,
    required this.stats,
    required this.waveProgress,
  });

  final String firstName;
  final ListeningStats stats;
  final Animation<double> waveProgress;

  @override
  State<_Chapter0Intro> createState() => _Chapter0IntroState();
}

class _Chapter0IntroState extends State<_Chapter0Intro> {
  bool _showSecondBeat = false;
  Timer? _beatTimer;

  @override
  void initState() {
    super.initState();
    _beatTimer = Timer(const Duration(milliseconds: 2400), () {
      if (mounted) setState(() => _showSecondBeat = true);
    });
  }

  @override
  void dispose() {
    _beatTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 30),
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 650),
          switchInCurve: Curves.easeOutCubic,
          child: !_showSecondBeat
              ? Text(
                  'Prepárate, ${widget.firstName}',
                  key: const ValueKey<String>('beat1'),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: DajovColors.cyanBright,
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.4,
                  ),
                )
              : Column(
                  key: const ValueKey<String>('beat2'),
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Container(
                      width: 180,
                      height: 180,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          colors: <Color>[
                            DajovColors.cyan.withValues(alpha: 0.30),
                            const Color(0xFF13131C),
                            const Color(0xFF09090D),
                          ],
                        ),
                        border: Border.all(
                          color: DajovColors.cyanBright.withValues(alpha: 0.35),
                        ),
                        boxShadow: <BoxShadow>[
                          BoxShadow(
                            color: DajovColors.cyan.withValues(alpha: 0.28),
                            blurRadius: 38,
                          ),
                        ],
                      ),
                      alignment: Alignment.center,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Text(
                              'WRAPPED ${widget.stats.year}',
                              style: TextStyle(
                                color: DajovColors.cyanBright,
                                fontSize: 15,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 1.1,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Tu universo musical en Dajov está listo.\nTe toca a ti.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.80),
                                fontSize: 11.5,
                                height: 1.35,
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
  }
}

// ============================================================================
// CAPÍTULO 1: MINUTOS ESCUCHADOS CON PALABRAS DINÁMICAS ASCENDENTES
// (Bien -> Bueno -> Muy bueno -> Genial -> Excelente -> Increíble -> ¡Estupendo!)
// ============================================================================
class _Chapter1Minutes extends StatefulWidget {
  const _Chapter1Minutes({required this.stats});
  final ListeningStats stats;

  @override
  State<_Chapter1Minutes> createState() => _Chapter1MinutesState();
}

class _Chapter1MinutesState extends State<_Chapter1Minutes>
    with SingleTickerProviderStateMixin {
  bool _showCounter = false;
  Timer? _leadTimer;
  late final AnimationController _countController;

  @override
  void initState() {
    super.initState();
    _countController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3400),
    );
    _leadTimer = Timer(const Duration(milliseconds: 1450), () {
      if (!mounted) return;
      setState(() => _showCounter = true);
      unawaited(_countController.forward());
    });
  }

  @override
  void dispose() {
    _leadTimer?.cancel();
    _countController.dispose();
    super.dispose();
  }

  static String _formatThousands(int value) {
    final String s = value.toString();
    final StringBuffer out = StringBuffer();
    for (int i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) out.write(',');
      out.write(s[i]);
    }
    return out.toString();
  }

  static ({String word, double scale}) _milestoneForProgress(
    double t,
    int targetMinutes,
  ) {
    if (t < 0.14) return (word: 'Bien', scale: 0.96);
    if (t < 0.28) return (word: 'Bueno', scale: 1.00);
    if (t < 0.44) return (word: 'Muy bueno', scale: 1.04);
    if (t < 0.60) return (word: 'Genial', scale: 1.08);
    if (t < 0.76) return (word: 'Excelente', scale: 1.13);
    if (t < 0.90) return (word: 'Increíble', scale: 1.18);
    if (targetMinutes >= 20000) {
      return (word: '¡Legendario!', scale: 1.24);
    }
    return (word: '¡Estupendo!', scale: 1.22);
  }

  @override
  Widget build(BuildContext context) {
    final int targetMinutes = math.max(1, widget.stats.totalMinutes);
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28),
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 500),
          child: !_showCounter
              ? Column(
                  key: const ValueKey<String>('lead'),
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      'Escuchaste mucho este año',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: DajovColors.cyanBright,
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Llevamos la cuenta.',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.78),
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                )
              : AnimatedBuilder(
                  key: const ValueKey<String>('counter'),
                  animation: _countController,
                  builder: (BuildContext context, Widget? _) {
                    final double curved =
                        Curves.easeOutCubic.transform(_countController.value);
                    final int currentVal =
                        (targetMinutes * curved).round().clamp(0, targetMinutes);
                    final ({String word, double scale}) milestone =
                        _milestoneForProgress(
                      _countController.value,
                      targetMinutes,
                    );
                    final bool finished = _countController.value >= 0.96;

                    return Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        SizedBox(
                          height: 36,
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 240),
                            switchInCurve: Curves.easeOutBack,
                            switchOutCurve: Curves.easeIn,
                            transitionBuilder:
                                (Widget child, Animation<double> anim) {
                              return FadeTransition(
                                opacity: anim,
                                child: SlideTransition(
                                  position: Tween<Offset>(
                                    begin: const Offset(0, 0.45),
                                    end: Offset.zero,
                                  ).animate(anim),
                                  child: ScaleTransition(
                                    scale: Tween<double>(begin: 0.82, end: 1.0)
                                        .animate(anim),
                                    child: child,
                                  ),
                                ),
                              );
                            },
                            child: Text(
                              milestone.word,
                              key: ValueKey<String>(milestone.word),
                              style: TextStyle(
                                color: finished
                                    ? DajovColors.cyanBright
                                    : Color.lerp(
                                        Colors.white,
                                        DajovColors.cyanBright,
                                        _countController.value,
                                      ),
                                fontSize: 17 * milestone.scale,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 0.4,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            _formatThousands(currentVal),
                            style: TextStyle(
                              color: DajovColors.cyanBright,
                              fontSize: 78,
                              fontWeight: FontWeight.w900,
                              letterSpacing: -2.5,
                              height: 1.0,
                              shadows: <Shadow>[
                                Shadow(
                                  color: DajovColors.cyan.withValues(
                                    alpha: 0.35 + 0.35 * _countController.value,
                                  ),
                                  blurRadius: 28,
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        const Text(
                          'minutos escuchados',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 12),
                        AnimatedOpacity(
                          opacity: finished ? 1.0 : 0.0,
                          duration: const Duration(milliseconds: 450),
                          child: Text(
                            'Sumaste ${widget.stats.totalPlays} reproducciones con ${widget.stats.uniqueArtistsCount} artistas distintos en Dajov HD.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.76),
                              fontSize: 12.8,
                              height: 1.38,
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
        ),
      ),
    );
  }
}

// ============================================================================
// CAPÍTULO 2: TUS TOP GÉNEROS (Lista interactiva)
// ============================================================================
class _Chapter2TopGenres extends StatefulWidget {
  const _Chapter2TopGenres({
    required this.stats,
    required this.onPlayGenreIndex,
  });

  final ListeningStats stats;
  final ValueChanged<int> onPlayGenreIndex;

  @override
  State<_Chapter2TopGenres> createState() => _Chapter2TopGenresState();
}

class _Chapter2TopGenresState extends State<_Chapter2TopGenres> {
  int _selectedIdx = 0;

  @override
  Widget build(BuildContext context) {
    final List<String> genres = widget.stats.effectiveTopGenres;
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 92, 22, 92),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            'Tus top géneros',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: DajovColors.cyanBright,
              fontSize: 14,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 20),
          ...List<Widget>.generate(genres.length, (int i) {
            final bool isActive = i == _selectedIdx;
            return TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 0.0, end: 1.0),
              duration: Duration(milliseconds: 350 + i * 95),
              curve: Curves.easeOutCubic,
              builder: (BuildContext context, double v, Widget? child) {
                return Opacity(
                  opacity: v,
                  child: Transform.translate(
                    offset: Offset(0, 18 * (1 - v)),
                    child: child,
                  ),
                );
              },
              child: GestureDetector(
                onTap: () {
                  setState(() => _selectedIdx = i);
                  widget.onPlayGenreIndex(i);
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  padding: EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: isActive ? 15 : 13,
                  ),
                  decoration: BoxDecoration(
                    color: isActive
                        ? Colors.white.withValues(alpha: 0.06)
                        : Colors.transparent,
                    border: isActive
                        ? Border.all(
                            color: Colors.white.withValues(alpha: 0.65),
                            width: 1.1,
                          )
                        : Border(
                            bottom: BorderSide(
                              color: Colors.white.withValues(alpha: 0.16),
                            ),
                          ),
                  ),
                  child: Row(
                    children: <Widget>[
                      SizedBox(
                        width: 22,
                        child: Text(
                          '${i + 1}',
                          style: TextStyle(
                            color: isActive
                                ? Colors.white
                                : DajovColors.cyanBright,
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              genres[i],
                              style: TextStyle(
                                color: isActive
                                    ? Colors.white
                                    : DajovColors.cyanBright,
                                fontSize: isActive ? 21 : 18,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            if (isActive) ...<Widget>[
                              const SizedBox(height: 2),
                              Text(
                                'Toca para cambiar de canción',
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.68),
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      Icon(
                        isActive
                            ? Icons.equalizer_rounded
                            : Icons.play_arrow_rounded,
                        color:
                            isActive ? Colors.white : DajovColors.cyanBright,
                        size: 20,
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }
}

// ============================================================================
// CAPÍTULO 3: QUÍMICA MUSICAL / ESTADO SONORO (Corazón 3D iridiscente)
// ============================================================================
class _Chapter3SoundChemistry extends StatelessWidget {
  const _Chapter3SoundChemistry({
    required this.stats,
    required this.waveProgress,
  });

  final ListeningStats stats;
  final Animation<double> waveProgress;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 28),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Text(
            'Tú y tu música tuvieron química',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: DajovColors.cyanBright,
              fontSize: 14.5,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 22),
          AnimatedBuilder(
            animation: waveProgress,
            builder: (BuildContext context, Widget? _) {
              final double floatY =
                  math.sin(waveProgress.value * math.pi * 2) * 7.0;
              return Transform.translate(
                offset: Offset(0, floatY),
                child: SizedBox(
                  width: 175,
                  height: 165,
                  child: CustomPaint(
                    painter: _IridescentHeart3DPainter(
                      primary: DajovColors.cyan,
                      bright: DajovColors.cyanBright,
                      deep: DajovColors.cyanDeep,
                    ),
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 22),
          Text(
            stats.listenerArchetype,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 30,
              fontWeight: FontWeight.w900,
              height: 1.08,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: BoxDecoration(
              color: DajovColors.cyan.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: DajovColors.cyan.withValues(alpha: 0.45),
              ),
            ),
            child: Text(
              'Pico de escucha: ${stats.dominantTimeLabel}',
              style: TextStyle(
                color: DajovColors.cyanBright,
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            stats.archetypeDescription,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.76),
              fontSize: 13.5,
              height: 1.38,
            ),
          ),
        ],
      ),
    );
  }
}

class _IridescentHeart3DPainter extends CustomPainter {
  const _IridescentHeart3DPainter({
    required this.primary,
    required this.bright,
    required this.deep,
  });

  final Color primary;
  final Color bright;
  final Color deep;

  Path _heartPath(Rect r) {
    final double w = r.width;
    final double h = r.height;
    final double ox = r.left;
    final double oy = r.top;
    final Path p = Path();
    p.moveTo(ox + w * 0.5, oy + h * 0.88);
    p.cubicTo(
      ox + w * 0.08,
      oy + h * 0.60,
      ox - w * 0.04,
      oy + h * 0.24,
      ox + w * 0.25,
      oy + h * 0.12,
    );
    p.cubicTo(
      ox + w * 0.41,
      oy + h * 0.06,
      ox + w * 0.5,
      oy + h * 0.19,
      ox + w * 0.5,
      oy + h * 0.26,
    );
    p.cubicTo(
      ox + w * 0.5,
      oy + h * 0.19,
      ox + w * 0.59,
      oy + h * 0.06,
      ox + w * 0.75,
      oy + h * 0.12,
    );
    p.cubicTo(
      ox + w * 1.04,
      oy + h * 0.24,
      ox + w * 0.92,
      oy + h * 0.60,
      ox + w * 0.5,
      oy + h * 0.88,
    );
    p.close();
    return p;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final HSLColor hsl = HSLColor.fromColor(primary);
    final Color prismLime =
        hsl.withHue((hsl.hue + 85) % 360).withSaturation(0.9).toColor();
    final Color prismCoral =
        hsl.withHue((hsl.hue - 38) % 360).withSaturation(0.92).toColor();

    for (int layer = 4; layer >= 1; layer--) {
      final Rect shifted =
          Rect.fromLTWH(0, layer * 5.5, size.width, size.height * 0.84);
      final Path p = _heartPath(shifted);
      final Paint rimPaint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: <Color>[prismCoral, primary, prismLime, deep],
        ).createShader(shifted);
      canvas.drawPath(p, rimPaint);
      canvas.drawPath(
        p,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4
          ..color = Colors.black.withValues(alpha: 0.55),
      );
    }

    final Rect topRect = Rect.fromLTWH(0, 0, size.width, size.height * 0.84);
    final Path topHeart = _heartPath(topRect);
    canvas.drawPath(
      topHeart,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            bright,
            Color.lerp(primary, prismLime, 0.45)!,
            deep,
          ],
        ).createShader(topRect),
    );
    canvas.drawPath(
      topHeart,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..color = Colors.white.withValues(alpha: 0.45),
    );
  }

  @override
  bool shouldRepaint(covariant _IridescentHeart3DPainter oldDelegate) =>
      oldDelegate.primary != primary;
}

// ============================================================================
// CAPÍTULO 4: MATRIZ DE PORTADAS CON RECORRIDO LUPA -> ZOOM A TU #1 -> VIDEO DE FONDO
// ============================================================================
class _Chapter4CoverMatrixVideoReveal extends StatefulWidget {
  const _Chapter4CoverMatrixVideoReveal({
    required this.stats,
    required this.artworkPool,
    required this.videoController,
    required this.playerState,
    required this.onLockedOnTopTrack,
  });

  final ListeningStats stats;
  final List<String> artworkPool;
  final VideoController? videoController;
  final PlayerUiState playerState;
  final VoidCallback onLockedOnTopTrack;

  @override
  State<_Chapter4CoverMatrixVideoReveal> createState() =>
      _Chapter4CoverMatrixVideoRevealState();
}

class _Chapter4CoverMatrixVideoRevealState
    extends State<_Chapter4CoverMatrixVideoReveal>
    with TickerProviderStateMixin {
  static const int _cols = 5;
  static const int _rows = 7;
  static const int _targetCol = 2;
  static const int _targetRow = 3;

  // Recorrido fluido de la lupa/foco por varias portadas hasta caer en (2, 3)
  static const List<Offset> _tourWaypoints = <Offset>[
    Offset(0.8, 1.2),
    Offset(3.4, 1.6),
    Offset(1.1, 4.7),
    Offset(3.6, 5.0),
    Offset(1.4, 2.5),
    Offset(2.0, 3.0), // Destino final: Tu Canción #1
  ];

  late final AnimationController _sequenceController;
  late final AnimationController _kenBurnsController;
  bool _triggeredPlayback = false;

  @override
  void initState() {
    super.initState();
    _sequenceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 4900),
    )..addListener(() {
        if (!_triggeredPlayback && _sequenceController.value >= 0.72) {
          _triggeredPlayback = true;
          widget.onLockedOnTopTrack();
        }
      });
    _kenBurnsController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 12),
    )..repeat(reverse: true);
    unawaited(_sequenceController.forward());
  }

  @override
  void dispose() {
    _sequenceController.dispose();
    _kenBurnsController.dispose();
    super.dispose();
  }

  Offset _evaluateSpotlight(double tourT) {
    final double clamped = tourT.clamp(0.0, 1.0);
    final int segments = _tourWaypoints.length - 1;
    final double scaled = clamped * segments;
    final int idx = scaled.floor().clamp(0, segments - 1);
    final double localT = Curves.easeInOutCubic.transform(scaled - idx);
    return Offset.lerp(_tourWaypoints[idx], _tourWaypoints[idx + 1], localT)!;
  }

  @override
  Widget build(BuildContext context) {
    final WrappedTrackStat? top =
        widget.stats.topTracks.isNotEmpty ? widget.stats.topTracks.first : null;
    if (top == null) return const SizedBox.shrink();

    final List<String> pool = widget.artworkPool.isNotEmpty
        ? widget.artworkPool
        : <String>[top.artworkUrl];

    return AnimatedBuilder(
      animation: Listenable.merge(<Listenable>[
        _sequenceController,
        _kenBurnsController,
      ]),
      builder: (BuildContext context, Widget? _) {
        final double seq = _sequenceController.value;
        // 0.00 -> 0.68: Recorrido lupa por portadas
        // 0.68 -> 0.88: Zoom dramático hacia tu #1
        // 0.88 -> 1.00: Revelación de video clip en vivo de fondo
        final double tourT = (seq / 0.68).clamp(0.0, 1.0);
        final double zoomT =
            Curves.easeInOutCubic.transform(((seq - 0.68) / 0.22).clamp(0.0, 1.0));
        final double videoFadeT =
            Curves.easeOut.transform(((seq - 0.80) / 0.20).clamp(0.0, 1.0));
        final Offset spot = _evaluateSpotlight(tourT);

        final bool hasLiveNativeVideo = !kIsWeb &&
            widget.videoController != null &&
            widget.playerState.hasActiveStream &&
            widget.playerState.mode == PlaybackMode.video;

        return Stack(
          fit: StackFit.expand,
          children: <Widget>[
            // Capa de video corto / fondo en movimiento que aparece al acercarse a tu canción #1
            if (videoFadeT > 0.01)
              Opacity(
                opacity: videoFadeT,
                child: Stack(
                  fit: StackFit.expand,
                  children: <Widget>[
                    // Respaldo cinematográfico animado (Ken-Burns) mientras el video termina de cargar el primer frame
                    if (!kIsWeb)
                      Transform.scale(
                        scale: 1.12 + 0.14 * _kenBurnsController.value,
                        child: Transform.translate(
                          offset: Offset(
                            (_kenBurnsController.value - 0.5) * 26,
                            (_kenBurnsController.value - 0.5) * -18,
                          ),
                          child: _WrappedSquareArt(url: top.artworkUrl),
                        ),
                      ),
                    // Video oficial en vivo a pantalla completa reutilizando el Texture ID sin contención
                    if (hasLiveNativeVideo)
                      _WrappedLiveVideoSurface(
                        controller: widget.videoController!,
                      ),
                    // Degradado sutil arriba y abajo para legibilidad editorial
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: <Color>[
                            Colors.black.withValues(alpha: 0.55),
                            Colors.black.withValues(alpha: 0.16),
                            Colors.black.withValues(alpha: 0.28),
                            Colors.black.withValues(alpha: 0.86),
                          ],
                          stops: const <double>[0.0, 0.28, 0.62, 1.0],
                        ),
                      ),
                    ),
                  ],
                ),
              ),

            // Matriz 5x7 de portadas con efecto lupa dinámica (exacto a la captura del usuario)
            if (videoFadeT < 0.99)
              Opacity(
                opacity: (1.0 - videoFadeT * 0.96).clamp(0.0, 1.0),
                child: LayoutBuilder(
                  builder: (BuildContext context, BoxConstraints box) {
                    const double padX = 14;
                    const double padTop = 94;
                    const double padBottom = 104;
                    final double usableW =
                        math.max(120, box.maxWidth - padX * 2);
                    final double usableH =
                        math.max(160, box.maxHeight - padTop - padBottom);
                    final double cellW = usableW / _cols;
                    final double cellH = usableH / _rows;
                    final double baseTile = math.min(cellW, cellH) * 0.82;

                    final List<({int c, int r, double dist, bool isTarget})>
                        cells = <({int c, int r, double dist, bool isTarget})>[];
                    for (int r = 0; r < _rows; r++) {
                      for (int c = 0; c < _cols; c++) {
                        final double dist = (Offset(c.toDouble(), r.toDouble()) -
                                spot)
                            .distance;
                        cells.add((
                          c: c,
                          r: r,
                          dist: dist,
                          isTarget: c == _targetCol && r == _targetRow,
                        ));
                      }
                    }
                    // Ordenar de más lejos a más cerca para que la portada iluminada quede encima
                    cells.sort((a, b) => b.dist.compareTo(a.dist));

                    return Stack(
                      clipBehavior: Clip.none,
                      children: cells.map((cell) {
                        final int idx = cell.r * _cols + cell.c;
                        final String imgUrl = cell.isTarget
                            ? top.artworkUrl
                            : pool[idx % pool.length];

                        // Curva de lupa radial: máximo brillo y tamaño bajo el foco
                        final double focus =
                            math.exp(-(cell.dist * cell.dist) / 1.55);
                        double tileScale = 0.72 + focus * 0.76;
                        double tileOpacity = (0.12 + focus * 0.88).clamp(0.12, 1.0);

                        double cx = padX + (cell.c + 0.5) * cellW;
                        double cy = padTop + (cell.r + 0.5) * cellH;

                        if (zoomT > 0.0) {
                          if (cell.isTarget) {
                            // La canción #1 se acerca dramáticamente al centro
                            tileScale = tileScale + zoomT * 2.65;
                            tileOpacity = 1.0;
                            cx = cx + ((box.maxWidth * 0.5) - cx) * zoomT;
                            cy = cy + ((box.maxHeight * 0.45) - cy) * zoomT;
                          } else {
                            // Las demás portadas se apartan y desvanecen
                            final Offset dir = Offset(
                              cx - box.maxWidth * 0.5,
                              cy - box.maxHeight * 0.45,
                            );
                            cx += dir.dx * zoomT * 0.75;
                            cy += dir.dy * zoomT * 0.75;
                            tileOpacity *= (1.0 - zoomT);
                          }
                        }

                        final double renderedSize = baseTile * tileScale;

                        return Positioned(
                          left: cx - renderedSize / 2,
                          top: cy - renderedSize / 2,
                          width: renderedSize,
                          height: renderedSize,
                          child: Opacity(
                            opacity: tileOpacity.clamp(0.0, 1.0),
                            child: Container(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(
                                  focus > 0.65 ? 8 : 5,
                                ),
                                boxShadow: focus > 0.55
                                    ? <BoxShadow>[
                                        BoxShadow(
                                          color: Colors.black
                                              .withValues(alpha: 0.70),
                                          blurRadius: 18 * focus,
                                          spreadRadius: 1,
                                        ),
                                      ]
                                    : null,
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(
                                  focus > 0.65 ? 8 : 5,
                                ),
                                child: _WrappedSquareArt(url: imgUrl),
                              ),
                            ),
                          ),
                        );
                      }).toList(growable: false),
                    );
                  },
                ),
              ),

            // Superposición editorial sobre el video corto (estilo segundo 055.2s)
            if (videoFadeT > 0.25)
              Positioned(
                left: 26,
                right: 26,
                bottom: 112,
                child: Opacity(
                  opacity: ((videoFadeT - 0.25) / 0.75).clamp(0.0, 1.0),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.48),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: DajovColors.cyanBright.withValues(alpha: 0.5),
                          ),
                        ),
                        child: Text(
                          'N.º 1 • TU CANCIÓN MÁS ESCUCHADA',
                          style: TextStyle(
                            color: DajovColors.cyanBright,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1.2,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        top.title,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 28,
                          fontWeight: FontWeight.w900,
                          height: 1.08,
                          shadows: <Shadow>[
                            Shadow(color: Colors.black87, blurRadius: 18),
                          ],
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        top.artist,
                        style: TextStyle(
                          color: DajovColors.cyanBright,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          shadows: const <Shadow>[
                            Shadow(color: Colors.black87, blurRadius: 12),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'La reprodujiste ${top.playCount} veces (${top.totalMinutes} min). La canción perfecta para tu año.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.88),
                          fontSize: 12.5,
                          height: 1.35,
                          shadows: const <Shadow>[
                            Shadow(color: Colors.black87, blurRadius: 12),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _WrappedLiveVideoSurface extends StatelessWidget {
  const _WrappedLiveVideoSurface({required this.controller});
  final VideoController controller;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: ValueListenableBuilder<int?>(
        valueListenable: controller.id,
        builder: (BuildContext context, int? textureId, _) {
          if (textureId == null) return const SizedBox.shrink();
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
                    filterQuality: FilterQuality.medium,
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

// ============================================================================
// CAPÍTULO 5: TUS TOP CANCIONES (Lista editorial 1..5)
// ============================================================================
class _Chapter5TopSongsList extends StatelessWidget {
  const _Chapter5TopSongsList({
    required this.stats,
    required this.onSelectSong,
  });

  final ListeningStats stats;
  final ValueChanged<int> onSelectSong;

  @override
  Widget build(BuildContext context) {
    final List<WrappedTrackStat> items = stats.topTracks.take(5).toList();
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 90, 24, 90),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            'Tus top canciones',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: DajovColors.cyanBright,
              fontSize: 14.5,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 22),
          ...List<Widget>.generate(items.length, (int i) {
            final WrappedTrackStat t = items[i];
            return TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 0.0, end: 1.0),
              duration: Duration(milliseconds: 360 + i * 100),
              curve: Curves.easeOutCubic,
              builder: (BuildContext context, double v, Widget? child) {
                return Opacity(
                  opacity: v,
                  child: Transform.translate(
                    offset: Offset(22 * (1 - v), 0),
                    child: child,
                  ),
                );
              },
              child: Padding(
                padding: const EdgeInsets.only(bottom: 13),
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => onSelectSong(i),
                  child: Row(
                    children: <Widget>[
                      SizedBox(
                        width: 22,
                        child: Text(
                          '${i + 1}',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.78),
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: SizedBox(
                          width: 54,
                          height: 54,
                          child: _WrappedSquareArt(url: t.artworkUrl),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              t.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: DajovColors.cyanBright,
                                fontSize: 15.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              t.artist,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.70),
                                fontSize: 12.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        '${t.playCount}×',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.62),
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }
}

// ============================================================================
// CAPÍTULO 6: ÁLBUMES EN PILA VINILO «2026»
// ============================================================================
class _Chapter6AlbumsStack extends StatefulWidget {
  const _Chapter6AlbumsStack({required this.stats});
  final ListeningStats stats;

  @override
  State<_Chapter6AlbumsStack> createState() => _Chapter6AlbumsStackState();
}

class _Chapter6AlbumsStackState extends State<_Chapter6AlbumsStack> {
  bool _revealed = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(const Duration(milliseconds: 1500), () {
      if (mounted) setState(() => _revealed = true);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final List<WrappedAlbumStat> albums = widget.stats.topAlbums;
    final WrappedAlbumStat? topAlbum = albums.isNotEmpty ? albums.first : null;

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            SizedBox(
              width: 224,
              height: 224,
              child: Stack(
                alignment: Alignment.center,
                children: <Widget>[
                  Transform.translate(
                    offset: const Offset(8, -10),
                    child: Transform.rotate(
                      angle: 0.04,
                      child: Container(
                        width: 204,
                        height: 204,
                        decoration: BoxDecoration(
                          color: DajovColors.cyanDeep.withValues(alpha: 0.55),
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                  ),
                  Transform.translate(
                    offset: const Offset(-6, -5),
                    child: Transform.rotate(
                      angle: -0.03,
                      child: Container(
                        width: 206,
                        height: 206,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                  ),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 620),
                    child: !_revealed || topAlbum == null
                        ? Container(
                            key: const ValueKey<String>('sleeve2026'),
                            width: 210,
                            height: 210,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(8),
                              gradient: RadialGradient(
                                colors: <Color>[
                                  const Color(0xFF14141D),
                                  DajovColors.cyan.withValues(alpha: 0.42),
                                  const Color(0xFF0C0C12),
                                ],
                              ),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.24),
                              ),
                            ),
                            alignment: Alignment.center,
                            child: Container(
                              width: 96,
                              height: 96,
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                color: Color(0xFF0A0A0F),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                '${widget.stats.year}',
                                style: TextStyle(
                                  color: DajovColors.cyanBright,
                                  fontSize: 26,
                                  fontWeight: FontWeight.w900,
                                  fontStyle: FontStyle.italic,
                                ),
                              ),
                            ),
                          )
                        : Container(
                            key: const ValueKey<String>('topAlbumCover'),
                            width: 210,
                            height: 210,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(8),
                              boxShadow: <BoxShadow>[
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.65),
                                  blurRadius: 28,
                                  offset: const Offset(0, 14),
                                ),
                              ],
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: _WrappedSquareArt(
                                url: topAlbum.artworkUrl,
                              ),
                            ),
                          ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            if (!_revealed || topAlbum == null)
              Text(
                'Reprodujiste ${math.max(1, albums.length)} álbumes destacados',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: DajovColors.cyanBright,
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              )
            else ...<Widget>[
              Text(
                'Tu top álbum',
                style: TextStyle(
                  color: DajovColors.cyanBright,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                topAlbum.title,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 23,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                topAlbum.artist,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.78),
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Lo escuchaste durante ${math.max(1, topAlbum.totalMinutes)} minutos.',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.66),
                  fontSize: 12.5,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ============================================================================
// CAPÍTULO 7: SOBRE METÁLICO SELLADO ULTRARREALISTA (DESLIZA PARA RASGAR)
//             + MAZO DE TARJETAS COLECCIONABLES 3D «TU ARTISTA TOP»
// ============================================================================
class _Chapter7HolographicArtistPack extends StatefulWidget {
  const _Chapter7HolographicArtistPack({
    required this.stats,
    required this.shimmerAnimation,
    required this.onPauseAutoAdvance,
  });

  final ListeningStats stats;
  final Animation<double> shimmerAnimation;
  final VoidCallback onPauseAutoAdvance;

  @override
  State<_Chapter7HolographicArtistPack> createState() =>
      _Chapter7HolographicArtistPackState();
}

class _Chapter7HolographicArtistPackState
    extends State<_Chapter7HolographicArtistPack>
    with SingleTickerProviderStateMixin {
  bool _packOpened = false;
  bool _isFinishingRip = false;
  double _tearProgress = 0.0; // 0.0 = totalmente sellado, 1.0 = rasgado completo
  int _activeCardPage = 0;

  late final PageController _deckController;
  late final AnimationController _ripFinishController;

  static const double _packWidth = 264.0;
  static const double _packHeight = 368.0;
  static const double _tearSeamY = 58.0;

  @override
  void initState() {
    super.initState();
    _deckController = PageController(viewportFraction: 0.84);
    _ripFinishController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    )..addStatusListener((AnimationStatus status) {
        if (status == AnimationStatus.completed && mounted) {
          setState(() => _packOpened = true);
        }
      });
  }

  @override
  void dispose() {
    _ripFinishController.dispose();
    _deckController.dispose();
    super.dispose();
  }

  void _handleTearDragUpdate(DragUpdateDetails details) {
    if (_isFinishingRip || _packOpened) return;
    widget.onPauseAutoAdvance();
    final double delta = details.delta.dx / (_packWidth * 0.88);
    setState(() {
      _tearProgress = (_tearProgress + delta).clamp(0.0, 1.0);
    });
    if (_tearProgress >= 0.86) {
      _completeRipAnimation();
    }
  }

  void _handleTearDragEnd(DragEndDetails details) {
    if (_isFinishingRip || _packOpened) return;
    final double vx = details.velocity.pixelsPerSecond.dx;
    if (_tearProgress >= 0.64 || (vx > 520 && _tearProgress >= 0.28)) {
      _completeRipAnimation();
    }
  }

  void _completeRipAnimation() {
    if (_isFinishingRip) return;
    setState(() {
      _isFinishingRip = true;
      _tearProgress = 1.0;
    });
    unawaited(_ripFinishController.forward(from: 0));
  }

  @override
  Widget build(BuildContext context) {
    final List<WrappedArtistStat> artists =
        widget.stats.topArtists.take(5).toList();
    if (artists.isEmpty) {
      return const Center(
        child: Text(
          'Escucha música para desbloquear tus tarjetas de artista',
          style: TextStyle(color: Colors.white),
        ),
      );
    }

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 560),
      switchInCurve: Curves.easeOutBack,
      child: !_packOpened
          ? _buildSealedInteractivePack(artists)
          : _buildOpenedCardsDeck(artists),
    );
  }

  Widget _buildSealedInteractivePack(List<WrappedArtistStat> artists) {
    return Center(
      key: const ValueKey<String>('sealedRealisticPack'),
      child: AnimatedBuilder(
        animation: Listenable.merge(<Listenable>[
          widget.shimmerAnimation,
          _ripFinishController,
        ]),
        builder: (BuildContext context, Widget? _) {
          final double finishT =
              Curves.easeOutCubic.transform(_ripFinishController.value);
          final double shimmer = widget.shimmerAnimation.value;
          final double peekCardRise =
              ((_tearProgress - 0.35) / 0.65).clamp(0.0, 1.0) * 26.0 +
                  finishT * 95.0;

          return Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                'Escuchaste a ${widget.stats.uniqueArtistsCount} artistas',
                style: TextStyle(
                  color: DajovColors.cyanBright,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 18),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onHorizontalDragUpdate: _handleTearDragUpdate,
                onHorizontalDragEnd: _handleTearDragEnd,
                child: SizedBox(
                  width: _packWidth + 32,
                  height: _packHeight + 48,
                  child: Stack(
                    alignment: Alignment.center,
                    clipBehavior: Clip.none,
                    children: <Widget>[
                      // Resplandor ambiental holográfico detrás del sobre que crece al rasgarse
                      Container(
                        width: _packWidth * (0.92 + _tearProgress * 0.22),
                        height: _packHeight * 0.88,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(28),
                          boxShadow: <BoxShadow>[
                            BoxShadow(
                              color: DajovColors.cyan.withValues(
                                alpha: 0.22 + _tearProgress * 0.38,
                              ),
                              blurRadius: 48 + _tearProgress * 28,
                              spreadRadius: 2 + _tearProgress * 8,
                            ),
                          ],
                        ),
                      ),

                      // Asomo de la tarjeta #1 saliendo desde el interior a medida que se abre
                      if (_tearProgress > 0.28 || _isFinishingRip)
                        Positioned(
                          top: 44 - peekCardRise,
                          child: Opacity(
                            opacity: ((_tearProgress - 0.28) / 0.45)
                                .clamp(0.0, 1.0),
                            child: Container(
                              width: _packWidth - 26,
                              height: 130,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(18),
                                gradient: LinearGradient(
                                  colors: <Color>[
                                    const Color(0xFF14141F),
                                    DajovColors.cyan.withValues(alpha: 0.55),
                                    const Color(0xFF1B1B28),
                                  ],
                                ),
                                border: Border.all(
                                  color: DajovColors.cyanBright,
                                  width: 1.4,
                                ),
                              ),
                              padding: const EdgeInsets.only(top: 12),
                              alignment: Alignment.topCenter,
                              child: Text(
                                '★  ${artists.first.artist.toUpperCase()}  ★',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 1.4,
                                ),
                              ),
                            ),
                          ),
                        ),

                      // Cuerpo principal + tapa sellada/rasgable del sobre metálico realista
                      Transform.translate(
                        offset: Offset(0, finishT * 42),
                        child: Opacity(
                          opacity: (1.0 - finishT * 0.85).clamp(0.0, 1.0),
                          child: SizedBox(
                            width: _packWidth,
                            height: _packHeight,
                            child: CustomPaint(
                              painter: _RealisticSealedFoilPackPainter(
                                shimmer: shimmer,
                                tearProgress: _tearProgress,
                                finishFlyAway: finishT,
                                seamY: _tearSeamY,
                                accent: DajovColors.cyan,
                                accentBright: DajovColors.cyanBright,
                                year: widget.stats.year,
                                artistCount: artists.length,
                              ),
                            ),
                          ),
                        ),
                      ),

                      // Indicador interactivo deslizante justo sobre la línea de rasgado
                      if (!_isFinishingRip)
                        Positioned(
                          top: 24 + _tearSeamY - 19,
                          left: 16 +
                              (_tearProgress * (_packWidth - 42))
                                  .clamp(0.0, _packWidth - 42),
                          child: _TearSliderThumb(
                            progress: _tearProgress,
                            pulse: shimmer,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              AnimatedOpacity(
                opacity: _isFinishingRip ? 0.0 : 1.0,
                duration: const Duration(milliseconds: 220),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(
                      Icons.swipe_right_rounded,
                      size: 16,
                      color: DajovColors.cyanBright,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      _tearProgress < 0.08
                          ? 'Desliza tu dedo por la línea para rasgar el sobre'
                          : 'Sigue deslizando... ${(_tearProgress * 100).round()}%',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.86),
                        fontSize: 12.2,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildOpenedCardsDeck(List<WrappedArtistStat> artists) {
    return Padding(
      key: const ValueKey<String>('openedDeck'),
      padding: const EdgeInsets.only(top: 78, bottom: 84),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Text(
            _activeCardPage == 0
                ? 'Tu top artista • N.º 1'
                : 'N.º ${_activeCardPage + 1}',
            style: TextStyle(
              color: DajovColors.cyanBright,
              fontSize: 15,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 396,
            child: PageView.builder(
              controller: _deckController,
              physics: const BouncingScrollPhysics(),
              itemCount: artists.length,
              onPageChanged: (int idx) {
                widget.onPauseAutoAdvance();
                setState(() => _activeCardPage = idx);
              },
              itemBuilder: (BuildContext context, int index) {
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: _FlippableHolographicArtistCard(
                    artist: artists[index],
                    rank: index + 1,
                    year: widget.stats.year,
                    dominantTime:
                        widget.stats.dominantTimeLabel.split(' ').first,
                    onInteracted: widget.onPauseAutoAdvance,
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List<Widget>.generate(artists.length, (int i) {
              final bool active = i == _activeCardPage;
              return AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                width: active ? 16 : 6,
                height: 6,
                margin: const EdgeInsets.symmetric(horizontal: 3),
                decoration: BoxDecoration(
                  color: active
                      ? Colors.white
                      : Colors.white.withValues(alpha: 0.30),
                  borderRadius: BorderRadius.circular(4),
                ),
              );
            }),
          ),
          const SizedBox(height: 8),
          Text(
            'Toca la tarjeta para dar vuelta • Desliza para ver el resto',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.72),
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _TearSliderThumb extends StatelessWidget {
  const _TearSliderThumb({
    required this.progress,
    required this.pulse,
  });

  final double progress;
  final double pulse;

  @override
  Widget build(BuildContext context) {
    final double nudge =
        progress < 0.05 ? math.sin(pulse * math.pi * 6) * 4.0 : 0.0;
    return Transform.translate(
      offset: Offset(nudge, 0),
      child: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: const Color(0xFF0A0A0F),
          border: Border.all(color: DajovColors.cyanBright, width: 2.0),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: DajovColors.cyan.withValues(alpha: 0.72),
              blurRadius: 16,
              spreadRadius: 1,
            ),
          ],
        ),
        alignment: Alignment.center,
        child: Icon(
          Icons.double_arrow_rounded,
          color: DajovColors.cyanBright,
          size: 19,
        ),
      ),
    );
  }
}

/// Pinta un sobre metalizado holográfico 3D realista sellado con bordes
/// termosellados (crimps), brillos especulares de aluminio y tira superior
/// que se rasga y enrosca progresivamente conforme el usuario desliza el dedo.
class _RealisticSealedFoilPackPainter extends CustomPainter {
  const _RealisticSealedFoilPackPainter({
    required this.shimmer,
    required this.tearProgress,
    required this.finishFlyAway,
    required this.seamY,
    required this.accent,
    required this.accentBright,
    required this.year,
    required this.artistCount,
  });

  final double shimmer;
  final double tearProgress;
  final double finishFlyAway;
  final double seamY;
  final Color accent;
  final Color accentBright;
  final int year;
  final int artistCount;

  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;
    final double tearX = (tearProgress * w).clamp(0.0, w);

    final Shader foilShader = LinearGradient(
      begin: Alignment(-1.4 + shimmer * 1.4, -1.0),
      end: Alignment(1.0 + shimmer * 0.6, 1.2),
      colors: <Color>[
        const Color(0xFFE7ECF2),
        Color.lerp(const Color(0xFFD6EEF8), accentBright, 0.30)!,
        const Color(0xFFFDFDFF),
        const Color(0xFFF5DDF0),
        const Color(0xFFD0F3E8),
        const Color(0xFFC8D3E2),
      ],
      stops: const <double>[0.0, 0.22, 0.44, 0.64, 0.82, 1.0],
    ).createShader(Offset.zero & size);

    // 1. Interior oscuro brillante visible a través de la abertura rasgada
    if (tearProgress > 0.02) {
      final Rect slitRect = Rect.fromLTWH(2, seamY - 5, tearX.clamp(0, w - 4), 12);
      canvas.drawRRect(
        RRect.fromRectAndRadius(slitRect, const Radius.circular(4)),
        Paint()..color = const Color(0xFF0A0A12),
      );
      canvas.drawLine(
        Offset(4, seamY),
        Offset(tearX.clamp(4, w - 4), seamY),
        Paint()
          ..color = accentBright.withValues(alpha: 0.92)
          ..strokeWidth = 3.2
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
      );
    }

    // 2. Cuerpo inferior del sobre (debajo de la línea de rasgado)
    final Path bodyPath = Path()..moveTo(0, seamY);
    // Borde superior ligeramente dentado en la zona ya rasgada
    if (tearX > 4) {
      for (double x = 0; x <= tearX; x += 8) {
        final double jag = ((x ~/ 8).isEven ? -1.8 : 1.6);
        bodyPath.lineTo(math.min(x, tearX), seamY + jag);
      }
    }
    bodyPath
      ..lineTo(w, seamY)
      ..lineTo(w, h - 6)
      ..quadraticBezierTo(w, h, w - 6, h)
      ..lineTo(6, h)
      ..quadraticBezierTo(0, h, 0, h - 6)
      ..close();

    // Sombra física del sobre
    canvas.drawShadow(bodyPath, Colors.black, 18, true);
    canvas.drawPath(bodyPath, Paint()..shader = foilShader);

    // Sombreado 3D acolchado (pillow shading) para dar volumen de bolsa llena
    canvas.save();
    canvas.clipPath(bodyPath);
    canvas.drawRect(
      Rect.fromLTWH(0, seamY, w, h - seamY),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: <Color>[
            Colors.black.withValues(alpha: 0.24),
            Colors.white.withValues(alpha: 0.22),
            Colors.transparent,
            Colors.white.withValues(alpha: 0.16),
            Colors.black.withValues(alpha: 0.26),
          ],
          stops: const <double>[0.0, 0.12, 0.50, 0.88, 1.0],
        ).createShader(Rect.fromLTWH(0, seamY, w, h - seamY)),
    );

    // Destello especular diagonal que se mueve como aluminio real
    final double sheenX = -w * 0.4 + shimmer * w * 1.8;
    final Path sheenPath = Path()
      ..moveTo(sheenX, seamY)
      ..lineTo(sheenX + 52, seamY)
      ..lineTo(sheenX - 28, h)
      ..lineTo(sheenX - 80, h)
      ..close();
    canvas.drawPath(
      sheenPath,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.32)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
    );

    // Borde inferior termosellado (estrías metálicas verticales)
    _drawCrimpedEdge(canvas, Rect.fromLTWH(0, h - 20, w, 20));

    // Tipografía estampada en tinta negra profunda sobre el aluminio
    _drawPackTypography(canvas, size);
    canvas.restore();

    // 3. Tapa superior sellada (unida al cuerpo de tearX..w, y despegándose/curvándose de 0..tearX)
    canvas.save();
    if (finishFlyAway > 0.0) {
      canvas.translate(finishFlyAway * 55, -finishFlyAway * 130);
      canvas.rotate(-finishFlyAway * 0.24);
    } else if (tearProgress > 0.01) {
      // Pivote en el punto exacto de rasgado (tearX, seamY) para que se levante progresivamente
      final double peelAngle = -0.06 - (tearProgress * 0.24);
      final double liftY = -tearProgress * 22.0;
      canvas.translate(tearX, seamY + liftY);
      canvas.rotate(peelAngle);
      canvas.translate(-tearX, -seamY);
    }

    final Path topCapPath = Path()
      ..moveTo(6, 0)
      ..lineTo(w - 6, 0)
      ..quadraticBezierTo(w, 0, w, 6)
      ..lineTo(w, seamY);
    if (tearX > 4) {
      topCapPath.lineTo(tearX, seamY);
      for (double x = tearX; x >= 0; x -= 8) {
        final double jag = ((x ~/ 8).isEven ? -2.2 : 1.5);
        topCapPath.lineTo(math.max(0, x), seamY + jag);
      }
    } else {
      topCapPath.lineTo(0, seamY);
    }
    topCapPath
      ..lineTo(0, 6)
      ..quadraticBezierTo(0, 0, 6, 0)
      ..close();

    canvas.drawPath(topCapPath, Paint()..shader = foilShader);
    canvas.save();
    canvas.clipPath(topCapPath);
    // Sombreado lateral de la tapa
    canvas.drawRect(
      Rect.fromLTWH(0, 0, w, seamY),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: <Color>[
            Colors.black.withValues(alpha: 0.20),
            Colors.white.withValues(alpha: 0.20),
            Colors.transparent,
            Colors.black.withValues(alpha: 0.22),
          ],
          stops: const <double>[0.0, 0.14, 0.55, 1.0],
        ).createShader(Rect.fromLTWH(0, 0, w, seamY)),
    );
    // Estrías termoselladas en el borde superior
    _drawCrimpedEdge(canvas, Rect.fromLTWH(0, 0, w, 20));
    canvas.restore();

    // Sello «EDICIÓN COLECCIONABLE» en la solapa superior
    final TextPainter capTp = TextPainter(
      text: TextSpan(
        text: 'DAJOV • EDICIÓN SELLADA $year',
        style: const TextStyle(
          color: Color(0xB3101018),
          fontSize: 9.2,
          fontWeight: FontWeight.w900,
          letterSpacing: 1.5,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    capTp.paint(canvas, Offset((w - capTp.width) / 2, 29));
    canvas.restore();

    // 4. Línea perforada de rasgado en la parte aún sellada (tearX -> w) + muesca lateral
    if (tearX < w - 8 && finishFlyAway == 0.0) {
      final Paint dashPaint = Paint()
        ..color = const Color(0xCC12121A)
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round;
      for (double x = math.max(10, tearX + 6); x < w - 8; x += 10) {
        canvas.drawLine(Offset(x, seamY), Offset(math.min(x + 5, w - 8), seamY), dashPaint);
      }
      // Muesca triangular de apertura en el borde derecho
      final Path notchRight = Path()
        ..moveTo(w, seamY - 5)
        ..lineTo(w - 7, seamY)
        ..lineTo(w, seamY + 5)
        ..close();
      canvas.drawPath(notchRight, Paint()..color = const Color(0xFF0A0A0E));
    }

    // Contorno metálico fino del sobre
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(0, seamY, w, h - seamY),
        const Radius.circular(6),
      ),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0
        ..color = Colors.white.withValues(alpha: 0.55),
    );
  }

  void _drawCrimpedEdge(Canvas canvas, Rect rect) {
    canvas.drawRect(
      rect,
      Paint()..color = Colors.black.withValues(alpha: 0.08),
    );
    final Paint ridgeLight = Paint()
      ..color = Colors.white.withValues(alpha: 0.36)
      ..strokeWidth = 1.2;
    final Paint ridgeDark = Paint()
      ..color = Colors.black.withValues(alpha: 0.18)
      ..strokeWidth = 1.2;
    for (double x = 4; x < rect.width; x += 6) {
      canvas.drawLine(
        Offset(x, rect.top),
        Offset(x, rect.bottom),
        ridgeDark,
      );
      canvas.drawLine(
        Offset(x + 1.5, rect.top),
        Offset(x + 1.5, rect.bottom),
        ridgeLight,
      );
    }
    canvas.drawLine(
      Offset(0, rect.top == 0 ? rect.bottom : rect.top),
      Offset(rect.width, rect.top == 0 ? rect.bottom : rect.top),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.20)
        ..strokeWidth = 1.0,
    );
  }

  void _drawPackTypography(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;

    // Título gigante «Tu / artista / top»
    final TextPainter titleTp = TextPainter(
      text: const TextSpan(
        text: 'Tu\nartista\ntop',
        style: TextStyle(
          color: Color(0xFF0A0A10),
          fontSize: 44,
          fontWeight: FontWeight.w900,
          height: 0.94,
          letterSpacing: -1.8,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: w - 64);
    titleTp.paint(canvas, Offset(20, seamY + 26));

    // Etiqueta vertical «WRAPPED 2026» a la derecha
    canvas.save();
    canvas.translate(w - 22, seamY + 26);
    canvas.rotate(math.pi / 2);
    final TextPainter sideTp = TextPainter(
      text: TextSpan(
        text: 'WRAPPED$year',
        style: const TextStyle(
          color: Color(0xFF0A0A10),
          fontSize: 19,
          fontWeight: FontWeight.w900,
          letterSpacing: 1.5,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    sideTp.paint(canvas, Offset.zero);
    canvas.restore();

    // Franja inferior de información + micro código de barras
    final TextPainter footTp = TextPainter(
      text: TextSpan(
        text: 'SOBRE DE TARJETAS   N.º 1–$artistCount',
        style: const TextStyle(
          color: Color(0xDD12121A),
          fontSize: 10.2,
          fontWeight: FontWeight.w900,
          letterSpacing: 0.8,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    footTp.paint(canvas, Offset(20, h - 52));

    // Mini código de barras decorativo
    final Paint barPaint = Paint()..color = const Color(0xAA12121A);
    double bx = 20;
    const List<double> widths = <double>[2, 1, 3, 1, 2, 2, 1, 3, 1, 2, 1, 2, 3, 1];
    for (int i = 0; i < widths.length; i++) {
      canvas.drawRect(Rect.fromLTWH(bx, h - 36, widths[i], 10), barPaint);
      bx += widths[i] + 2.2;
    }
  }

  @override
  bool shouldRepaint(covariant _RealisticSealedFoilPackPainter oldDelegate) {
    return oldDelegate.shimmer != shimmer ||
        oldDelegate.tearProgress != tearProgress ||
        oldDelegate.finishFlyAway != finishFlyAway ||
        oldDelegate.accent != accent;
  }
}

class _FlippableHolographicArtistCard extends StatefulWidget {
  const _FlippableHolographicArtistCard({
    required this.artist,
    required this.rank,
    required this.year,
    required this.dominantTime,
    required this.onInteracted,
  });

  final WrappedArtistStat artist;
  final int rank;
  final int year;
  final String dominantTime;
  final VoidCallback onInteracted;

  @override
  State<_FlippableHolographicArtistCard> createState() =>
      _FlippableHolographicArtistCardState();
}

class _FlippableHolographicArtistCardState
    extends State<_FlippableHolographicArtistCard> {
  bool _isBack = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        widget.onInteracted();
        setState(() => _isBack = !_isBack);
      },
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0.0, end: _isBack ? math.pi : 0.0),
        duration: const Duration(milliseconds: 520),
        curve: Curves.easeInOutCubic,
        builder: (BuildContext context, double angle, Widget? _) {
          final bool showBack = angle > (math.pi / 2);
          final Matrix4 transform = Matrix4.identity()
            ..setEntry(3, 2, 0.0011)
            ..rotateY(angle);
          return Transform(
            alignment: Alignment.center,
            transform: transform,
            child: showBack
                ? Transform(
                    alignment: Alignment.center,
                    transform: Matrix4.identity()..rotateY(math.pi),
                    child: _buildBackSide(),
                  )
                : _buildFrontSide(),
          );
        },
      ),
    );
  }

  Widget _buildHoloStrip({required bool leftSide}) {
    return Container(
      width: 38,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.horizontal(
          left: leftSide ? const Radius.circular(24) : Radius.zero,
          right: leftSide ? Radius.zero : const Radius.circular(24),
        ),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            DajovColors.cyanBright,
            const Color(0xFFB5B8FF),
            const Color(0xFFFFD88A),
          ],
        ),
      ),
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          RotatedBox(
            quarterTurns: 1,
            child: Text(
              'WRAPPED${widget.year}',
              style: const TextStyle(
                color: Color(0xFF0A0A0E),
                fontSize: 13.5,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.8,
              ),
            ),
          ),
          RotatedBox(
            quarterTurns: 1,
            child: Text(
              'TOP ARTISTA N.º ${widget.rank}',
              style: const TextStyle(
                color: Color(0xFF1A1A24),
                fontSize: 9,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.0,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFrontSide() {
    final String fanTopPercent = widget.rank == 1
        ? '1%'
        : (widget.rank == 2 ? '3%' : '${widget.rank * 2}%');

    return Stack(
      clipBehavior: Clip.none,
      children: <Widget>[
        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(26),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: <Color>[
                const Color(0xFF15151D),
                Color.lerp(const Color(0xFF12121A), DajovColors.cyanDeep, 0.35)!,
                const Color(0xFF0C0C12),
              ],
            ),
            border: Border.all(
              color: widget.rank == 1
                  ? DajovColors.cyanBright.withValues(alpha: 0.72)
                  : Colors.white.withValues(alpha: 0.22),
              width: 1.4,
            ),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: DajovColors.cyan.withValues(
                  alpha: widget.rank == 1 ? 0.32 : 0.14,
                ),
                blurRadius: 28,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 22, 16, 18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Center(
                        child: Container(
                          width: 148,
                          height: 148,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.35),
                              width: 2,
                            ),
                          ),
                          child: ClipOval(
                            child: _WrappedSquareArt(
                              url: widget.artist.artworkUrl,
                            ),
                          ),
                        ),
                      ),
                      const Spacer(),
                      Text(
                        widget.artist.artist,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 28,
                          fontWeight: FontWeight.w900,
                          height: 1.05,
                          letterSpacing: -0.6,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        height: 1,
                        color: Colors.white.withValues(alpha: 0.18),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: _CardStatCell(
                              label: 'TOP OYENTES',
                              value: fanTopPercent,
                            ),
                          ),
                          Expanded(
                            child: _CardStatCell(
                              label: 'MINUTOS',
                              value: '${math.max(1, widget.artist.totalMinutes)}',
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              _buildHoloStrip(leftSide: false),
            ],
          ),
        ),
        if (widget.rank == 1) ...<Widget>[
          Positioned(
            top: -8,
            right: 42,
            child: Icon(
              Icons.auto_awesome_rounded,
              color: DajovColors.cyanBright,
              size: 26,
            ),
          ),
          Positioned(
            bottom: 66,
            left: -6,
            child: Icon(
              Icons.auto_awesome_rounded,
              color: DajovColors.cyanBright,
              size: 22,
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildBackSide() {
    final int score = (1000 - (widget.rank - 1) * 95).clamp(600, 995);
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        color: const Color(0xFF101017),
        border: Border.all(
          color: DajovColors.cyanBright.withValues(alpha: 0.55),
          width: 1.4,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _buildHoloStrip(leftSide: true),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 24, 18, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    widget.artist.artist,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 25,
                      fontWeight: FontWeight.w900,
                      height: 1.08,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    height: 1,
                    color: Colors.white.withValues(alpha: 0.16),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: _CardStatCell(
                          label: 'HORARIO FAVORITO',
                          value: widget.dominantTime,
                        ),
                      ),
                      Expanded(
                        child: _CardStatCell(
                          label: 'REPRODUCCIONES',
                          value: '${widget.artist.playCount}',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: _CardStatCell(
                          label: 'MINUTOS TOTALES',
                          value: '${math.max(1, widget.artist.totalMinutes)}',
                        ),
                      ),
                      Expanded(
                        child: _CardStatCell(
                          label: 'NIVEL AFINIDAD',
                          value: '$score/1000',
                        ),
                      ),
                    ],
                  ),
                  const Spacer(),
                  if (widget.artist.topSongTitle.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.06),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: <Widget>[
                          ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: SizedBox(
                              width: 38,
                              height: 38,
                              child: _WrappedSquareArt(
                                url: widget.artist.artworkUrl,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  'TOP CANCIÓN',
                                  style: TextStyle(
                                    color: DajovColors.cyanBright,
                                    fontSize: 9,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.8,
                                  ),
                                ),
                                Text(
                                  widget.artist.topSongTitle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w800,
                                  ),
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
          ),
        ],
      ),
    );
  }
}

class _CardStatCell extends StatelessWidget {
  const _CardStatCell({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.54),
            fontSize: 8.8,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.6,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.w900,
          ),
        ),
      ],
    );
  }
}

// ============================================================================
// CAPÍTULO 8: GRAN FINAL («Uf, qué año»)
// ============================================================================
class _Chapter8Finale extends StatelessWidget {
  const _Chapter8Finale({
    required this.stats,
    required this.firstName,
    required this.onPlayMix,
  });

  final ListeningStats stats;
  final String firstName;
  final VoidCallback onPlayMix;

  @override
  Widget build(BuildContext context) {
    final WrappedTrackStat? topTrack =
        stats.topTracks.isNotEmpty ? stats.topTracks.first : null;
    final WrappedArtistStat? topArtist =
        stats.topArtists.isNotEmpty ? stats.topArtists.first : null;

    return Center(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(26, 86, 26, 92),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              'Uf, qué año',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: DajovColors.cyanBright,
                fontSize: 32,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Ahora disfruta de tus logros, $firstName.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.80),
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 24),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.58),
                borderRadius: BorderRadius.circular(22),
                border: Border.all(
                  color: DajovColors.cyan.withValues(alpha: 0.52),
                  width: 1.2,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Text(
                        'DAJOV WRAPPED ${stats.year}',
                        style: TextStyle(
                          color: DajovColors.cyanBright,
                          fontSize: 11,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.6,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        '${stats.totalMinutes} min',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  if (topTrack != null)
                    Row(
                      children: <Widget>[
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: SizedBox(
                            width: 56,
                            height: 56,
                            child: _WrappedSquareArt(url: topTrack.artworkUrl),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                'Canción #1: ${topTrack.title}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Artista #1: ${topArtist?.artist ?? topTrack.artist}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.72),
                                  fontSize: 12.5,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Estado sonoro: ${stats.listenerArchetype}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: DajovColors.cyanBright,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: DajovColors.cyan,
                foregroundColor: const Color(0xFF09090D),
                padding: const EdgeInsets.symmetric(
                  horizontal: 22,
                  vertical: 13,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                ),
              ),
              onPressed: onPlayMix,
              icon: const Icon(Icons.play_arrow_rounded),
              label: const Text(
                'Escuchar tu Mix Wrapped',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WrappedSquareArt extends StatelessWidget {
  const _WrappedSquareArt({required this.url});
  final String url;

  @override
  Widget build(BuildContext context) {
    if (url.trim().isEmpty) {
      return DecoratedBox(
        decoration: BoxDecoration(gradient: DajovColors.cyanGlowGradient),
        child: const Center(
          child: Icon(Icons.music_note_rounded, color: Colors.black54),
        ),
      );
    }
    return CachedNetworkImage(
      imageUrl: url,
      fit: BoxFit.cover,
      errorWidget: (_, __, ___) => DecoratedBox(
        decoration: BoxDecoration(gradient: DajovColors.cyanGlowGradient),
        child: const Center(
          child: Icon(Icons.music_note_rounded, color: Colors.black54),
        ),
      ),
    );
  }
}
