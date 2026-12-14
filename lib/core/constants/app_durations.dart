import 'package:flutter/animation.dart';

abstract final class AppDurations {
  static const Duration instant = Duration(milliseconds: 120);
  static const Duration fast = Duration(milliseconds: 180);
  static const Duration normal = Duration(milliseconds: 280);
  static const Duration sheet = Duration(milliseconds: 340);
  static const Duration ambient = Duration(milliseconds: 750);

  static const Curve curveStandard = Curves.easeOutCubic;
  static const Curve curveEmphasized = Curves.easeInOutCubicEmphasized;
}
