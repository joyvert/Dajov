import 'package:dajov/core/theme/app_theme_provider.dart';
import 'package:flutter/painting.dart';

abstract final class DajovColors {
  static DajovThemePreset _activePreset = DajovThemePreset.electricOrange;

  static DajovThemePreset get activePreset => _activePreset;

  static void applyPreset(DajovThemePreset preset) {
    _activePreset = preset;
  }

  // Paleta dinámica según el tema elegido por el usuario
  static Color get cyan => _activePreset.primary;
  static Color get cyanBright => _activePreset.bright;
  static Color get cyanDeep => _activePreset.deep;
  static Color get petrolHighlight => _activePreset.highlight;
  static Color get glassBorder => _activePreset.glassBorder;

  static const Color petrol = Color(0xFF101013);
  static const Color petrolElevated = Color(0xFF18171C);
  static const Color petrolDark = Color(0xFF08080A);
  static const Color canvas = Color(0xFF030304);

  // Superficies translúcidas y bordes Glassmorphism
  static const Color glassFill = Color(0xCC0D0C0F);
  static const Color glassFillStrong = Color(0xEC060608);
  static const Color hairlineBorder = Color(0x1AFFFFFF);

  // Tipografía
  static const Color textPrimary = Color(0xFFFAF8F6);
  static const Color textSecondary = Color(0xFFB3AAA4);
  static const Color textMuted = Color(0xFF786F6A);

  // Estados semánticos
  static const Color success = Color(0xFF2CE5A7);
  static const Color warning = Color(0xFFFFC857);
  static const Color error = Color(0xFFFF4D6A);

  static LinearGradient get brandGradient => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: <Color>[cyan, petrol],
      );

  static LinearGradient get cyanGlowGradient => LinearGradient(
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
