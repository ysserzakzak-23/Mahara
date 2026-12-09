import 'package:flutter/material.dart';

/// The back office's own palette: black, grey and red, so an admin always
/// knows at a glance that they are not on a normal user's screen.
class AdminColors {
  AdminColors._();

  static const Color background = Color(0xFF0F1012);
  static const Color surface = Color(0xFF1A1B1E);
  static const Color elevated = Color(0xFF232428);
  static const Color line = Color(0xFF2E3034);

  static const Color red = Color(0xFFE53935);
  static const Color redSoft = Color(0xFFEF5350);
  static const Color redDeep = Color(0xFF8E1F1B);

  static const Color text = Color(0xFFECECEE);
  static const Color muted = Color(0xFF9BA0A6);

  /// Chart series, in the order they should be used: red first, then the
  /// greys, so the most important number is always the red one.
  static const List<Color> chartSeries = [
    red,
    Color(0xFFB0453F),
    Color(0xFF7E8288),
    Color(0xFF5A5E64),
    Color(0xFF3C4046),
  ];
}

/// Built once: the admin screens wrap themselves in this instead of the
/// app's light/dark theme, so the console looks the same whatever the
/// user's own «الوضع الداكن» choice is.
final ThemeData adminTheme = _buildAdminTheme();

ThemeData _buildAdminTheme() {
  final base = ThemeData(brightness: Brightness.dark, useMaterial3: true);
  return base.copyWith(
    scaffoldBackgroundColor: AdminColors.background,
    colorScheme: const ColorScheme.dark(
      primary: AdminColors.red,
      onPrimary: Colors.white,
      secondary: AdminColors.redSoft,
      surface: AdminColors.surface,
      onSurface: AdminColors.text,
      error: AdminColors.redSoft,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: AdminColors.background,
      foregroundColor: AdminColors.text,
      elevation: 0,
      centerTitle: true,
      titleTextStyle: TextStyle(
        color: AdminColors.text,
        fontSize: 19,
        fontWeight: FontWeight.bold,
      ),
    ),
    tabBarTheme: const TabBarThemeData(
      labelColor: AdminColors.text,
      unselectedLabelColor: AdminColors.muted,
      indicatorColor: AdminColors.red,
      dividerColor: AdminColors.line,
      labelStyle: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
      unselectedLabelStyle: TextStyle(fontSize: 13),
      // Four Arabic words have to share a phone's width: the default 16 px
      // on each side would cut «المستخدمون» short.
      labelPadding: EdgeInsets.symmetric(horizontal: 4),
    ),
    cardTheme: CardThemeData(
      color: AdminColors.surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AdminColors.line),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AdminColors.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
    listTileTheme: const ListTileThemeData(
      textColor: AdminColors.text,
      iconColor: AdminColors.muted,
    ),
    dividerTheme: const DividerThemeData(color: AdminColors.line, space: 1),
    textTheme: base.textTheme.apply(
      bodyColor: AdminColors.text,
      displayColor: AdminColors.text,
    ),
    iconTheme: const IconThemeData(color: AdminColors.muted),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AdminColors.elevated,
      hintStyle: const TextStyle(color: AdminColors.muted),
      labelStyle: const TextStyle(color: AdminColors.muted),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AdminColors.line),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AdminColors.red, width: 1.4),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: AdminColors.red,
        foregroundColor: Colors.white,
        minimumSize: const Size(double.infinity, 50),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: AdminColors.text),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AdminColors.text,
        side: const BorderSide(color: AdminColors.line),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? AdminColors.red
            : AdminColors.muted,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? AdminColors.redDeep
            : AdminColors.elevated,
      ),
      trackOutlineColor: const WidgetStatePropertyAll(AdminColors.line),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: AdminColors.red,
    ),
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: AdminColors.elevated,
      contentTextStyle: TextStyle(color: AdminColors.text),
    ),
  );
}
