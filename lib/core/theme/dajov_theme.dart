import 'package:dajov/core/theme/dajov_colors.dart';
import 'package:dajov/core/theme/dajov_typography.dart';
import 'package:material_ui/material_ui.dart';

@immutable
class DajovThemeExtension extends ThemeExtension<DajovThemeExtension> {
  const DajovThemeExtension({
    required this.canvasColor,
    required this.petrolSurface,
    required this.petrolElevated,
    required this.cyanAccent,
    required this.glassPanelTint,
    required this.glassDockTint,
    required this.glassBorder,
  });

  final Color canvasColor;
  final Color petrolSurface;
  final Color petrolElevated;
  final Color cyanAccent;
  final Color glassPanelTint;
  final Color glassDockTint;
  final Color glassBorder;

  static DajovThemeExtension get dark => DajovThemeExtension(
        canvasColor: DajovColors.canvas,
        petrolSurface: DajovColors.petrol,
        petrolElevated: DajovColors.petrolElevated,
        cyanAccent: DajovColors.cyan,
        glassPanelTint: DajovColors.glassFill,
        glassDockTint: DajovColors.glassFillStrong,
        glassBorder: DajovColors.glassBorder,
      );

  @override
  DajovThemeExtension copyWith({
    Color? canvasColor,
    Color? petrolSurface,
    Color? petrolElevated,
    Color? cyanAccent,
    Color? glassPanelTint,
    Color? glassDockTint,
    Color? glassBorder,
  }) {
    return DajovThemeExtension(
      canvasColor: canvasColor ?? this.canvasColor,
      petrolSurface: petrolSurface ?? this.petrolSurface,
      petrolElevated: petrolElevated ?? this.petrolElevated,
      cyanAccent: cyanAccent ?? this.cyanAccent,
      glassPanelTint: glassPanelTint ?? this.glassPanelTint,
      glassDockTint: glassDockTint ?? this.glassDockTint,
      glassBorder: glassBorder ?? this.glassBorder,
    );
  }

  @override
  DajovThemeExtension lerp(
    covariant ThemeExtension<DajovThemeExtension>? other,
    double t,
  ) {
    if (other is! DajovThemeExtension) {
      return this;
    }
    return DajovThemeExtension(
      canvasColor: Color.lerp(canvasColor, other.canvasColor, t) ?? canvasColor,
      petrolSurface:
          Color.lerp(petrolSurface, other.petrolSurface, t) ?? petrolSurface,
      petrolElevated:
          Color.lerp(petrolElevated, other.petrolElevated, t) ?? petrolElevated,
      cyanAccent: Color.lerp(cyanAccent, other.cyanAccent, t) ?? cyanAccent,
      glassPanelTint:
          Color.lerp(glassPanelTint, other.glassPanelTint, t) ?? glassPanelTint,
      glassDockTint:
          Color.lerp(glassDockTint, other.glassDockTint, t) ?? glassDockTint,
      glassBorder: Color.lerp(glassBorder, other.glassBorder, t) ?? glassBorder,
    );
  }
}

abstract final class DajovTheme {
  static ThemeData get dark {
    final ColorScheme scheme = ColorScheme.dark(
      primary: DajovColors.cyan,
      onPrimary: DajovColors.petrolDark,
      primaryContainer: DajovColors.petrolElevated,
      onPrimaryContainer: DajovColors.cyanBright,
      secondary: DajovColors.petrolHighlight,
      onSecondary: DajovColors.textPrimary,
      surface: DajovColors.petrol,
      onSurface: DajovColors.textPrimary,
      onSurfaceVariant: DajovColors.textSecondary,
      outline: DajovColors.glassBorder,
      error: DajovColors.error,
      onError: DajovColors.textPrimary,
    );

    final TextTheme textTheme = DajovTypography.darkTextTheme;

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme,
      scaffoldBackgroundColor: DajovColors.canvas,
      textTheme: textTheme,
      dividerColor: DajovColors.hairlineBorder,
      splashColor: DajovColors.cyan.withValues(alpha: 0.12),
      highlightColor: DajovColors.cyan.withValues(alpha: 0.08),
      iconTheme: const IconThemeData(
        color: DajovColors.textPrimary,
        size: 22,
      ),
      cardTheme: CardThemeData(
        color: DajovColors.petrol,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.all(Radius.circular(20)),
          side: BorderSide(color: DajovColors.glassBorder),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: DajovColors.petrolDark,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.all(Radius.circular(24)),
          side: BorderSide(color: DajovColors.glassBorder),
        ),
      ),
      sliderTheme: SliderThemeData(
        trackHeight: 3.5,
        activeTrackColor: DajovColors.cyan,
        inactiveTrackColor: DajovColors.textPrimary.withValues(alpha: 0.16),
        thumbColor: DajovColors.cyanBright,
        overlayColor: DajovColors.cyan.withValues(alpha: 0.18),
        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
        overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: DajovColors.petrolDark.withValues(alpha: 0.8),
        hintStyle: textTheme.bodyMedium?.copyWith(color: DajovColors.textMuted),
        prefixIconColor: DajovColors.cyan,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: DajovColors.hairlineBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: DajovColors.hairlineBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: DajovColors.cyan, width: 1.4),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: DajovColors.petrolDark,
        selectedColor: DajovColors.cyan.withValues(alpha: 0.18),
        side: const BorderSide(color: DajovColors.hairlineBorder),
        labelStyle: textTheme.labelMedium,
        secondaryLabelStyle: textTheme.labelMedium?.copyWith(
          color: DajovColors.cyanBright,
          fontWeight: FontWeight.w600,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: DajovColors.petrolElevated,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: DajovColors.glassBorder),
        ),
        textStyle: textTheme.labelSmall?.copyWith(
          color: DajovColors.textPrimary,
        ),
      ),
      extensions: <ThemeExtension<dynamic>>[
        DajovThemeExtension.dark,
      ],
    );
  }
}
