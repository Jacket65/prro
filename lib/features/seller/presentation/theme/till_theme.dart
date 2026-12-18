import 'package:material_ui/material_ui.dart';

/// The till's palette. Direction, roles and contrast figures live in
/// `DESIGN.md` (section «Каса»); the till uses these instead of `Colors.*`.
abstract final class TillColors {
  /// App bar: the dark slate band that holds who and which shift.
  static const bar = Color(0xFF262B33);

  /// Secondary text on [bar].
  static const onBarMuted = Color(0xFFC9CED6);

  /// Work surface behind the catalog: neutral grey, so white tiles and the
  /// green pay button are the only things that stand out.
  static const canvas = Color(0xFFE6E8EB);

  /// The check column, dialogs and menus.
  static const paper = Color(0xFFFFFFFF);

  /// Product tiles.
  static const tile = Color(0xFFFFFFFF);

  /// Category tiles: a light grey, so a folder never reads as a product.
  static const category = Color(0xFFF1F3F5);

  static const ink = Color(0xFF1F2328);
  static const inkMuted = Color(0xFF5B6470);

  /// Hairlines and the dashed receipt separators.
  static const line = Color(0xFFD5D9DE);

  /// Ordinary confirmations (open shift, save options).
  static const primary = Color(0xFF2F3640);

  /// A selected row (the shift or receipt open in the journal).
  static const selected = Color(0xFFE3F2EC);

  /// Only where money moves: pay, charge, done.
  static const pay = Color(0xFF00875A);

  static const danger = Color(0xFFB3261E);
  static const dangerSurface = Color(0xFFFBE4E1);

  /// An unfinished card payment.
  static const amber = Color(0xFF8A5300);
  static const amberSurface = Color(0xFFFBEBD2);
}

/// Style for the buttons that move money ([TillColors.pay]).
ButtonStyle payButtonStyle({double height = 56, double fontSize = 20}) {
  return FilledButton.styleFrom(
    backgroundColor: TillColors.pay,
    foregroundColor: Colors.white,
    disabledBackgroundColor: TillColors.line,
    disabledForegroundColor: TillColors.inkMuted,
    minimumSize: Size.fromHeight(height),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
    textStyle: TextStyle(fontSize: fontSize, fontWeight: FontWeight.w600),
  );
}

/// The till's theme over the app theme. The till is a touch surface, so
/// density stays standard and every control keeps a 48px target.
ThemeData buildTillTheme(ThemeData base) {
  const radius4 = BorderRadius.all(Radius.circular(4));
  final scheme = base.colorScheme.copyWith(
    primary: TillColors.primary,
    onPrimary: Colors.white,
    secondary: TillColors.primary,
    primaryContainer: TillColors.selected,
    onPrimaryContainer: TillColors.ink,
    secondaryContainer: TillColors.category,
    onSecondaryContainer: TillColors.ink,
    surface: TillColors.paper,
    onSurface: TillColors.ink,
    onSurfaceVariant: TillColors.inkMuted,
    outline: TillColors.inkMuted,
    outlineVariant: TillColors.line,
    error: TillColors.danger,
    surfaceContainerHighest: TillColors.category,
  );
  return base.copyWith(
    colorScheme: scheme,
    visualDensity: VisualDensity.standard,
    scaffoldBackgroundColor: TillColors.canvas,
    appBarTheme: const AppBarTheme(
      backgroundColor: TillColors.bar,
      foregroundColor: Colors.white,
      elevation: 0,
      scrolledUnderElevation: 0,
    ),
    dividerTheme: const DividerThemeData(color: TillColors.line, space: 1),
    dialogTheme: const DialogThemeData(
      backgroundColor: TillColors.paper,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(6)),
      ),
    ),
    popupMenuTheme: const PopupMenuThemeData(
      color: TillColors.paper,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: radius4),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: TillColors.primary,
        foregroundColor: Colors.white,
        minimumSize: const Size(48, 48),
        shape: const RoundedRectangleBorder(borderRadius: radius4),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: TillColors.ink,
        minimumSize: const Size(48, 48),
        side: const BorderSide(color: TillColors.inkMuted),
        shape: const RoundedRectangleBorder(borderRadius: radius4),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: TillColors.ink,
        minimumSize: const Size(48, 48),
        shape: const RoundedRectangleBorder(borderRadius: radius4),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: TillColors.primary,
        foregroundColor: Colors.white,
        minimumSize: const Size(48, 48),
        shape: const RoundedRectangleBorder(borderRadius: radius4),
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        foregroundColor: TillColors.ink,
        selectedForegroundColor: TillColors.ink,
        selectedBackgroundColor: TillColors.category,
        side: const BorderSide(color: TillColors.inkMuted),
        minimumSize: const Size(48, 52),
      ),
    ),
    chipTheme: base.chipTheme.copyWith(
      backgroundColor: TillColors.tile,
      side: const BorderSide(color: TillColors.inkMuted),
      labelStyle: const TextStyle(
        color: TillColors.ink,
        fontSize: 16,
        fontWeight: FontWeight.w500,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      shape: const RoundedRectangleBorder(borderRadius: radius4),
    ),
    inputDecorationTheme: const InputDecorationTheme(
      filled: true,
      fillColor: TillColors.tile,
      border: OutlineInputBorder(),
      enabledBorder: OutlineInputBorder(
        borderSide: BorderSide(color: TillColors.inkMuted),
      ),
      focusedBorder: OutlineInputBorder(
        borderSide: BorderSide(color: TillColors.primary, width: 2),
      ),
    ),
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: TillColors.bar,
      contentTextStyle: TextStyle(color: Colors.white, fontSize: 15),
      behavior: SnackBarBehavior.floating,
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: TillColors.primary,
    ),
  );
}
