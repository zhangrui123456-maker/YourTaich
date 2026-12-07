import 'package:flutter/material.dart';

class AccentPreset {
  final String id;
  final String zh;
  final String en;
  final Color color;
  const AccentPreset(this.id, this.zh, this.en, this.color);
}

class Accents {
  static const mist = AccentPreset('mist', '雾蓝', 'Mist', Color(0xFF4B67B4));
  static const celadon = AccentPreset('celadon', '黛青', 'Celadon', Color(0xFF2F6F6A));
  static const dusk = AccentPreset('dusk', '暮紫', 'Dusk', Color(0xFF7C5CFF));
  static const turquoise = AccentPreset('turquoise', '松石', 'Turquoise', Color(0xFF2AA79B));
  static const amber = AccentPreset('amber', '琥珀', 'Amber', Color(0xFFC98A3E));
  static const graphite = AccentPreset('graphite', '石墨', 'Graphite', Color(0xFF68707E));

  static const list = [mist, celadon, dusk, turquoise, amber, graphite];

  static AccentPreset byId(String id) =>
      list.firstWhere((a) => a.id == id, orElse: () => mist);
}

class AppTheme {
  static const double radius = 22;

  static ThemeData build(String accentId, Brightness brightness) {
    final accent = Accents.byId(accentId);
    final dark = brightness == Brightness.dark;

    final background = dark ? const Color(0xFF12141B) : const Color(0xFFF3F4FB);
    final surface = dark ? const Color(0xFF1C1F2A) : const Color(0xFFFFFFFF);
    final surfaceHigh = dark ? const Color(0xFF262B38) : const Color(0xFFEDEFF8);
    final foreground = dark ? const Color(0xFFE8EAF2) : const Color(0xFF1B2030);
    final muted = dark ? const Color(0xFF9AA0B4) : const Color(0xFF7C8196);
    final border = dark ? const Color(0xFF2C3140) : const Color(0xFFE4E7F2);

    final scheme = ColorScheme(
      brightness: brightness,
      primary: accent.color,
      onPrimary: Colors.white,
      primaryContainer: dark
          ? Color.alphaBlend(accent.color.withValues(alpha: 0.22), background)
          : Color.alphaBlend(accent.color.withValues(alpha: 0.14), background),
      onPrimaryContainer: dark ? Colors.white : accent.color,
      secondary: dark ? const Color(0xFF9FB0D8) : const Color(0xFF48587E),
      onSecondary: Colors.white,
      error: const Color(0xFFD9534F),
      onError: Colors.white,
      surface: surface,
      onSurface: foreground,
      surfaceContainerHighest: surfaceHigh,
      outline: border,
      outlineVariant: border,
    );

    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: background,
      canvasColor: background,
      splashFactory: InkSparkle.splashFactory,
      visualDensity: VisualDensity.standard,
    );

    final text = base.textTheme.copyWith(
      displaySmall: base.textTheme.displaySmall?.copyWith(
        fontSize: 30,
        height: 1.18,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.6,
        color: foreground,
      ),
      headlineSmall: base.textTheme.headlineSmall?.copyWith(
        fontSize: 23,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.3,
        color: foreground,
      ),
      titleLarge: base.textTheme.titleLarge?.copyWith(
        fontSize: 19,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.2,
        color: foreground,
      ),
      titleMedium: base.textTheme.titleMedium?.copyWith(
        fontSize: 15.5,
        fontWeight: FontWeight.w600,
        color: foreground,
      ),
      bodyLarge: base.textTheme.bodyLarge?.copyWith(
        fontSize: 16,
        height: 1.5,
        color: foreground,
      ),
      bodyMedium: base.textTheme.bodyMedium?.copyWith(
        fontSize: 14.5,
        height: 1.55,
        color: muted,
      ),
      labelLarge: base.textTheme.labelLarge?.copyWith(
        fontSize: 15,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.1,
      ),
    );

    return base.copyWith(
      textTheme: text,
      appBarTheme: AppBarTheme(
        backgroundColor: background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: text.titleLarge,
        iconTheme: IconThemeData(color: foreground, size: 22),
      ),
      dividerTheme: DividerThemeData(color: border, thickness: 0.7, space: 1),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: accent.color,
          foregroundColor: Colors.white,
          minimumSize: const Size.fromHeight(52),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          textStyle: text.labelLarge?.copyWith(fontSize: 16, color: Colors.white),
          elevation: 0,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: foreground,
          minimumSize: const Size.fromHeight(50),
          side: BorderSide(color: border),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          textStyle: text.labelLarge,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: accent.color,
          textStyle: text.labelLarge,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surfaceHigh,
        hintStyle: text.bodyMedium,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: accent.color, width: 1.4),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? accent.color : null,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected)
              ? accent.color.withValues(alpha: 0.35)
              : null,
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        modalBackgroundColor: surface,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        ),
        showDragHandle: true,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: dark ? const Color(0xFF262C38) : const Color(0xFF2C3038),
        contentTextStyle: TextStyle(color: Colors.white, fontSize: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: PredictiveBackPageTransitionsBuilder(),
        },
      ),
    );
  }
}

/// A soft, theme-aware surface used by the native shell (onboarding cards,
/// settings groups, the floating handle).
class ShellSurface extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color;
  final double radius;
  final Border? border;
  const ShellSurface({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.color,
    this.radius = AppTheme.radius,
    this.border,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(radius),
        border: border ??
            Border.all(
              color: theme.colorScheme.outline.withValues(alpha: dark ? 0.55 : 0.75),
            ),
        boxShadow: dark
            ? null
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.04),
                  blurRadius: 24,
                  offset: const Offset(0, 8),
                ),
              ],
      ),
      child: child,
    );
  }
}
