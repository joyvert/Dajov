import 'package:dajov/core/theme/dajov_colors.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

abstract final class DajovTypography {
  static TextTheme get darkTextTheme {
    final TextTheme base = ThemeData.dark().textTheme;

    TextStyle display(
      TextStyle? style, {
      required FontWeight fontWeight,
      double? letterSpacing,
    }) {
      return GoogleFonts.plusJakartaSans(
        textStyle: style,
        color: DajovColors.textPrimary,
        fontWeight: fontWeight,
        letterSpacing: letterSpacing,
      );
    }

    TextStyle body(
      TextStyle? style, {
      required Color color,
      required FontWeight fontWeight,
      double? height,
      double? letterSpacing,
    }) {
      return GoogleFonts.inter(
        textStyle: style,
        color: color,
        fontWeight: fontWeight,
        height: height,
        letterSpacing: letterSpacing,
      );
    }

    return TextTheme(
      displayLarge: display(
        base.displayLarge,
        fontWeight: FontWeight.w800,
        letterSpacing: -1.1,
      ),
      displayMedium: display(
        base.displayMedium,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.8,
      ),
      headlineLarge: display(
        base.headlineLarge,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.6,
      ),
      headlineMedium: display(
        base.headlineMedium,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.4,
      ),
      headlineSmall: display(
        base.headlineSmall,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.25,
      ),
      titleLarge: display(
        base.titleLarge,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.2,
      ),
      titleMedium: display(
        base.titleMedium,
        fontWeight: FontWeight.w600,
      ),
      titleSmall: GoogleFonts.plusJakartaSans(
        textStyle: base.titleSmall,
        color: DajovColors.textSecondary,
        fontWeight: FontWeight.w600,
      ),
      bodyLarge: body(
        base.bodyLarge,
        color: DajovColors.textPrimary,
        fontWeight: FontWeight.w400,
        height: 1.45,
      ),
      bodyMedium: body(
        base.bodyMedium,
        color: DajovColors.textSecondary,
        fontWeight: FontWeight.w400,
        height: 1.4,
      ),
      bodySmall: body(
        base.bodySmall,
        color: DajovColors.textMuted,
        fontWeight: FontWeight.w400,
      ),
      labelLarge: body(
        base.labelLarge,
        color: DajovColors.textPrimary,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.1,
      ),
      labelMedium: body(
        base.labelMedium,
        color: DajovColors.textSecondary,
        fontWeight: FontWeight.w500,
        letterSpacing: 0.2,
      ),
      labelSmall: body(
        base.labelSmall,
        color: DajovColors.textMuted,
        fontWeight: FontWeight.w500,
        letterSpacing: 0.3,
      ),
    );
  }

  static TextStyle tabularTimestamp(TextStyle base) {
    return base.copyWith(
      fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
    );
  }
}
