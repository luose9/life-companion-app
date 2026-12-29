import 'package:flutter/material.dart';

ThemeData companionTheme(Brightness brightness) {
  final colors = ColorScheme.fromSeed(
    seedColor: const Color(0xff21685e), brightness: brightness,
  );
  final canvas = brightness == Brightness.dark
      ? const Color(0xff101b19) : const Color(0xfff6f8f4);
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(20));
  final field = OutlineInputBorder(
    borderRadius: BorderRadius.circular(14),
    borderSide: BorderSide(color: colors.outlineVariant),
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: colors,
    scaffoldBackgroundColor: canvas,
    appBarTheme: AppBarTheme(
      centerTitle: false, backgroundColor: canvas, foregroundColor: colors.onSurface,
      elevation: 0, scrolledUnderElevation: 1,
    ),
    cardTheme: CardThemeData(
      color: brightness == Brightness.dark ? colors.surfaceContainer : Colors.white,
      margin: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
      shape: shape, elevation: 0,
    ),
    dialogTheme: DialogThemeData(shape: shape, backgroundColor: colors.surface),
    inputDecorationTheme: InputDecorationTheme(
      filled: true, fillColor: colors.surfaceContainerLow,
      border: field, enabledBorder: field,
      focusedBorder: field.copyWith(borderSide: BorderSide(color: colors.primary, width: 2)),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: colors.surfaceContainerLow,
      selectedColor: colors.secondaryContainer,
      side: BorderSide(color: colors.outlineVariant),
      shape: const StadiumBorder(),
      showCheckmark: false,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: colors.surface, elevation: 0, height: 72,
      indicatorColor: colors.secondaryContainer,
    ),
    listTileTheme: ListTileThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      selectedTileColor: colors.secondaryContainer, selectedColor: colors.onSecondaryContainer,
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: colors.primary, foregroundColor: colors.onPrimary, elevation: 2,
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    dividerColor: colors.outlineVariant,
  );
}
