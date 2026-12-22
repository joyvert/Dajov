import 'dart:ui';

import 'package:dajov/core/theme/dajov_colors.dart';
import 'package:material_ui/material_ui.dart';

@immutable
class GlassStyle {
  const GlassStyle({
    this.blurSigma = 18.0,
    this.tintColor = DajovColors.glassFill,
    this.borderColor,
    this.borderWidth = 1.0,
    this.borderRadius = const BorderRadius.all(Radius.circular(20)),
    this.boxShadow = const <BoxShadow>[
      BoxShadow(
        color: Color(0x4D000000),
        blurRadius: 24,
        offset: Offset(0, 10),
      ),
    ],
  });

  static const GlassStyle panel = GlassStyle(
    blurSigma: 0.0,
    tintColor: Color(0xDC0E0D12),
    borderWidth: 1.0,
    borderRadius: BorderRadius.all(Radius.circular(20)),
    boxShadow: <BoxShadow>[
      BoxShadow(
        color: Color(0x38000000),
        blurRadius: 16,
        offset: Offset(0, 6),
      ),
    ],
  );

  static const GlassStyle pill = GlassStyle(
    blurSigma: 10.0,
    tintColor: DajovColors.glassFillStrong,
    borderWidth: 1.0,
    borderRadius: BorderRadius.all(Radius.circular(28)),
  );

  static const GlassStyle dock = GlassStyle(
    blurSigma: 14.0,
    tintColor: DajovColors.glassFillStrong,
    borderColor: DajovColors.hairlineBorder,
    borderWidth: 1.0,
    borderRadius: BorderRadius.zero,
    boxShadow: <BoxShadow>[
      BoxShadow(
        color: Color(0x66000000),
        blurRadius: 28,
        offset: Offset(0, -6),
      ),
    ],
  );

  final double blurSigma;
  final Color tintColor;
  final Color? borderColor;
  final double borderWidth;
  final BorderRadius borderRadius;
  final List<BoxShadow> boxShadow;

  Color get resolvedBorderColor => borderColor ?? DajovColors.glassBorder;
}

class DajovGlassContainer extends StatelessWidget {
  const DajovGlassContainer({
    super.key,
    required this.child,
    this.style = GlassStyle.panel,
    this.padding = EdgeInsets.zero,
    this.width,
    this.height,
  });

  const DajovGlassContainer.panel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.width,
    this.height,
  }) : style = GlassStyle.panel;

  const DajovGlassContainer.pill({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
    this.width,
    this.height,
  }) : style = GlassStyle.pill;

  const DajovGlassContainer.dock({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
    this.width,
    this.height,
  }) : style = GlassStyle.dock;

  final Widget child;
  final GlassStyle style;
  final EdgeInsetsGeometry padding;
  final double? width;
  final double? height;

  @override
  Widget build(BuildContext context) {
    final Widget decorated = DecoratedBox(
      decoration: BoxDecoration(
        color: style.tintColor,
        borderRadius: style.borderRadius,
        border: Border.all(
          color: style.resolvedBorderColor,
          width: style.borderWidth,
        ),
        boxShadow: style.boxShadow,
      ),
      child: Padding(
        padding: padding,
        child: child,
      ),
    );

    final Widget surface = ClipRRect(
      borderRadius: style.borderRadius,
      child: style.blurSigma > 0.0
          ? BackdropFilter(
              filter: ImageFilter.blur(
                sigmaX: style.blurSigma,
                sigmaY: style.blurSigma,
              ),
              child: decorated,
            )
          : decorated,
    );

    if (width != null || height != null) {
      return RepaintBoundary(
        child: SizedBox(
          width: width,
          height: height,
          child: surface,
        ),
      );
    }

    return RepaintBoundary(child: surface);
  }
}
