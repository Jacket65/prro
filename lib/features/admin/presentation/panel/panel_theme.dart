import 'package:material_ui/material_ui.dart';

/// The admin panel's palette: espresso for the sidebar and the main buttons,
/// a warm light canvas, and one unexpected colour, a deep mint, for whatever
/// is selected, focused or worth a glance (the numbers). Kept apart from the
/// app theme so the till's look does not change.
abstract final class PanelColors {
  static const sidebar = Color(0xFF241813);
  static const sidebarText = Color(0xFFEDE3DC);
  static const sidebarMuted = Color(0xFF9C8A80);
  static const accent = Color(0xFF0F8A7A);
  static const accentSoft = Color(0xFFE2F2EF);

  static const canvas = Color(0xFFF5F2EF);
  static const card = Color(0xFFFFFFFF);
  static const border = Color(0xFFE8E1DB);
  static const text = Color(0xFF241813);
  static const muted = Color(0xFF7A6A60);
  static const primary = Color(0xFF3A2A22);

  static const success = Color(0xFF2E7D32);
  static const warning = Color(0xFFB26A00);
  static const danger = Color(0xFFB3261E);
}

/// The app theme, restyled for the panel: compact white surfaces, filled
/// inputs, espresso buttons, mint focus and selection, and tabular figures so
/// columns of money line up.
ThemeData panelTheme(ThemeData base) {
  final scheme = base.colorScheme.copyWith(
    primary: PanelColors.primary,
    onPrimary: Colors.white,
    primaryContainer: PanelColors.accentSoft,
    onPrimaryContainer: PanelColors.text,
    secondary: PanelColors.accent,
    surface: PanelColors.card,
    onSurface: PanelColors.text,
    onSurfaceVariant: PanelColors.muted,
    outline: PanelColors.border,
    outlineVariant: PanelColors.border,
    error: PanelColors.danger,
  );
  final radius = BorderRadius.circular(8);
  return base.copyWith(
    visualDensity: VisualDensity.compact,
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
      fillColor: const Color(0xFFFAF7F4),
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
