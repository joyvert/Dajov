import 'dart:async';
import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:dajov/core/theme/dajov_colors.dart';
import 'package:dajov/features/player/domain/entities/dajov_track.dart';
import 'package:dajov/features/player/presentation/providers/player_ui_provider.dart';
import 'package:dajov/features/profile/presentation/providers/auth_profile_provider.dart';
import 'package:dajov/features/share_cards/data/services/share_card_exporter.dart';
import 'package:dajov/features/wrapped/domain/entities/listening_stats.dart';
import 'package:dajov/features/wrapped/presentation/providers/listening_stats_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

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

  static const List<int> _chapterSeconds = <int>[
    7, // 0: Intro ondas + globo
    8, // 1: Minutos escuchados
    9, // 2: Top géneros interactivos
    8, // 3: Química musical (corazón 3D iridiscente)
    7, // 4: Canción #1 matriz
    9, // 5: Lista Top 5 canciones
    8, // 6: Pila de álbumes 2026
    16, // 7: Sobre holográfico + tarjetas 3D de artistas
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
          // El capítulo 7 (sobre de tarjetas 3D) deja explorar sin saltar brusco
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
    _chapterTimer.forward(from: 0);
  }

  void _goToChapter(int index) {
    final int target = index.clamp(0, _chapterCount - 1);
    if (target == _currentChapter) return;
    setState(() => _currentChapter = target);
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

  void _playWrappedTrackAt(ListeningStats stats, int index) {
    final List<DajovTrack> queue = _buildTracksFromStats(stats);
    if (queue.isEmpty) return;
    final int safeIndex = index.clamp(0, queue.length - 1);
    unawaited(
      ref
          .read(playerUiProvider.notifier)
          .selectTrack(queue[safeIndex], queue: queue),
    );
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

    final Widget viewport = ClipRRect(
      borderRadius: BorderRadius.circular(isDesktop ? 28 : 0),
      child: RepaintBoundary(
        key: _storyCaptureKey,
        child: DecoratedBox(
          decoration: const BoxDecoration(color: Color(0xFF0A0A0D)),
          child: Stack(
            fit: StackFit.expand,
            children: <Widget>[
              // Fondo de ondas sonoras cromáticas iridiscentes estilo Spotify Wrapped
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

              // Recorrido vertical fluido por capítulos (deslizar arriba/abajo)
              PageView(
                controller: _verticalController,
                scrollDirection: Axis.vertical,
                physics: const BouncingScrollPhysics(),
                onPageChanged: (int page) {
                  setState(() => _currentChapter = page);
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
                  _Chapter4TopSongReveal(
                    stats: stats,
                    onPlayTop: () => _playWrappedTrackAt(stats, 0),
                  ),
                  _Chapter5TopSongsList(
                    stats: stats,
                    onSelectSong: (int idx) => _playWrappedTrackAt(stats, idx),
                  ),
                  _Chapter6AlbumsStack(stats: stats),
                  _Chapter7HolographicArtistPack(
                    stats: stats,
                    onPauseAutoAdvance: () => _chapterTimer.stop(),
                  ),
                  _Chapter8Finale(
                    stats: stats,
                    firstName: firstName,
                    onPlayMix: () => _playWrappedTrackAt(stats, 0),
                  ),
                ],
              ),

              // Barra superior (← | cápsula musical / logo | 🔊 + Demo/Real)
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
                                          Colors.black.withValues(alpha: 0.54),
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
                                        Colors.black.withValues(alpha: 0.48),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: DajovColors.cyan
                                          .withValues(alpha: 0.42),
                                    ),
                                  ),
                                  child: Text(
                                    _useDemo
                                        ? 'MUESTRA DEMO • ${ _currentChapter + 1 }/$_chapterCount'
                                        : 'WRAPPED ${stats.year} • ${ _currentChapter + 1 }/$_chapterCount',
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
                                          Colors.white.withValues(alpha: 0.82),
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
                        // Barra blanca minimalista inferior estilo Spotify Wrapped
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
      color: Colors.black.withValues(alpha: 0.50),
      shape: CircleBorder(
        side: BorderSide(color: Colors.white.withValues(alpha: 0.16)),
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
/// centro negro profundo, replicando la estética cromática del recorrido Wrapped.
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
    final Color prismB = _shiftHue(bright, 68, satBoost: 0.18); // lima/cian
    final Color prismC = _shiftHue(primary, -58, satBoost: 0.18); // violeta/coral

    if (chapter == 7) {
      // Fondo espacial violeta/estelar para el sobre y las tarjetas de artista top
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

    // Ondas concéntricas iridiscentes desde el borde superior e inferior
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

    // Viñeta negra central suave para que la tipografía siempre sea nítida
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

      // Tres capas ligeramente desplazadas (efecto prisma cromático)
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
// CAPÍTULO 0: INTRO («Prepárate, <Nombre>» -> Globo & Collage)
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
                      width: 176,
                      height: 176,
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
// CAPÍTULO 1: MINUTOS ESCUCHADOS («Escuchaste mucho este año» -> 16,881)
// ============================================================================
class _Chapter1Minutes extends StatefulWidget {
  const _Chapter1Minutes({required this.stats});
  final ListeningStats stats;

  @override
  State<_Chapter1Minutes> createState() => _Chapter1MinutesState();
}

class _Chapter1MinutesState extends State<_Chapter1Minutes> {
  bool _showCounter = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(const Duration(milliseconds: 1700), () {
      if (mounted) setState(() => _showCounter = true);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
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

  @override
  Widget build(BuildContext context) {
    final int targetMinutes = math.max(1, widget.stats.totalMinutes);
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28),
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 550),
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
              : Column(
                  key: const ValueKey<String>('counter'),
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      'Estupendo',
                      style: TextStyle(
                        color: DajovColors.cyanBright,
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 10),
                    TweenAnimationBuilder<int>(
                      tween: IntTween(begin: 0, end: targetMinutes),
                      duration: const Duration(milliseconds: 1600),
                      curve: Curves.easeOutQuart,
                      builder: (BuildContext context, int val, Widget? _) {
                        return FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            _formatThousands(val),
                            style: TextStyle(
                              color: DajovColors.cyanBright,
                              fontSize: 78,
                              fontWeight: FontWeight.w900,
                              letterSpacing: -2.5,
                              height: 1.0,
                              shadows: <Shadow>[
                                Shadow(
                                  color:
                                      DajovColors.cyan.withValues(alpha: 0.55),
                                  blurRadius: 28,
                                ),
                              ],
                            ),
                          ),
                        );
                      },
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
                    const SizedBox(height: 10),
                    Text(
                      'Sumaste ${widget.stats.totalPlays} reproducciones con ${widget.stats.uniqueArtistsCount} artistas distintos en Dajov HD.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.74),
                        fontSize: 12.8,
                        height: 1.38,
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
// CAPÍTULO 2: TUS TOP GÉNEROS (Lista interactiva estilo Spotify Wrapped)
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
    // Capas inferiores 3D metálicas extruidas (como la caja corazón del video 045.2s)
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
// CAPÍTULO 4: CANCIÓN N.º 1 SOBRE MATRIZ DE MOSAICOS (065.2s)
// ============================================================================
class _Chapter4TopSongReveal extends StatelessWidget {
  const _Chapter4TopSongReveal({
    required this.stats,
    required this.onPlayTop,
  });

  final ListeningStats stats;
  final VoidCallback onPlayTop;

  @override
  Widget build(BuildContext context) {
    final WrappedTrackStat? top =
        stats.topTracks.isNotEmpty ? stats.topTracks.first : null;
    if (top == null) return const SizedBox.shrink();

    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        // Matriz sutil de cuadritos en segundo plano (como el segundo 065.2s)
        IgnorePointer(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 110),
            child: GridView.builder(
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 5,
                mainAxisSpacing: 16,
                crossAxisSpacing: 16,
              ),
              itemCount: 30,
              itemBuilder: (BuildContext context, int i) {
                return DecoratedBox(
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(
                      alpha: (i % 3 == 0) ? 0.06 : 0.025,
                    ),
                    borderRadius: BorderRadius.circular(4),
                  ),
                );
              },
            ),
          ),
        ),
        Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  'N.º 1',
                  style: TextStyle(
                    color: DajovColors.cyanBright,
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.5,
                  ),
                ),
                const SizedBox(height: 16),
                TweenAnimationBuilder<double>(
                  tween: Tween<double>(begin: 0.72, end: 1.0),
                  duration: const Duration(milliseconds: 700),
                  curve: Curves.easeOutBack,
                  builder: (BuildContext context, double scale, Widget? child) {
                    return Transform.scale(scale: scale, child: child);
                  },
                  child: GestureDetector(
                    onTap: onPlayTop,
                    child: Container(
                      width: 214,
                      height: 214,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        boxShadow: <BoxShadow>[
                          BoxShadow(
                            color: DajovColors.cyan.withValues(alpha: 0.42),
                            blurRadius: 42,
                            offset: const Offset(0, 14),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: _WrappedSquareArt(url: top.artworkUrl),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 22),
                Text(
                  top.title,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 26,
                    fontWeight: FontWeight.w900,
                    height: 1.1,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  top.artist,
                  style: TextStyle(
                    color: DajovColors.cyanBright,
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'La reprodujiste ${top.playCount} veces (${top.totalMinutes} min). La canción perfecta para tu año.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.72),
                    fontSize: 12.5,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

// ============================================================================
// CAPÍTULO 5: TUS TOP CANCIONES (Lista editorial 1..5 como segundo 070.2s)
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
// CAPÍTULO 6: ÁLBUMES EN PILA VINILO «2026» (Segundos 080.2s – 090.2s)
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
                  // Carátulas apiladas detrás (efecto colección física)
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
                  // Portada frontal: pasa del vinilo «2026» al Top Álbum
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
// CAPÍTULO 7: SOBRE HOLOGRÁFICO + TARJETAS COLECCIONABLES 3D «TU ARTISTA TOP»
// (Segundos 115.2s – 148.2s del video)
// ============================================================================
class _Chapter7HolographicArtistPack extends StatefulWidget {
  const _Chapter7HolographicArtistPack({
    required this.stats,
    required this.onPauseAutoAdvance,
  });

  final ListeningStats stats;
  final VoidCallback onPauseAutoAdvance;

  @override
  State<_Chapter7HolographicArtistPack> createState() =>
      _Chapter7HolographicArtistPackState();
}

class _Chapter7HolographicArtistPackState
    extends State<_Chapter7HolographicArtistPack> {
  bool _packOpened = false;
  int _activeCardPage = 0;
  late final PageController _deckController;
  Timer? _autoOpenTimer;

  @override
  void initState() {
    super.initState();
    _deckController = PageController(viewportFraction: 0.84);
    _autoOpenTimer = Timer(const Duration(milliseconds: 1850), () {
      if (mounted && !_packOpened) {
        setState(() => _packOpened = true);
      }
    });
  }

  @override
  void dispose() {
    _autoOpenTimer?.cancel();
    _deckController.dispose();
    super.dispose();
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
      duration: const Duration(milliseconds: 520),
      switchInCurve: Curves.easeOutBack,
      child: !_packOpened
          ? GestureDetector(
              key: const ValueKey<String>('foilPack'),
              onTap: () {
                widget.onPauseAutoAdvance();
                setState(() => _packOpened = true);
              },
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    // Tira superior metálica rasgable del sobre (como 115.2s)
                    Transform.rotate(
                      angle: -0.08,
                      child: Container(
                        width: 226,
                        height: 16,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(4),
                          gradient: LinearGradient(
                            colors: <Color>[
                              Colors.white,
                              DajovColors.cyanBright,
                              const Color(0xFFD8E4FF),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    // Sobre holográfico plateado «Tu artista top • WRAPPED 2026»
                    Container(
                      width: 242,
                      height: 320,
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: <Color>[
                            const Color(0xFFF3F6FA),
                            Color.lerp(
                              const Color(0xFFDCEEF8),
                              DajovColors.cyanBright,
                              0.32,
                            )!,
                            const Color(0xFFF8E8F4),
                            const Color(0xFFD5F4EA),
                          ],
                        ),
                        boxShadow: <BoxShadow>[
                          BoxShadow(
                            color: DajovColors.cyan.withValues(alpha: 0.35),
                            blurRadius: 36,
                            offset: const Offset(0, 16),
                          ),
                        ],
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                const SizedBox(height: 8),
                                const Text(
                                  'Tu\nartista\ntop',
                                  style: TextStyle(
                                    color: Color(0xFF0A0A0E),
                                    fontSize: 38,
                                    fontWeight: FontWeight.w900,
                                    height: 0.96,
                                    letterSpacing: -1.4,
                                  ),
                                ),
                                const Spacer(),
                                Text(
                                  'SOBRE DE TARJETAS   n.º 1–${artists.length}',
                                  style: const TextStyle(
                                    color: Color(0xFF181820),
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          RotatedBox(
                            quarterTurns: 1,
                            child: Text(
                              'WRAPPED${widget.stats.year}',
                              style: const TextStyle(
                                color: Color(0xFF0A0A0E),
                                fontSize: 18,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 1.2,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      'Toca el sobre para abrir tus tarjetas',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.78),
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            )
          : Padding(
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
                            dominantTime: widget.stats.dominantTimeLabel
                                .split(' ')
                                .first,
                            onInteracted: widget.onPauseAutoAdvance,
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 12),
                  // Indicadores de puntos de las tarjetas (como 145.2s)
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
            ),
    );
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
// CAPÍTULO 8: GRAN FINAL («Uf, qué año» – Segundos 170.2s – 178.2s)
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
