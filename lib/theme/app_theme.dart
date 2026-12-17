import 'package:flutter/material.dart';

/// Culorile din design-ul Figma („Portal Dosare – Design aplicație”,
/// colecția de variabile „Culori”). Numele corespund variabilelor de acolo.
/// Tema de noapte e pornită (o schimbă TemaService). Culorile de mai jos se
/// citesc la fiecare desen, deci comutarea schimbă tot ecranul.
bool temaNoapte = false;

abstract final class AppColors {
  static Color get primary =>
      temaNoapte ? const Color(0xFF8FA8FF) : const Color(0xFF1F3A93);
  static Color get onPrimary =>
      temaNoapte ? const Color(0xFFFFFFFF) : const Color(0xFFFFFFFF);
  static Color get primaryContainer =>
      temaNoapte ? const Color(0xFF1E2A4A) : const Color(0xFFE3E9FF);
  static Color get onPrimaryContainer =>
      temaNoapte ? const Color(0xFFB7C6FF) : const Color(0xFF14286B);
  static Color get surface =>
      temaNoapte ? const Color(0xFF0E131D) : const Color(0xFFF5F6FA);
  static Color get card =>
      temaNoapte ? const Color(0xFF151B27) : const Color(0xFFFFFFFF);
  static Color get surfaceVariant =>
      temaNoapte ? const Color(0xFF1C2331) : const Color(0xFFEEF0F6);
  static Color get outline =>
      temaNoapte ? const Color(0xFF273042) : const Color(0xFFE1E4EC);
  static Color get onSurface =>
      temaNoapte ? const Color(0xFFE5E8EF) : const Color(0xFF121826);
  static Color get onSurfaceVariant =>
      temaNoapte ? const Color(0xFF98A1B3) : const Color(0xFF5A6273);
  static Color get accent =>
      temaNoapte ? const Color(0xFFD9AE5C) : const Color(0xFFB8892F);
  static Color get accentContainer =>
      temaNoapte ? const Color(0xFF33270F) : const Color(0xFFFBF2DE);
  static Color get success =>
      temaNoapte ? const Color(0xFF4ADE9B) : const Color(0xFF1E7F55);
  static Color get successContainer =>
      temaNoapte ? const Color(0xFF0F2E22) : const Color(0xFFE2F4EA);
  static Color get warning =>
      temaNoapte ? const Color(0xFFF5B454) : const Color(0xFFB4570C);
  static Color get warningContainer =>
      temaNoapte ? const Color(0xFF33240C) : const Color(0xFFFDEBD8);
  /// Fundalul butoanelor pline: bleumarin ziua, albastru mai deschis noaptea
  /// (cu text alb), ca în macheta aprobată.
  static Color get butonPlin =>
      temaNoapte ? const Color(0xFF3554C8) : const Color(0xFF1F3A93);
  /// Antetul mare (căutare, dosar): bleumarin ziua, bleumarin închis noaptea.
  static Color get hero =>
      temaNoapte ? const Color(0xFF1B2A5C) : const Color(0xFF1F3A93);
  static Color get error =>
      temaNoapte ? const Color(0xFFF87171) : const Color(0xFFB3261E);
}

/// Colțuri folosite peste tot în design.
abstract final class AppRadius {
  static const card = 16.0;
  static const input = 12.0;
  static const button = 14.0;
  static const hero = 28.0;
}

/// [fontFamily] e folosit doar la randarea capturilor în teste; pe telefon
/// rămâne fontul sistemului (Roboto pe Android).
ThemeData construiesteTema({String? fontFamily}) {
  final scheme = ColorScheme.fromSeed(
    seedColor: const Color(0xFF1F3A93),
    brightness: temaNoapte ? Brightness.dark : Brightness.light,
  ).copyWith(
    primary: AppColors.primary,
    onPrimary: AppColors.onPrimary,
    primaryContainer: AppColors.primaryContainer,
    onPrimaryContainer: AppColors.onPrimaryContainer,
    secondary: AppColors.accent,
    onSecondary: AppColors.onPrimary,
    secondaryContainer: AppColors.accentContainer,
    onSecondaryContainer: AppColors.accent,
    tertiary: AppColors.success,
    tertiaryContainer: AppColors.successContainer,
    onTertiaryContainer: AppColors.success,
    error: AppColors.error,
    surface: AppColors.surface,
    onSurface: AppColors.onSurface,
    onSurfaceVariant: AppColors.onSurfaceVariant,
    outlineVariant: AppColors.outline,
    surfaceContainerLowest: AppColors.card,
    surfaceContainerLow: AppColors.card,
    surfaceContainer: AppColors.surfaceVariant,
    surfaceContainerHigh: AppColors.surfaceVariant,
    surfaceContainerHighest: AppColors.surfaceVariant,
    surfaceTint: Colors.transparent,
  );

  final rotunjitInput = OutlineInputBorder(
    borderRadius: BorderRadius.circular(AppRadius.input),
    borderSide: BorderSide(color: AppColors.outline),
  );
  final formaButon = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(AppRadius.button),
  );
  final textButon = TextStyle(fontFamily: fontFamily, fontSize: 15, fontWeight: FontWeight.w600);

  return ThemeData(
    useMaterial3: true,
    fontFamily: fontFamily,
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.surface,
    appBarTheme: AppBarTheme(
      backgroundColor: AppColors.card,
      foregroundColor: AppColors.onSurface,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: TextStyle(
        fontFamily: fontFamily,
        fontSize: 20,
        fontWeight: FontWeight.w600,
        color: AppColors.onSurface,
      ),
    ),
    cardTheme: CardThemeData(
      color: AppColors.card,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.card),
        side: BorderSide(color: AppColors.outline),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.surfaceVariant,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      hintStyle: TextStyle(color: AppColors.onSurfaceVariant.withValues(alpha: 0.7)),
      prefixIconColor: AppColors.onSurfaceVariant,
      border: rotunjitInput,
      enabledBorder: rotunjitInput,
      focusedBorder: rotunjitInput.copyWith(
        borderSide: BorderSide(color: AppColors.primary, width: 1.5),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.butonPlin,
        foregroundColor: Colors.white,
        minimumSize: const Size(64, 50),
        shape: formaButon,
        textStyle: textButon,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(64, 50),
        shape: formaButon,
        textStyle: textButon,
        backgroundColor: AppColors.card,
        side: BorderSide(color: AppColors.outline),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: AppColors.card,
      indicatorColor: AppColors.primaryContainer,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      iconTheme: WidgetStateProperty.resolveWith(
        (s) => IconThemeData(
          color: s.contains(WidgetState.selected)
              ? AppColors.onPrimaryContainer
              : AppColors.onSurfaceVariant,
        ),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => TextStyle(
          fontSize: 12,
          fontWeight: s.contains(WidgetState.selected) ? FontWeight.w600 : FontWeight.w500,
          color: s.contains(WidgetState.selected)
              ? AppColors.onSurface
              : AppColors.onSurfaceVariant,
        ),
      ),
    ),
    dividerTheme: DividerThemeData(color: AppColors.outline, thickness: 1, space: 1),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
    switchTheme: SwitchThemeData(
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? AppColors.accent : null,
      ),
      thumbColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? AppColors.onPrimary : null,
      ),
    ),
  );
}
