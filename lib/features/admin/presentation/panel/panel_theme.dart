import 'package:material_ui/material_ui.dart';

/// The admin panel's palette (see DESIGN.md), the same family as the till:
/// graphite for the sidebar and the main buttons, a neutral grey canvas, and
/// one colour, green, for whatever is selected, focused or worth a glance
/// (the numbers). Kept apart
/// from the app theme so the till's look does not change.
///
/// Every text colour here clears WCAG AA (4.5:1) on white, on [canvas] and on
/// its own 12% tint, which is what a `Pill` draws.
abstract final class PanelColors {
  static const sidebar = Color(0xFF262B33);
  static const sidebarText = Color(0xFFE9ECEF);
  static const sidebarMuted = Color(0xFF9AA3AE);
  static const accent = Color(0xFF00704C);
  static const accentSoft = Color(0xFFE0F2EA);

  static const canvas = Color(0xFFF3F4F6);
  static const card = Color(0xFFFFFFFF);
  static const border = Color(0xFFDDE1E6);
  static const text = Color(0xFF1F2328);
  static const muted = Color(0xFF5B6470);
  static const primary = Color(0xFF2F3640);

  static const success = Color(0xFF276A2B);
  static const warning = Color(0xFF8A5300);
  static const danger = Color(0xFFB3261E);
}

/// The app theme, restyled for the panel: compact white surfaces, filled
/// inputs, graphite buttons, green focus and selection, and tabular figures so
/// columns of money line up.
ThemeData panelTheme(ThemeData base) {
  final scheme = base.colorScheme.copyWith(
    primary: PanelColors.primary,
    onPrimary: Colors.white,
    primaryContainer: PanelColors.accentSoft,
    onPrimaryContainer: PanelColors.text,
    secondary: PanelColors.accent,
    onSecondary: Colors.white,
    // The app theme underneath is brown; every role a panel widget can
    // reach (segmented buttons, chips, menus) is set here so none leaks.
    secondaryContainer: PanelColors.accentSoft,
    onSecondaryContainer: PanelColors.text,
    tertiary: PanelColors.accent,
    surfaceContainerHighest: PanelColors.canvas,
    surface: PanelColors.card,
    onSurface: PanelColors.text,
    onSurfaceVariant: PanelColors.muted,
    outline: PanelColors.border,
    outlineVariant: PanelColors.border,
    error: PanelColors.danger,
  );
  final radius = BorderRadius.circular(8);
  return base.copyWith(
    // Compact only where a mouse drives it; touch keeps 48 px targets.
    visualDensity: VisualDensity.adaptivePlatformDensity,
    textTheme: base.textTheme.apply(
      bodyColor: PanelColors.text,
      displayColor: PanelColors.text,
    ),
    colorScheme: scheme,
    scaffoldBackgroundColor: PanelColors.canvas,
    dividerColor: PanelColors.border,
    dividerTheme: const DividerThemeData(
      color: PanelColors.border,
      space: 1,
      thickness: 1,
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: PanelColors.accent,
        shape: RoundedRectangleBorder(borderRadius: radius),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: PanelColors.primary,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: radius),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: PanelColors.primary,
        side: const BorderSide(color: PanelColors.border),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: radius),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: const Color(0xFFF7F8FA),
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      border: OutlineInputBorder(
        borderRadius: radius,
        borderSide: const BorderSide(color: PanelColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: radius,
        borderSide: const BorderSide(color: PanelColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: radius,
        borderSide: const BorderSide(color: PanelColors.accent, width: 1.5),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: PanelColors.card,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: PanelColors.card,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: radius),
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: PanelColors.accent,
    ),
    checkboxTheme: CheckboxThemeData(
      fillColor: WidgetStateProperty.resolveWith(
        (states) =>
            states.contains(WidgetState.selected) ? PanelColors.accent : null,
      ),
    ),
    listTileTheme: const ListTileThemeData(
      iconColor: PanelColors.muted,
      textColor: PanelColors.text,
    ),
  );
}
