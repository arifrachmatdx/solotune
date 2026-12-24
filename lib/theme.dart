import 'package:flutter/material.dart';

import 'db.dart';

final themeMode = ValueNotifier(ThemeMode.light);

void toggleTheme() {
  themeMode.value = themeMode.value == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
  setSetting('theme', themeMode.value.name);
}

/// Warna aksen diambil dari latar biru toska logo (#B0E5ED).
const logoTeal = Color(0xFF2BA3B4);

/// Tema putih dan hitam dengan aksen toska dari logo; sudut membulat, tanpa bayangan berlebih.
ThemeData buildTheme(Brightness brightness) {
  final light = brightness == Brightness.light;
  // Permukaan netral (putih / hitam murni), bukan ikut berwarna seperti bawaan fromSeed.
  final scheme = ColorScheme.fromSeed(seedColor: logoTeal, brightness: brightness).copyWith(
    surface: light ? Colors.white : Colors.black,
    surfaceContainerLowest: light ? Colors.white : Colors.black,
    surfaceContainerLow: light ? const Color(0xFFF6F8F8) : const Color(0xFF0F1111),
    surfaceContainer: light ? const Color(0xFFF1F4F4) : const Color(0xFF151818),
    surfaceContainerHigh: light ? const Color(0xFFEBEFEF) : const Color(0xFF1C1F20),
    surfaceContainerHighest: light ? const Color(0xFFE4E9EA) : const Color(0xFF25292A),
  );
  final rounded = RoundedRectangleBorder(borderRadius: BorderRadius.circular(16));
  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: scheme.surface,
    appBarTheme: AppBarTheme(
      backgroundColor: scheme.surface,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: scheme.onSurface),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: scheme.surfaceContainer,
      indicatorColor: scheme.primaryContainer,
      height: 68,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => TextStyle(
          fontSize: 12,
          fontWeight: s.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w500,
          color: s.contains(WidgetState.selected) ? scheme.onSurface : scheme.onSurfaceVariant,
        ),
      ),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: scheme.surfaceContainerLow,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    ),
    listTileTheme: ListTileThemeData(shape: rounded),
    searchBarTheme: SearchBarThemeData(
      elevation: const WidgetStatePropertyAll(0),
      backgroundColor: WidgetStatePropertyAll(scheme.surfaceContainerHigh),
      padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 16)),
    ),
    snackBarTheme: SnackBarThemeData(behavior: SnackBarBehavior.floating, shape: rounded),
    dialogTheme: DialogThemeData(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28))),
    bottomSheetTheme: const BottomSheetThemeData(showDragHandle: true),
    sliderTheme: const SliderThemeData(trackHeight: 4),
    popupMenuTheme: PopupMenuThemeData(shape: rounded),
  );
}
