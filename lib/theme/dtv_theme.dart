import 'dart:ui';
import 'package:flutter/material.dart';

class DtvColors {
  // Light: Modern Minimalist Clear Daylight (Apple TV inspired)
  static const lightCanvas = Color(0xFFF5F6F9);
  static const lightSurface = Color(0xFFFFFFFF);
  static const lightSurfaceSoft = Color(0xFFEEF1F6);
  static const lightInk = Color(0xFF0F172A);
  static const lightMuted = Color(0xFF64748B);
  static const lightAccent = Color(0xFF16A34A);

  // Dark: Apple TV Midnight Obsidian
  static const darkCanvas = Color(0xFF090B10);
  static const darkSurface = Color(0xFF131720);
  static const darkSurfaceSoft = Color(0xFF1B2130);
  static const darkInk = Color(0xFFF8FAFC);
  static const darkMuted = Color(0xFF94A3B8);
  static const darkAccent = Color(0xFFA3E635);

  static const liveRed = Color(0xFFFF3B5C);
}

class DtvTheme {
  static ThemeData light() {
    const scheme = ColorScheme.light(
      primary: DtvColors.lightAccent,
      onPrimary: Colors.white,
      secondary: Color(0xFF0EA5E9),
      surface: DtvColors.lightSurface,
      onSurface: DtvColors.lightInk,
      surfaceContainerLowest: Colors.white,
      surfaceContainerLow: Color(0xFFF8FAFC),
      surfaceContainer: DtvColors.lightSurfaceSoft,
      surfaceContainerHigh: Color(0xFFE5EAF2),
      surfaceContainerHighest: Color(0xFFDCE3EE),
      outlineVariant: Color(0x140F172A),
    );
    return _base(scheme, DtvColors.lightCanvas, DtvColors.lightInk, DtvColors.lightMuted);
  }

  static ThemeData dark() {
    const scheme = ColorScheme.dark(
      primary: DtvColors.darkAccent,
      onPrimary: Color(0xFF0B0F06),
      secondary: Color(0xFF38BDF8),
      surface: DtvColors.darkSurface,
      onSurface: DtvColors.darkInk,
      surfaceContainerLowest: Color(0xFF0D1017),
      surfaceContainerLow: DtvColors.darkSurface,
      surfaceContainer: Color(0xFF171C28),
      surfaceContainerHigh: DtvColors.darkSurfaceSoft,
      surfaceContainerHighest: Color(0xFF232B3D),
      outlineVariant: Color(0x18FFFFFF),
    );
    return _base(scheme, DtvColors.darkCanvas, DtvColors.darkInk, DtvColors.darkMuted);
  }

  static ThemeData _base(
    ColorScheme scheme,
    Color canvas,
    Color ink,
    Color muted,
  ) {
    final isDark = scheme.brightness == Brightness.dark;
    return ThemeData(
      useMaterial3: true,
      brightness: scheme.brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: canvas,
      splashFactory: InkSparkle.splashFactory,
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        foregroundColor: ink,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: scheme.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(
            color: isDark
                ? Colors.white.withAlpha(18)
                : Colors.black.withAlpha(12),
          ),
        ),
      ),
      textTheme: TextTheme(
        headlineMedium: TextStyle(
          fontSize: 28,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.7,
          color: ink,
        ),
        headlineSmall: TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.5,
          color: ink,
        ),
        titleLarge: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
          color: ink,
        ),
        titleMedium: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.2,
          color: ink,
        ),
        bodyMedium: TextStyle(
          fontSize: 14,
          height: 1.4,
          color: ink,
        ),
        bodySmall: TextStyle(
          fontSize: 12,
          height: 1.35,
          color: muted,
        ),
        labelLarge: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: ink,
        ),
        labelMedium: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: muted,
        ),
      ),
      dividerTheme: DividerThemeData(
        color: isDark ? Colors.white.withAlpha(16) : Colors.black.withAlpha(12),
        thickness: 0.7,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
    );
  }
}

/// Frosted glass container inspired by Apple TV / visionOS clear surfaces.
class GlassSurface extends StatelessWidget {
  const GlassSurface({
    super.key,
    required this.child,
    this.borderRadius = const BorderRadius.all(Radius.circular(24)),
    this.blur = 22,
    this.padding,
    this.color,
    this.borderColor,
    this.shadow = true,
  });

  final Widget child;
  final BorderRadius borderRadius;
  final double blur;
  final EdgeInsetsGeometry? padding;
  final Color? color;
  final Color? borderColor;
  final bool shadow;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fill = color ??
        (isDark
            ? const Color(0xFF151924).withAlpha(204)
            : Colors.white.withAlpha(218));
    final stroke = borderColor ??
        (isDark ? Colors.white.withAlpha(26) : Colors.black.withAlpha(16));

    return Container(
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        boxShadow: shadow
            ? [
                BoxShadow(
                  color: Colors.black.withAlpha(isDark ? 95 : 22),
                  blurRadius: 28,
                  offset: const Offset(0, 12),
                ),
              ]
            : null,
      ),
      child: ClipRRect(
        borderRadius: borderRadius,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
          child: Container(
            padding: padding,
            decoration: BoxDecoration(
              color: fill,
              borderRadius: borderRadius,
              border: Border.all(color: stroke, width: 0.9),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}
