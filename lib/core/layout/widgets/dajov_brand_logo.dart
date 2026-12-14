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
          borderRadius: BorderRadius.circular(size * 0.28),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: <Color>[
              DajovColors.petrolElevated,
              DajovColors.petrolDark,
            ],
          ),
          border: Border.all(
            color: DajovColors.cyan.withValues(alpha: 0.45),
            width: 1.1,
          ),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: DajovColors.cyan.withValues(alpha: 0.24),
              blurRadius: 14,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: CustomPaint(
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
  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;
    final Offset center = Offset(w * 0.46, h * 0.5);

    final Paint prismPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: <Color>[DajovColors.cyanBright, DajovColors.cyanDeep],
      ).createShader(Rect.fromLTWH(0, 0, w, h))
      ..style = PaintingStyle.fill;

    final Path triangle = Path()
      ..moveTo(w * 0.30, h * 0.27)
      ..lineTo(w * 0.65, h * 0.50)
      ..lineTo(w * 0.30, h * 0.73)
      ..close();

    canvas.drawPath(triangle, prismPaint);

    final Paint wavePaint = Paint()
      ..color = DajovColors.cyanBright.withValues(alpha: 0.85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.6, w * 0.055)
      ..strokeCap = StrokeCap.round;

    final Rect innerArc = Rect.fromCircle(center: center, radius: w * 0.28);
    canvas.drawArc(innerArc, -math.pi * 0.25, math.pi * 0.5, false, wavePaint);

    final Paint outerWavePaint = Paint()
      ..color = DajovColors.cyan.withValues(alpha: 0.45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.4, w * 0.045)
      ..strokeCap = StrokeCap.round;

    final Rect outerArc = Rect.fromCircle(center: center, radius: w * 0.38);
    canvas.drawArc(
      outerArc,
      -math.pi * 0.28,
      math.pi * 0.56,
      false,
      outerWavePaint,
    );
  }

  @override
  bool shouldRepaint(covariant _DajovLogoPainter oldDelegate) => false;
}
