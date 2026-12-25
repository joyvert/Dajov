import 'dart:math' as math;

import 'package:dajov/core/theme/dajov_colors.dart';
import 'package:material_ui/material_ui.dart';

class DajovBrandLogo extends StatelessWidget {
  const DajovBrandLogo({
    super.key,
    this.size = 36,
    this.showWordmark = true,
  });

  final double size;
  final bool showWordmark;

  @override
  Widget build(BuildContext context) {
    final Widget badge = RepaintBoundary(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(size * 0.255),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: const Color(0xFFF8607E).withValues(alpha: 0.22),
              blurRadius: size * 0.34,
              offset: Offset(-size * 0.04, size * 0.08),
            ),
            BoxShadow(
              color: const Color(0xFF9C6CFF).withValues(alpha: 0.24),
              blurRadius: size * 0.36,
              offset: Offset(size * 0.06, size * 0.08),
            ),
          ],
        ),
        child: const CustomPaint(
          painter: _DajovLogoPainter(),
        ),
      ),
    );

    if (!showWordmark) {
      return badge;
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        badge,
        const SizedBox(width: 12),
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                'DAJOV',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: DajovColors.textPrimary,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 2.0,
                    ),
              ),
              Text(
                'HD AUDIO & VIDEO',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: DajovColors.cyan,
                      fontSize: 9.5,
                      letterSpacing: 1.0,
                      fontWeight: FontWeight.w700,
                    ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _DajovLogoPainter extends CustomPainter {
  const _DajovLogoPainter();

  static const Color _goldBright = Color(0xFFFFD68E);
  static const Color _amber = Color(0xFFFF984E);
  static const Color _coral = Color(0xFFF8607E);
  static const Color _magenta = Color(0xFFDE5CC4);
  static const Color _violet = Color(0xFF9C6CFF);
  static const Color _periwinkle = Color(0xFF7E7CF6);

  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;
    final Rect fullRect = Offset.zero & size;
    final RRect squircle = RRect.fromRectAndRadius(
      fullRect,
      Radius.circular(w * 0.255),
    );

    // 1) Obsidian dark glossy glass squircle interior
    final Paint bgPaint = Paint()
      ..shader = const RadialGradient(
        center: Alignment(-0.15, -0.15),
        radius: 1.05,
        colors: <Color>[
          Color(0xFF1A1824),
          Color(0xFF0E0E15),
          Color(0xFF09090E),
        ],
        stops: <double>[0.0, 0.62, 1.0],
      ).createShader(fullRect);
    canvas.drawRRect(squircle, bgPaint);

    canvas.save();
    canvas.clipRRect(squircle);

    // Subtle diagonal curved glass reflection in upper-left
    final Path glossArc = Path()
      ..addOval(
        Rect.fromCircle(
          center: Offset(-w * 0.12, -h * 0.24),
          radius: w * 0.96,
        ),
      );
    final Paint glossPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: <Color>[
          Colors.white.withValues(alpha: 0.14),
          Colors.white.withValues(alpha: 0.04),
          Colors.transparent,
        ],
        stops: const <double>[0.0, 0.55, 1.0],
      ).createShader(fullRect);
    canvas.drawPath(glossArc, glossPaint);

    // 2) Hollow rounded Prism Play triangle + 3D crystalline facets
    final List<Offset> outerVerts = <Offset>[
      Offset(w * 0.325, h * 0.165),
      Offset(w * 0.875, h * 0.500),
      Offset(w * 0.325, h * 0.835),
    ];
    final List<Offset> innerVerts = <Offset>[
      Offset(w * 0.445, h * 0.348),
      Offset(w * 0.700, h * 0.500),
      Offset(w * 0.445, h * 0.652),
    ];

    final Path outerTri = _roundedPolygonPath(outerVerts, w * 0.115);
    final Path innerTri = _roundedPolygonPath(innerVerts, w * 0.036);
    final Path ringPath = Path()
      ..fillType = PathFillType.evenOdd
      ..addPath(outerTri, Offset.zero)
      ..addPath(innerTri, Offset.zero);

    // Soft prism ambient glow
    final Paint prismGlowPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: <Color>[_amber, _coral, _violet],
      ).createShader(fullRect)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, w * 0.065);
    canvas.drawPath(
      ringPath,
      prismGlowPaint..color = Colors.white.withValues(alpha: 0.38),
    );

    // Base rich Prism Play fill
    final Paint prismBasePaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment(-0.55, -0.65),
        end: Alignment(0.85, 0.35),
        colors: <Color>[
          _goldBright,
          _amber,
          _coral,
          _magenta,
          _violet,
        ],
        stops: <double>[0.0, 0.22, 0.48, 0.72, 1.0],
      ).createShader(fullRect);
    canvas.drawPath(ringPath, prismBasePaint);

    // Low-poly 3D crystal facets clipped to the hollow triangle frame
    canvas.save();
    canvas.clipPath(ringPath);

    // Bottom-left warm coral-rose vertical tint so bottom-left corner stays coral
    final Paint blTint = Paint()
      ..shader = RadialGradient(
        center: const Alignment(-0.32, 0.66),
        radius: 0.62,
        colors: <Color>[
          _coral.withValues(alpha: 0.65),
          Colors.transparent,
        ],
      ).createShader(fullRect);
    canvas.drawRect(fullRect, blTint);

    // Sunlit upper-outer bevel facet
    final Path topOuterFacet = Path()
      ..moveTo(w * 0.32, h * 0.16)
      ..lineTo(w * 0.88, h * 0.50)
      ..lineTo(w * 0.78, h * 0.50)
      ..lineTo(w * 0.36, h * 0.25)
      ..close();
    canvas.drawPath(
      topOuterFacet,
      Paint()..color = Colors.white.withValues(alpha: 0.18),
    );

    // Shaded inner-left vertical strip (0.405..0.445)
    canvas.drawRect(
      Rect.fromLTRB(w * 0.405, h * 0.22, w * 0.445, h * 0.78),
      Paint()..color = const Color(0xFF140D22).withValues(alpha: 0.16),
    );

    // Crystalline diamond facet on top arm
    final Path topDiamond = Path()
      ..moveTo(w * 0.445, h * 0.18)
      ..lineTo(w * 0.61, h * 0.27)
      ..lineTo(w * 0.71, h * 0.48)
      ..lineTo(w * 0.57, h * 0.43)
      ..close();
    canvas.drawPath(
      topDiamond,
      Paint()..color = Colors.white.withValues(alpha: 0.14),
    );

    // Crystalline diamond facet on bottom arm
    final Path botDiamond = Path()
      ..moveTo(w * 0.445, h * 0.82)
      ..lineTo(w * 0.61, h * 0.73)
      ..lineTo(w * 0.71, h * 0.52)
      ..lineTo(w * 0.57, h * 0.57)
      ..close();
    canvas.drawPath(
      botDiamond,
      Paint()..color = Colors.white.withValues(alpha: 0.12),
    );

    // Specular crystal ridge lines
    final Paint ridgePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.30)
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(0.7, w * 0.015)
      ..strokeCap = StrokeCap.round;

    // Vertical seam at x = 0.445 + top/bottom arm spines + right apex ridge
    canvas.drawLine(
      Offset(w * 0.445, h * 0.18),
      Offset(w * 0.445, h * 0.82),
      ridgePaint,
    );
    canvas.drawLine(
      Offset(w * 0.355, h * 0.245),
      Offset(w * 0.785, h * 0.500),
      ridgePaint,
    );
    canvas.drawLine(
      Offset(w * 0.355, h * 0.755),
      Offset(w * 0.785, h * 0.500),
      ridgePaint,
    );
    canvas.drawLine(
      Offset(w * 0.700, h * 0.500),
      Offset(w * 0.875, h * 0.500),
      ridgePaint,
    );

    canvas.restore(); // End ringPath clip

    // Thin specular rim on outer & inner triangle edges
    final Paint triRimPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.28)
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(0.65, w * 0.014);
    canvas.drawPath(outerTri, triRimPaint);
    canvas.drawPath(innerTri, triRimPaint);

    // 3) Sonic EKG / Pulse Waveform entering from the left into the hollow center
    final List<Offset> wavePts = <Offset>[
      Offset(w * 0.130, h * 0.500),
      Offset(w * 0.200, h * 0.500),
      Offset(w * 0.230, h * 0.454),
      Offset(w * 0.262, h * 0.568),
      Offset(w * 0.302, h * 0.342),
      Offset(w * 0.344, h * 0.662),
      Offset(w * 0.396, h * 0.312),
      Offset(w * 0.446, h * 0.590),
      Offset(w * 0.484, h * 0.420),
      Offset(w * 0.518, h * 0.542),
      Offset(w * 0.544, h * 0.500),
      Offset(w * 0.618, h * 0.500),
    ];
    final Path wavePath = _smoothPolylinePath(wavePts, w * 0.016);

    // Elevation shadow over the left crystal pillar
    canvas.save();
    canvas.translate(w * 0.008, h * 0.014);
    canvas.drawPath(
      wavePath,
      Paint()
        ..color = const Color(0x990A0714)
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.8, w * 0.062)
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, w * 0.025),
    );
    canvas.restore();

    final Shader waveShader = const LinearGradient(
      begin: Alignment.centerLeft,
      end: Alignment.centerRight,
      colors: <Color>[
        _amber,
        _goldBright,
        _coral,
        _violet,
        _periwinkle,
      ],
      stops: <double>[0.0, 0.28, 0.48, 0.72, 1.0],
    ).createShader(Rect.fromLTRB(w * 0.12, h * 0.28, w * 0.63, h * 0.72));

    // Soft neon bloom around the waveform
    canvas.drawPath(
      wavePath,
      Paint()
        ..shader = waveShader
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(2.0, w * 0.075)
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, w * 0.035),
    );

    // Crisp main waveform stroke
    canvas.drawPath(
      wavePath,
      Paint()
        ..shader = waveShader
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.35, w * 0.044)
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

    // Hot inner specular core of the waveform
    canvas.drawPath(
      wavePath,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.36)
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(0.65, w * 0.016)
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

    canvas.restore(); // End squircle clip

    // 4) Glowing amber -> coral -> violet squircle rim border
    final double strokeW = math.max(1.0, w * 0.032);
    final RRect borderRRect = squircle.deflate(strokeW * 0.5);
    final Paint rimPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: <Color>[
          _goldBright,
          _amber,
          _coral,
          _violet,
        ],
        stops: <double>[0.0, 0.28, 0.62, 1.0],
      ).createShader(fullRect)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeW;
    canvas.drawRRect(borderRRect, rimPaint);
  }

  static Path _roundedPolygonPath(List<Offset> pts, double radius) {
    final Path path = Path();
    final int n = pts.length;
    for (int i = 0; i < n; i++) {
      final Offset prev = pts[(i + n - 1) % n];
      final Offset curr = pts[i];
      final Offset next = pts[(i + 1) % n];

      final Offset v1 = prev - curr;
      final Offset v2 = next - curr;
      final double d1 = v1.distance;
      final double d2 = v2.distance;
      final double cut = math.min(radius, math.min(d1, d2) * 0.42);

      final Offset a = curr + v1 * (cut / math.max(d1, 1e-5));
      final Offset b = curr + v2 * (cut / math.max(d2, 1e-5));

      if (i == 0) {
        path.moveTo(a.dx, a.dy);
      } else {
        path.lineTo(a.dx, a.dy);
      }
      path.quadraticBezierTo(curr.dx, curr.dy, b.dx, b.dy);
    }
    path.close();
    return path;
  }

  static Path _smoothPolylinePath(List<Offset> pts, double radius) {
    final Path path = Path();
    if (pts.isEmpty) {
      return path;
    }
    path.moveTo(pts.first.dx, pts.first.dy);
    for (int i = 1; i < pts.length - 1; i++) {
      final Offset prev = pts[i - 1];
      final Offset curr = pts[i];
      final Offset next = pts[i + 1];

      final Offset v1 = prev - curr;
      final Offset v2 = next - curr;
      final double d1 = v1.distance;
      final double d2 = v2.distance;
      final double cut = math.min(radius, math.min(d1, d2) * 0.36);

      final Offset a = curr + v1 * (cut / math.max(d1, 1e-5));
      final Offset b = curr + v2 * (cut / math.max(d2, 1e-5));

      path.lineTo(a.dx, a.dy);
      path.quadraticBezierTo(curr.dx, curr.dy, b.dx, b.dy);
    }
    path.lineTo(pts.last.dx, pts.last.dy);
    return path;
  }

  @override
  bool shouldRepaint(covariant _DajovLogoPainter oldDelegate) => false;
}
