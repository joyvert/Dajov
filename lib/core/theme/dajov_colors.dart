import 'package:flutter/painting.dart';

abstract final class DajovColors {
  // Paleta principal: Naranja Eléctrico + Negro Profundo
  static const Color cyan = Color(0xFFFF5E00);
  static const Color cyanBright = Color(0xFFFF9248);
  static const Color cyanDeep = Color(0xFFD94400);

  static const Color petrol = Color(0xFF101013);
  static const Color petrolElevated = Color(0xFF18171C);
  static const Color petrolHighlight = Color(0xFF281F1B);
  static const Color petrolDark = Color(0xFF08080A);
  static const Color canvas = Color(0xFF030304);

  // Superficies translúcidas y bordes Glassmorphism
  static const Color glassFill = Color(0xCC0D0C0F);
  static const Color glassFillStrong = Color(0xEC060608);
  static const Color glassBorder = Color(0x42FF5E00);
  static const Color hairlineBorder = Color(0x1AFFFFFF);

  // Tipografía
  static const Color textPrimary = Color(0xFFFAF8F6);
  static const Color textSecondary = Color(0xFFB3AAA4);
  static const Color textMuted = Color(0xFF786F6A);

  // Estados semánticos
  static const Color success = Color(0xFF2CE5A7);
  static const Color warning = Color(0xFFFFC857);
  static const Color error = Color(0xFFFF4D6A);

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
        dominant.withValues(alpha: 0.46),
        accent.withValues(alpha: 0.16),
        canvas,
      ],
      stops: const <double>[0.0, 0.45, 1.0],
    );
  }
}
