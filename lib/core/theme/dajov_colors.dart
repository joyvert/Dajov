import 'package:flutter/painting.dart';

abstract final class DajovColors {
  // Paleta principal: Azul Eléctrico + Negro Profundo
  static const Color cyan = Color(0xFF257BFF);
  static const Color cyanBright = Color(0xFF63A8FF);
  static const Color cyanDeep = Color(0xFF0E4CE0);

  static const Color petrol = Color(0xFF0E1322);
  static const Color petrolElevated = Color(0xFF151D33);
  static const Color petrolHighlight = Color(0xFF1E2A4A);
  static const Color petrolDark = Color(0xFF080A12);
  static const Color canvas = Color(0xFF030408);

  // Superficies translúcidas y bordes Glassmorphism
  static const Color glassFill = Color(0xCC0B0F1C);
  static const Color glassFillStrong = Color(0xE8060810);
  static const Color glassBorder = Color(0x3D257BFF);
  static const Color hairlineBorder = Color(0x1AFFFFFF);

  // Tipografía
  static const Color textPrimary = Color(0xFFF4F7FF);
  static const Color textSecondary = Color(0xFF9BA8C4);
  static const Color textMuted = Color(0xFF607090);

  // Estados semánticos
  static const Color success = Color(0xFF2CE5A7);
  static const Color warning = Color(0xFFFFC857);
  static const Color error = Color(0xFFFF5C7A);

  static const LinearGradient brandGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: <Color>[cyan, petrol],
  );

  static const LinearGradient cyanGlowGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: <Color>[cyanBright, cyan],
  );

  static LinearGradient ambientCanvasGradient({
    required Color dominant,
    required Color accent,
  }) {
    return LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: <Color>[
        dominant.withValues(alpha: 0.44),
        accent.withValues(alpha: 0.16),
        canvas,
      ],
      stops: const <double>[0.0, 0.45, 1.0],
    );
  }
}
