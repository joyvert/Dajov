import 'dart:async';
import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:dajov/core/theme/dajov_colors.dart';
import 'package:dajov/features/player/domain/entities/dajov_track.dart';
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
  static const int _slideCount = 7;
  static const Duration _slideDuration = Duration(seconds: 6);

  late final PageController _pageController;
  late final AnimationController _storyController;
  late final AnimationController _ambientController;
  final GlobalKey _posterBoundaryKey = GlobalKey();

  int _currentSlide = 0;
  bool _useDemo = false;
  bool _isPaused = false;
  bool _isExporting = false;

  @override
  void initState() {
    super.initState();
    final ListeningStats real = ref.read(listeningStatsProvider);
    _useDemo = widget.forceDemo ?? !real.hasRealData;

    _pageController = PageController();
    _ambientController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 14),
    )..repeat();
    _storyController = AnimationController(
      vsync: this,
      duration: _slideDuration,
    )..addStatusListener((AnimationStatus status) {
        if (status == AnimationStatus.completed &&
            mounted &&
            !_isPaused &&
            _currentSlide < _slideCount - 1) {
          _goToSlide(_currentSlide + 1);
        }
      });
    unawaited(_storyController.forward());
  }

  @override
  void dispose() {
    _storyController.dispose();
    _ambientController.dispose();
    _pageController.dispose();
    super.dispose();
  }

  void _goToSlide(int index) {
    final int clamped = index.clamp(0, _slideCount - 1);
    if (clamped == _currentSlide) {
      _storyController.forward(from: 0);
      return;
    }
    setState(() => _currentSlide = clamped);
    _storyController.forward(from: 0);
    unawaited(
      _pageController.animateToPage(
        clamped,
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeOutCubic,
      ),
    );
  }

  void _handleTapUp(TapUpDetails details, double width) {
    if (details.localPosition.dx < width * 0.30) {
      if (_currentSlide > 0) {
        _goToSlide(_currentSlide - 1);
      } else {
        _storyController.forward(from: 0);
      }
    } else if (_currentSlide < _slideCount - 1) {
      _goToSlide(_currentSlide + 1);
    }
  }

  void _setPaused(bool paused) {
    if (_isPaused == paused) return;
    setState(() => _isPaused = paused);
    if (paused) {
      _storyController.stop();
    } else if (_currentSlide < _slideCount - 1) {
      unawaited(_storyController.forward());
    }
  }

  Future<void> _exportPoster(ListeningStats stats) async {
    if (_isExporting) return;
    _setPaused(true);
    setState(() => _isExporting = true);
    try {
      final WrappedTrackStat? top =
          stats.topTracks.isNotEmpty ? stats.topTracks.first : null;
      final DajovTrack stubTrack = DajovTrack(
        id: 'wrapped-${stats.year}',
        title: 'Dajov Wrapped ${stats.year}',
        artist: top?.artist ?? 'Tu resumen musical',
        album: 'Wrapped ${stats.year}',
        duration: Duration(seconds: stats.totalSeconds),
        artworkUrl: top?.artworkUrl ?? '',
        genre: 'Wrapped',
        dominantColorValue: DajovColors.cyan.toARGB32(),
      );
      final result = await ShareCardExporter.saveCardPng(
        boundaryKey: _posterBoundaryKey,
        track: stubTrack,
        pixelRatio: 2.8,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          content: Text(
            'Tarjeta Wrapped guardada (${(result.byteLength / 1024).round()} KB)',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          content: Text('No se pudo exportar la tarjeta: $e'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isExporting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final ListeningStats realStats = ref.watch(listeningStatsProvider);
    final ListeningStats stats = _useDemo
        ? ListeningStats.demo(realStats.year)
        : realStats;
    final Size size = MediaQuery.sizeOf(context);
    final bool isDesktop = size.width >= 760;

    final Widget storyContent = ClipRRect(
      borderRadius: BorderRadius.circular(isDesktop ? 28 : 0),
      child: DecoratedBox(
        decoration: const BoxDecoration(color: DajovColors.canvas),
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            // Fondo animado fluido con los colores del tema activo
            AnimatedBuilder(
              animation: _ambientController,
              builder: (BuildContext context, Widget? _) {
                return CustomPaint(
                  painter: _WrappedAmbientPainter(
                    progress: _ambientController.value,
                    slideIndex: _currentSlide,
                    primary: DajovColors.cyan,
                    bright: DajovColors.cyanBright,
                    deep: DajovColors.cyanDeep,
                  ),
                );
              },
            ),
            // Gestos tipo Story (toque izq/der + mantener pulsado para pausar)
            GestureDetector(
              behavior: HitTestBehavior.translucent,
              onLongPressStart: (_) => _setPaused(true),
              onLongPressEnd: (_) => _setPaused(false),
              onTapUp: (TapUpDetails d) =>
                  _handleTapUp(d, isDesktop ? 440 : size.width),
              child: PageView(
                controller: _pageController,
                physics: const BouncingScrollPhysics(),
                onPageChanged: (int index) {
                  setState(() => _currentSlide = index);
                  _storyController.forward(from: 0);
                },
                children: <Widget>[
                  _IntroSlide(stats: stats),
                  _MinutesSlide(stats: stats),
                  _TopTrackHeroSlide(stats: stats),
                  _TopTracksListSlide(stats: stats),
                  _TopArtistsSlide(stats: stats),
                  _VibeHoursSlide(stats: stats),
                  _SharePosterSlide(
                    stats: stats,
                    boundaryKey: _posterBoundaryKey,
                    isExporting: _isExporting,
                    onExport: () => unawaited(_exportPoster(stats)),
                  ),
                ],
              ),
            ),
            // Barra superior: indicadores de progreso + controles
            SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    AnimatedBuilder(
                      animation: _storyController,
                      builder: (BuildContext context, Widget? _) {
                        return Row(
                          children: List<Widget>.generate(_slideCount, (int i) {
                            final double fill = i < _currentSlide
                                ? 1.0
                                : (i == _currentSlide
                                    ? (_currentSlide == _slideCount - 1
                                        ? 1.0
                                        : _storyController.value)
                                    : 0.0);
                            return Expanded(
                              child: Container(
                                height: 3,
                                margin: EdgeInsets.only(
                                  right: i == _slideCount - 1 ? 0 : 4,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.24),
                                  borderRadius: BorderRadius.circular(3),
                                ),
                                alignment: Alignment.centerLeft,
                                child: FractionallySizedBox(
                                  widthFactor: fill.clamp(0.0, 1.0),
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      color: DajovColors.cyanBright,
                                      borderRadius: BorderRadius.circular(3),
                                    ),
                                    child: const SizedBox.expand(),
                                  ),
                                ),
                              ),
                            );
                          }),
                        );
                      },
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: <Widget>[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.42),
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: DajovColors.cyan.withValues(alpha: 0.45),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Icon(
                                _useDemo
                                    ? Icons.auto_awesome_rounded
                                    : Icons.insights_rounded,
                                size: 13,
                                color: DajovColors.cyanBright,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                _useDemo
                                    ? 'VISTA PREVIA • DEMO'
                                    : 'WRAPPED ${stats.year}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.7,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Spacer(),
                        if (realStats.hasRealData)
                          TextButton(
                            style: TextButton.styleFrom(
                              foregroundColor: Colors.white,
                              backgroundColor:
                                  Colors.black.withValues(alpha: 0.36),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              minimumSize: const Size(0, 30),
                            ),
                            onPressed: () {
                              setState(() => _useDemo = !_useDemo);
                              _storyController.forward(from: 0);
                            },
                            child: Text(
                              _useDemo ? 'Ver mis datos' : 'Ver demo',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        const SizedBox(width: 6),
                        Material(
                          color: Colors.black.withValues(alpha: 0.42),
                          shape: const CircleBorder(),
                          child: IconButton(
                            tooltip: 'Cerrar Wrapped',
                            visualDensity: VisualDensity.compact,
                            onPressed: () => Navigator.of(context).pop(),
                            icon: const Icon(
                              Icons.close_rounded,
                              color: Colors.white,
                              size: 20,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            // Hint inferior discreto
            if (_currentSlide < _slideCount - 1)
              Positioned(
                left: 0,
                right: 0,
                bottom: 18,
                child: SafeArea(
                  top: false,
                  child: Center(
                    child: Text(
                      'Toca para avanzar • Mantén pulsado para pausar',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.48),
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );

    if (!isDesktop) {
      return SizedBox.expand(child: storyContent);
    }

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: SizedBox(
          width: 440,
          height: math.min(780, size.height - 48),
          child: storyContent,
        ),
      ),
    );
  }
}

class _WrappedAmbientPainter extends CustomPainter {
  const _WrappedAmbientPainter({
    required this.progress,
    required this.slideIndex,
    required this.primary,
    required this.bright,
    required this.deep,
  });

  final double progress;
  final int slideIndex;
  final Color primary;
  final Color bright;
  final Color deep;

  static Color _shift(Color c, double deg) {
    final HSLColor hsl = HSLColor.fromColor(c);
    final double h = (hsl.hue + deg) % 360.0;
    return hsl.withHue(h < 0 ? h + 360.0 : h).toColor();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final Rect bounds = Offset.zero & size;
    final double angle = progress * math.pi * 2.0;
    final double shiftDeg = (slideIndex * 22.0) - 18.0;
    final Color c1 = _shift(primary, shiftDeg);
    final Color c2 = _shift(deep, shiftDeg - 28.0);
    final Color c3 = _shift(bright, shiftDeg + 20.0);

    canvas.drawRect(
      bounds,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            const Color(0xFF040406),
            Color.lerp(const Color(0xFF050508), c2, 0.34)!,
            const Color(0xFF030305),
          ],
        ).createShader(bounds),
    );

    final List<({Offset pos, double radius, Color color, double alpha})> orbs =
        <({Offset pos, double radius, Color color, double alpha})>[
      (
        pos: Offset(
          size.width * (0.25 + 0.16 * math.sin(angle + slideIndex)),
          size.height * (0.24 + 0.10 * math.cos(angle)),
        ),
        radius: size.width * 0.72,
        color: c1,
        alpha: 0.44,
      ),
      (
        pos: Offset(
          size.width * (0.80 + 0.14 * math.cos(angle * 1.2)),
          size.height * (0.68 + 0.12 * math.sin(angle + 1.4)),
        ),
        radius: size.width * 0.78,
        color: c3,
        alpha: 0.30,
      ),
      (
        pos: Offset(
          size.width * (0.48 + 0.18 * math.sin(angle * 0.8 + 2.2)),
          size.height * (0.86 + 0.08 * math.cos(angle * 1.5)),
        ),
        radius: size.width * 0.62,
        color: c2,
        alpha: 0.42,
      ),
    ];

    for (final orb in orbs) {
      final Paint p = Paint()
        ..shader = RadialGradient(
          colors: <Color>[
            orb.color.withValues(alpha: orb.alpha),
            orb.color.withValues(alpha: 0.0),
          ],
        ).createShader(Rect.fromCircle(center: orb.pos, radius: orb.radius));
      canvas.drawCircle(orb.pos, orb.radius, p);
    }
  }

  @override
  bool shouldRepaint(covariant _WrappedAmbientPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.slideIndex != slideIndex ||
        oldDelegate.primary != primary;
  }
}

class _IntroSlide extends StatelessWidget {
  const _IntroSlide({required this.stats});
  final ListeningStats stats;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 28),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0.65, end: 1.0),
            duration: const Duration(milliseconds: 700),
            curve: Curves.easeOutBack,
            builder: (BuildContext context, double scale, Widget? child) {
              return Transform.scale(scale: scale, child: child);
            },
            child: Container(
              width: 112,
              height: 112,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: DajovColors.cyanGlowGradient,
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: DajovColors.cyan.withValues(alpha: 0.55),
                    blurRadius: 42,
                    spreadRadius: 4,
                  ),
                ],
              ),
              alignment: Alignment.center,
              child: const Icon(
                Icons.auto_awesome_rounded,
                size: 52,
                color: Color(0xFF070709),
              ),
            ),
          ),
          const SizedBox(height: 30),
          Text(
            'TU AÑO EN DAJOV',
            style: TextStyle(
              color: DajovColors.cyanBright,
              fontSize: 13,
              fontWeight: FontWeight.w800,
              letterSpacing: 3.2,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Wrapped\n${stats.year}',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 54,
              fontWeight: FontWeight.w900,
              height: 0.98,
              letterSpacing: -1.8,
            ),
          ),
          const SizedBox(height: 20),
          Text(
            stats.isDemo
                ? 'Esta es una vista previa interactiva con canciones de ejemplo para que veas las transiciones y el estilo.'
                : 'Las canciones, artistas y momentos que más marcaron tu año en Dajov.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.78),
              fontSize: 15,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}

class _MinutesSlide extends StatelessWidget {
  const _MinutesSlide({required this.stats});
  final ListeningStats stats;

  @override
  Widget build(BuildContext context) {
    final int movies = math.max(1, (stats.totalMinutes / 105).round());
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 28),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Text(
            'NO PARASTE DE ESCUCHAR',
            style: TextStyle(
              color: DajovColors.cyanBright,
              fontSize: 12,
              fontWeight: FontWeight.w800,
              letterSpacing: 2.2,
            ),
          ),
          const SizedBox(height: 18),
          TweenAnimationBuilder<int>(
            tween: IntTween(begin: 0, end: stats.totalMinutes),
            duration: const Duration(milliseconds: 1100),
            curve: Curves.easeOutCubic,
            builder: (BuildContext context, int val, Widget? _) {
              return Text(
                '$val',
                style: TextStyle(
                  color: DajovColors.cyanBright,
                  fontSize: 76,
                  fontWeight: FontWeight.w900,
                  height: 0.95,
                  letterSpacing: -3,
                  shadows: <Shadow>[
                    Shadow(
                      color: DajovColors.cyan.withValues(alpha: 0.6),
                      blurRadius: 30,
                    ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 6),
          const Text(
            'minutos de música',
            style: TextStyle(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Eso equivale a unas $movies películas completas seguidas.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.72),
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 36),
          Row(
            children: <Widget>[
              Expanded(
                child: _MiniStatPill(
                  value: '${stats.totalPlays}',
                  label: 'Reproducciones',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _MiniStatPill(
                  value: '${stats.uniqueTracksCount}',
                  label: 'Canciones',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _MiniStatPill(
                  value: '${stats.uniqueArtistsCount}',
                  label: 'Artistas',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MiniStatPill extends StatelessWidget {
  const _MiniStatPill({required this.value, required this.label});
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: DajovColors.cyan.withValues(alpha: 0.30),
        ),
      ),
      child: Column(
        children: <Widget>[
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.68),
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _TopTrackHeroSlide extends StatelessWidget {
  const _TopTrackHeroSlide({required this.stats});
  final ListeningStats stats;

  @override
  Widget build(BuildContext context) {
    final WrappedTrackStat? top =
        stats.topTracks.isNotEmpty ? stats.topTracks.first : null;
    if (top == null) {
      return const Center(
        child: Text(
          'Escucha un poco más para descubrir tu #1',
          style: TextStyle(color: Colors.white),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 28),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Text(
            'TU CANCIÓN #1',
            style: TextStyle(
              color: DajovColors.cyanBright,
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 2.4,
            ),
          ),
          const SizedBox(height: 22),
          TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0.82, end: 1.0),
            duration: const Duration(milliseconds: 650),
            curve: Curves.easeOutBack,
            builder: (BuildContext context, double scale, Widget? child) {
              return Transform.scale(scale: scale, child: child);
            },
            child: Container(
              width: 220,
              height: 220,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24),
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: DajovColors.cyan.withValues(alpha: 0.45),
                    blurRadius: 48,
                    offset: const Offset(0, 14),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(24),
                child: _WrappedArtwork(url: top.artworkUrl),
              ),
            ),
          ),
          const SizedBox(height: 26),
          Text(
            top.title,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 28,
              fontWeight: FontWeight.w900,
              height: 1.1,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            top.artist,
            style: TextStyle(
              color: DajovColors.cyanBright,
              fontSize: 17,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.42),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: DajovColors.cyan.withValues(alpha: 0.45),
              ),
            ),
            child: Text(
              'La pusiste ${top.playCount} veces • ${top.totalMinutes} min',
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
                fontSize: 13.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TopTracksListSlide extends StatelessWidget {
  const _TopTracksListSlide({required this.stats});
  final ListeningStats stats;

  @override
  Widget build(BuildContext context) {
    final List<WrappedTrackStat> items = stats.topTracks.take(5).toList();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            'TOP 5 CANCIONES',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: DajovColors.cyanBright,
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 2.4,
            ),
          ),
          const SizedBox(height: 24),
          ...List<Widget>.generate(items.length, (int i) {
            final WrappedTrackStat t = items[i];
            return TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 0.0, end: 1.0),
              duration: Duration(milliseconds: 380 + (i * 110)),
              curve: Curves.easeOutCubic,
              builder: (BuildContext context, double v, Widget? child) {
                return Opacity(
                  opacity: v,
                  child: Transform.translate(
                    offset: Offset(28 * (1 - v), 0),
                    child: child,
                  ),
                );
              },
              child: Container(
                margin: const EdgeInsets.only(bottom: 11),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: i == 0 ? 0.14 : 0.07),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: i == 0
                        ? DajovColors.cyan.withValues(alpha: 0.6)
                        : Colors.white.withValues(alpha: 0.1),
                  ),
                ),
                child: Row(
                  children: <Widget>[
                    SizedBox(
                      width: 24,
                      child: Text(
                        '#${i + 1}',
                        style: TextStyle(
                          color: i == 0
                              ? DajovColors.cyanBright
                              : Colors.white.withValues(alpha: 0.7),
                          fontWeight: FontWeight.w900,
                          fontSize: 14,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: SizedBox(
                        width: 46,
                        height: 46,
                        child: _WrappedArtwork(url: t.artworkUrl),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            t.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 14.5,
                            ),
                          ),
                          Text(
                            t.artist,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.68),
                              fontSize: 12.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      '${t.playCount}×',
                      style: TextStyle(
                        color: DajovColors.cyanBright,
                        fontWeight: FontWeight.w800,
                        fontSize: 13.5,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
        ],
      ),
    );
  }
}

class _TopArtistsSlide extends StatelessWidget {
  const _TopArtistsSlide({required this.stats});
  final ListeningStats stats;

  @override
  Widget build(BuildContext context) {
    final List<WrappedArtistStat> items = stats.topArtists.take(5).toList();
    final int maxPlays =
        items.isNotEmpty ? math.max(1, items.first.playCount) : 1;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            'TOP 5 ARTISTAS',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: DajovColors.cyanBright,
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 2.4,
            ),
          ),
          const SizedBox(height: 28),
          ...List<Widget>.generate(items.length, (int i) {
            final WrappedArtistStat a = items[i];
            final double ratio = (a.playCount / maxPlays).clamp(0.14, 1.0);
            return Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      ClipOval(
                        child: SizedBox(
                          width: 34,
                          height: 34,
                          child: _WrappedArtwork(url: a.artworkUrl),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          '${i + 1}. ${a.artist}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                          ),
                        ),
                      ),
                      Text(
                        '${a.playCount} plays',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.72),
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 7),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      height: 10,
                      color: Colors.white.withValues(alpha: 0.10),
                      alignment: Alignment.centerLeft,
                      child: TweenAnimationBuilder<double>(
                        tween: Tween<double>(begin: 0.0, end: ratio),
                        duration: Duration(milliseconds: 520 + (i * 120)),
                        curve: Curves.easeOutCubic,
                        builder: (BuildContext context, double v, Widget? _) {
                          return FractionallySizedBox(
                            widthFactor: v,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: DajovColors.cyanGlowGradient,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const SizedBox.expand(),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}

class _VibeHoursSlide extends StatelessWidget {
  const _VibeHoursSlide({required this.stats});
  final ListeningStats stats;

  @override
  Widget build(BuildContext context) {
    const List<String> labels = <String>[
      'Madrugada',
      'Mañana',
      'Tarde',
      'Noche',
    ];
    final List<int> buckets =
        stats.hourBuckets.length == 4 ? stats.hourBuckets : <int>[0, 0, 0, 0];
    final int maxVal = math.max(1, buckets.reduce(math.max));
    final int dominant = stats.dominantBucketIndex;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 26),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Text(
            'TU VIBRA MUSICAL',
            style: TextStyle(
              color: DajovColors.cyanBright,
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 2.4,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            stats.listenerArchetype,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 32,
              fontWeight: FontWeight.w900,
              height: 1.08,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            stats.archetypeDescription,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.76),
              fontSize: 14.5,
              height: 1.38,
            ),
          ),
          const SizedBox(height: 36),
          SizedBox(
            height: 170,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: List<Widget>.generate(4, (int i) {
                final double ratio = (buckets[i] / maxVal).clamp(0.12, 1.0);
                final bool isPeak = i == dominant;
                return Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 7),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: <Widget>[
                        Text(
                          '${buckets[i]}',
                          style: TextStyle(
                            color: isPeak
                                ? DajovColors.cyanBright
                                : Colors.white.withValues(alpha: 0.65),
                            fontWeight: FontWeight.w800,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 6),
                        TweenAnimationBuilder<double>(
                          tween: Tween<double>(begin: 0.0, end: ratio),
                          duration: Duration(milliseconds: 560 + (i * 120)),
                          curve: Curves.easeOutCubic,
                          builder: (BuildContext context, double v, Widget? _) {
                            return Container(
                              height: 112 * v,
                              decoration: BoxDecoration(
                                gradient: isPeak
                                    ? DajovColors.cyanGlowGradient
                                    : null,
                                color: isPeak
                                    ? null
                                    : Colors.white.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(14),
                              ),
                            );
                          },
                        ),
                        const SizedBox(height: 8),
                        Text(
                          labels[i],
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: isPeak
                                ? Colors.white
                                : Colors.white.withValues(alpha: 0.6),
                            fontSize: 11,
                            fontWeight:
                                isPeak ? FontWeight.w800 : FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ),
          ),
        ],
      ),
    );
  }
}

class _SharePosterSlide extends StatelessWidget {
  const _SharePosterSlide({
    required this.stats,
    required this.boundaryKey,
    required this.isExporting,
    required this.onExport,
  });

  final ListeningStats stats;
  final GlobalKey boundaryKey;
  final bool isExporting;
  final VoidCallback onExport;

  @override
  Widget build(BuildContext context) {
    final WrappedTrackStat? topTrack =
        stats.topTracks.isNotEmpty ? stats.topTracks.first : null;
    final WrappedArtistStat? topArtist =
        stats.topArtists.isNotEmpty ? stats.topArtists.first : null;

    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 72, 24, 24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          RepaintBoundary(
            key: boundaryKey,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(26),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: <Color>[
                    DajovColors.cyan.withValues(alpha: 0.40),
                    const Color(0xFF0A0A0D),
                    DajovColors.cyanDeep.withValues(alpha: 0.55),
                  ],
                ),
                border: Border.all(
                  color: DajovColors.cyan.withValues(alpha: 0.55),
                  width: 1.4,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Text(
                        'DAJOV WRAPPED',
                        style: TextStyle(
                          color: DajovColors.cyanBright,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 2.0,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        '${stats.year}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  if (topTrack != null)
                    Row(
                      children: <Widget>[
                        ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: SizedBox(
                            width: 68,
                            height: 68,
                            child: _WrappedArtwork(url: topTrack.artworkUrl),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                'CANCIÓN #1',
                                style: TextStyle(
                                  color: DajovColors.cyanBright,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 1.2,
                                ),
                              ),
                              Text(
                                topTrack.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              Text(
                                topTrack.artist,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.72),
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  const SizedBox(height: 20),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: _PosterMetric(
                          label: 'Minutos',
                          value: '${stats.totalMinutes}',
                        ),
                      ),
                      Expanded(
                        child: _PosterMetric(
                          label: 'Artista #1',
                          value: topArtist?.artist ?? '—',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: _PosterMetric(
                          label: 'Tu vibra',
                          value: stats.listenerArchetype,
                        ),
                      ),
                      Expanded(
                        child: _PosterMetric(
                          label: 'Plays',
                          value: '${stats.totalPlays}',
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 22),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: DajovColors.cyan,
                foregroundColor: const Color(0xFF070709),
                padding: const EdgeInsets.symmetric(vertical: 15),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
              ),
              onPressed: isExporting ? null : onExport,
              icon: isExporting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: Color(0xFF070709),
                      ),
                    )
                  : const Icon(Icons.download_rounded),
              label: Text(
                isExporting
                    ? 'Generando tarjeta...'
                    : 'Guardar / Compartir tarjeta PNG',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PosterMetric extends StatelessWidget {
  const _PosterMetric({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          label.toUpperCase(),
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.54),
            fontSize: 10,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.0,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 15.5,
            fontWeight: FontWeight.w900,
          ),
        ),
      ],
    );
  }
}

class _WrappedArtwork extends StatelessWidget {
  const _WrappedArtwork({required this.url});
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
