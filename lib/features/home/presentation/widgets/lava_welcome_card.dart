import 'dart:math' as math;

import 'package:dajov/core/theme/dajov_colors.dart';
import 'package:material_ui/material_ui.dart';

/// Tarjeta de bienvenida con fondo animado estilo lámpara de lava (gotas
/// fluidas luminosas que flotan y cambian suavemente de forma a 60/120 FPS).
class LavaWelcomeCard extends StatefulWidget {
  const LavaWelcomeCard({
    super.key,
    required this.userName,
    required this.isRefreshing,
    required this.onShuffleDiscover,
    this.compact = false,
  });

  final String userName;
  final bool isRefreshing;
  final VoidCallback onShuffleDiscover;
  final bool compact;

  @override
  State<LavaWelcomeCard> createState() => _LavaWelcomeCardState();
}

class _LavaWelcomeCardState extends State<LavaWelcomeCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 18),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String _greetingTitle() {
    final int hour = DateTime.now().hour;
    final String salutation = hour < 12
        ? '¡Buenos días'
        : (hour < 19 ? '¡Bienvenido' : '¡Buenas noches');
    final String clean = widget.userName.trim();
    if (clean.isEmpty || clean.toLowerCase() == 'invitado') {
      return '$salutation a Dajov!';
    }
    final String firstName = clean.split(' ').first;
    return '$salutation, $firstName!';
  }

  @override
  Widget build(BuildContext context) {
    final double cardHeight = widget.compact ? 154 : 172;

    return RepaintBoundary(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Container(
          height: cardHeight,
          decoration: BoxDecoration(
            color: DajovColors.petrolDark,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: DajovColors.cyan.withValues(alpha: 0.34),
            ),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: DajovColors.cyan.withValues(alpha: 0.16),
                blurRadius: 24,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Stack(
            fit: StackFit.expand,
            children: <Widget>[
              // Fondo fluido tipo lámpara de lava
              AnimatedBuilder(
                animation: _controller,
                builder: (BuildContext context, Widget? _) {
                  return CustomPaint(
                    painter: _LavaLampPainter(progress: _controller.value),
                    isComplex: true,
                    willChange: true,
                  );
                },
              ),
              // Sutil velo oscuro en la base izquierda para máxima legibilidad
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: <Color>[
                      DajovColors.canvas.withValues(alpha: 0.42),
                      DajovColors.petrolDark.withValues(alpha: 0.22),
                      DajovColors.canvas.withValues(alpha: 0.56),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: EdgeInsets.all(widget.compact ? 16 : 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: DajovColors.canvas.withValues(alpha: 0.52),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: DajovColors.cyan.withValues(alpha: 0.45),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Container(
                                width: 7,
                                height: 7,
                                decoration: const BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: DajovColors.cyan,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'MIX ALEATORIO EN VIVO',
                                style: Theme.of(context)
                                    .textTheme
                                    .labelSmall
                                    ?.copyWith(
                                      color: DajovColors.cyanBright,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 0.8,
                                    ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text(
                          _greetingTitle(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: (widget.compact
                                  ? Theme.of(context).textTheme.headlineSmall
                                  : Theme.of(context).textTheme.headlineMedium)
                              ?.copyWith(
                            color: DajovColors.textPrimary,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.4,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: Text(
                                'Canciones nuevas recomendadas al azar para ti.',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context)
                                    .textTheme
                                    .bodySmall
                                    ?.copyWith(
                                      color: DajovColors.textPrimary
                                          .withValues(alpha: 0.86),
                                      height: 1.25,
                                    ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Material(
                              color: Colors.transparent,
                              child: InkWell(
                                onTap: widget.isRefreshing
                                    ? null
                                    : widget.onShuffleDiscover,
                                borderRadius: BorderRadius.circular(22),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    gradient: DajovColors.cyanGlowGradient,
                                    borderRadius: BorderRadius.circular(22),
                                    boxShadow: <BoxShadow>[
                                      BoxShadow(
                                        color: DajovColors.cyan
                                            .withValues(alpha: 0.42),
                                        blurRadius: 14,
                                        offset: const Offset(0, 4),
                                      ),
                                    ],
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: <Widget>[
                                      if (widget.isRefreshing)
                                        const SizedBox(
                                          width: 15,
                                          height: 15,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: DajovColors.petrolDark,
                                          ),
                                        )
                                      else
                                        const Icon(
                                          Icons.shuffle_rounded,
                                          size: 16,
                                          color: DajovColors.petrolDark,
                                        ),
                                      const SizedBox(width: 5),
                                      Text(
                                        'Nuevas',
                                        style: Theme.of(context)
                                            .textTheme
                                            .labelMedium
                                            ?.copyWith(
                                              color: DajovColors.petrolDark,
                                              fontWeight: FontWeight.w800,
                                            ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LavaBlobSpec {
  const _LavaBlobSpec({
    required this.baseX,
    required this.baseY,
    required this.ampX,
    required this.ampY,
    required this.radiusFactor,
    required this.speedX,
    required this.speedY,
    required this.phase,
    required this.color,
    required this.highlightColor,
  });

  final double baseX;
  final double baseY;
  final double ampX;
  final double ampY;
  final double radiusFactor;
  final double speedX;
  final double speedY;
  final double phase;
  final Color color;
  final Color highlightColor;
}

class _LavaLampPainter extends CustomPainter {
  const _LavaLampPainter({required this.progress});

  final double progress;

  static const List<_LavaBlobSpec> _blobs = <_LavaBlobSpec>[
    _LavaBlobSpec(
      baseX: 0.18,
      baseY: 0.55,
      ampX: 0.14,
      ampY: 0.34,
      radiusFactor: 0.36,
      speedX: 1,
      speedY: 1,
      phase: 0.0,
      color: Color(0xFF257BFF),
      highlightColor: Color(0xFF8CC2FF),
    ),
    _LavaBlobSpec(
      baseX: 0.78,
      baseY: 0.36,
      ampX: 0.15,
      ampY: 0.32,
      radiusFactor: 0.42,
      speedX: 1,
      speedY: 2,
      phase: 1.4,
      color: Color(0xFF1A56FF),
      highlightColor: Color(0xFF7AA5FF),
    ),
    _LavaBlobSpec(
      baseX: 0.52,
      baseY: 0.68,
      ampX: 0.18,
      ampY: 0.28,
      radiusFactor: 0.32,
      speedX: 2,
      speedY: 1,
      phase: 2.6,
      color: Color(0xFF5B6BFF),
      highlightColor: Color(0xFFA9B4FF),
    ),
    _LavaBlobSpec(
      baseX: 0.88,
      baseY: 0.72,
      ampX: 0.10,
      ampY: 0.30,
      radiusFactor: 0.28,
      speedX: 1,
      speedY: 1,
      phase: 3.9,
      color: Color(0xFF6C4DFF),
      highlightColor: Color(0xFFB5A3FF),
    ),
    _LavaBlobSpec(
      baseX: 0.36,
      baseY: 0.24,
      ampX: 0.16,
      ampY: 0.26,
      radiusFactor: 0.24,
      speedX: 2,
      speedY: 2,
      phase: 5.1,
      color: Color(0xFF38A8FF),
      highlightColor: Color(0xFFA6DBFF),
    ),
    _LavaBlobSpec(
      baseX: 0.64,
      baseY: 0.18,
      ampX: 0.12,
      ampY: 0.35,
      radiusFactor: 0.22,
      speedX: 1,
      speedY: 2,
      phase: 0.7,
      color: Color(0xFF257BFF),
      highlightColor: Color(0xFF9AC8FF),
    ),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final Rect bounds = Offset.zero & size;
    final Paint bgPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: <Color>[
          Color(0xFF030408),
          Color(0xFF070C1B),
          Color(0xFF04060E),
        ],
      ).createShader(bounds);
    canvas.drawRect(bounds, bgPaint);

    final double theta = progress * math.pi * 2.0;
    final double shortSide = math.min(size.width, size.height);

    for (final _LavaBlobSpec blob in _blobs) {
      final double cx = size.width *
          (blob.baseX + math.sin(theta * blob.speedX + blob.phase) * blob.ampX);
      final double cy = size.height *
          (blob.baseY + math.cos(theta * blob.speedY + blob.phase) * blob.ampY);
      final double stretchX =
          1.0 + 0.18 * math.sin(theta * 2.0 + blob.phase * 1.3);
      final double stretchY =
          1.0 + 0.20 * math.cos(theta * 2.0 + blob.phase * 0.9);
      final double baseRadius = shortSide * blob.radiusFactor;

      // Halo luminoso exterior difuminado
      final Paint glowPaint = Paint()
        ..shader = RadialGradient(
          colors: <Color>[
            blob.color.withValues(alpha: 0.52),
            blob.color.withValues(alpha: 0.18),
            blob.color.withValues(alpha: 0.0),
          ],
          stops: const <double>[0.0, 0.55, 1.0],
        ).createShader(
          Rect.fromCircle(center: Offset(cx, cy), radius: baseRadius * 1.75),
        );
      canvas.drawCircle(Offset(cx, cy), baseRadius * 1.75, glowPaint);

      // Gota orgánica fluida (lámpara de lava) con brillo líquido interno
      final Path droplet = _buildOrganicDroplet(
        center: Offset(cx, cy),
        rx: baseRadius * stretchX,
        ry: baseRadius * stretchY,
        phase: theta + blob.phase,
      );
      final Paint dropPaint = Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.32, -0.35),
          radius: 0.95,
          colors: <Color>[
            blob.highlightColor.withValues(alpha: 0.72),
            blob.color.withValues(alpha: 0.56),
            blob.color.withValues(alpha: 0.08),
          ],
          stops: const <double>[0.0, 0.58, 1.0],
        ).createShader(
          Rect.fromCenter(
            center: Offset(cx, cy),
            width: baseRadius * 2.2 * stretchX,
            height: baseRadius * 2.2 * stretchY,
          ),
        );
      canvas.drawPath(droplet, dropPaint);
    }
  }

  Path _buildOrganicDroplet({
    required Offset center,
    required double rx,
    required double ry,
    required double phase,
  }) {
    const int steps = 20;
    final List<Offset> pts = List<Offset>.generate(steps, (int i) {
      final double angle = (i / steps) * math.pi * 2.0;
      final double wobble = 1.0 +
          0.11 * math.sin(angle * 3.0 + phase) +
          0.07 * math.cos(angle * 2.0 - phase * 1.4);
      return Offset(
        center.dx + math.cos(angle) * rx * wobble,
        center.dy + math.sin(angle) * ry * wobble,
      );
    });

    final Path path = Path();
    final Offset startMid = Offset(
      (pts.last.dx + pts.first.dx) / 2,
      (pts.last.dy + pts.first.dy) / 2,
    );
    path.moveTo(startMid.dx, startMid.dy);
    for (int i = 0; i < steps; i++) {
      final Offset current = pts[i];
      final Offset next = pts[(i + 1) % steps];
      final Offset mid = Offset(
        (current.dx + next.dx) / 2,
        (current.dy + next.dy) / 2,
      );
      path.quadraticBezierTo(current.dx, current.dy, mid.dx, mid.dy);
    }
    path.close();
    return path;
  }

  @override
  bool shouldRepaint(covariant _LavaLampPainter oldDelegate) {
    return oldDelegate.progress != progress;
  }
}
