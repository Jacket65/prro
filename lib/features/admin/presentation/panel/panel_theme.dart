import 'package:material_ui/material_ui.dart';

/// The admin panel's palette: an espresso sidebar over a warm light canvas,
/// with a caramel accent. Kept apart from the app theme so the till's look
/// does not change.
abstract final class PanelColors {
  static const sidebar = Color(0xFF2B1D17);
  static const sidebarText = Color(0xFFEDE3DC);
  static const sidebarMuted = Color(0xFFA39087);
  static const accent = Color(0xFFC8875A);

  static const canvas = Color(0xFFF6F2EE);
  static const card = Color(0xFFFFFFFF);
  static const border = Color(0xFFE9E0D9);
  static const text = Color(0xFF2B1D17);
  static const muted = Color(0xFF7A6A60);
  static const primary = Color(0xFF6F4E37);

  static const success = Color(0xFF2E7D32);
  static const warning = Color(0xFFB26A00);
  static const danger = Color(0xFFB3261E);
}

/// The app theme, restyled for the panel: white cards, filled inputs and
/// rounded buttons in the coffee colour.
ThemeData panelTheme(ThemeData base) {
  final scheme = base.colorScheme.copyWith(
    primary: PanelColors.primary,
    onPrimary: Colors.white,
    primaryContainer: const Color(0xFFF1E4DA),
    onPrimaryContainer: PanelColors.text,
    secondary: PanelColors.accent,
    surface: PanelColors.card,
    onSurface: PanelColors.text,
    onSurfaceVariant: PanelColors.muted,
    outline: PanelColors.border,
    outlineVariant: PanelColors.border,
    error: PanelColors.danger,
  );
  final radius = BorderRadius.circular(10);
  return base.copyWith(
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
        foregroundColor: PanelColors.primary,
        shape: RoundedRectangleBorder(borderRadius: radius),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: PanelColors.primary,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: radius),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: PanelColors.primary,
        side: const BorderSide(color: PanelColors.border),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: radius),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: const Color(0xFFFAF7F4),
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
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
        borderSide: const BorderSide(color: PanelColors.primary, width: 1.5),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: PanelColors.card,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: PanelColors.card,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: radius),
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
    listTileTheme: const ListTileThemeData(
      iconColor: PanelColors.muted,
      textColor: PanelColors.text,
    ),
  );
}
