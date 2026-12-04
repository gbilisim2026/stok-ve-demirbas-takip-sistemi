import 'package:material_ui/material_ui.dart';

abstract final class AppTheme {
  static const _navy = Color(0xFF12304A);
  static const _blue = Color(0xFF1769AA);

  static final ThemeData light = _createTheme(
    brightness: Brightness.light,
    seedColor: _blue,
    scaffoldBackgroundColor: const Color(0xFFF4F7FA),
    surfaceColor: Colors.white,
  );

  static final ThemeData dark = _createTheme(
    brightness: Brightness.dark,
    seedColor: const Color(0xFF79B8F3),
    scaffoldBackgroundColor: const Color(0xFF101820),
    surfaceColor: const Color(0xFF1A2631),
  );

  static ThemeData _createTheme({
    required Brightness brightness,
    required Color seedColor,
    required Color scaffoldBackgroundColor,
    required Color surfaceColor,
  }) {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: seedColor,
      brightness: brightness,
      primary: brightness == Brightness.light ? _navy : null,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: scaffoldBackgroundColor,
      appBarTheme: AppBarTheme(
        backgroundColor: scaffoldBackgroundColor,
        foregroundColor: colorScheme.onSurface,
        centerTitle: false,
        elevation: 0,
      ),
      cardTheme: CardThemeData(
        color: surfaceColor,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: colorScheme.outlineVariant),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surfaceColor,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: colorScheme.outlineVariant),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: colorScheme.outlineVariant),
        ),
      ),
    );
  }
}
