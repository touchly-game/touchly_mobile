import 'package:flutter/material.dart';
import 'package:touchly/core/theme/touchly_colors.dart';
import 'package:touchly/core/theme/touchly_fonts.dart';

/// Thème global : police Fredoka partout, couleurs de la charte pour tous
/// les composants Material qui n'ont pas de couleur imposée (interrupteurs,
/// chargements, sélection de texte, fenêtres, feuilles du bas…).
/// Avant, ces composants prenaient le violet par défaut de Flutter.
class TouchlyTheme {
  TouchlyTheme._();

  /// Forme « autocollant » des fenêtres : coins ronds + liseré blanc.
  static final dialogShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(26),
    side: BorderSide(color: Colors.white.withOpacity(0.85), width: 3),
  );

  /// Forme des feuilles du bas.
  static final sheetShape = RoundedRectangleBorder(
    borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
    side: BorderSide(color: Colors.white.withOpacity(0.85), width: 3),
  );

  static final ThemeData data = ThemeData(
    fontFamily: TouchlyFonts.body,
    colorScheme: ColorScheme.fromSeed(
      seedColor: TouchlyColors.brandBlue,
      primary: TouchlyColors.brandYellow,
      onPrimary: TouchlyColors.ink,
      secondary: TouchlyColors.brandRed,
      onSecondary: Colors.white,
      tertiary: TouchlyColors.cardGreen,
      error: TouchlyColors.brandRed,
      surface: TouchlyColors.surface,
      onSurface: Colors.white,
    ),
    scaffoldBackgroundColor: TouchlyColors.bgDeep,
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: TouchlyColors.brandYellow,
      selectionColor: TouchlyColors.brandYellow.withOpacity(0.35),
      selectionHandleColor: TouchlyColors.brandYellow,
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(color: TouchlyColors.brandYellow),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? TouchlyColors.ink : Colors.white,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected)
            ? TouchlyColors.brandYellow
            : Colors.white.withOpacity(0.18),
      ),
      trackOutlineColor: WidgetStateProperty.all(TouchlyColors.ink),
    ),
    checkboxTheme: CheckboxThemeData(
      fillColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? TouchlyColors.brandYellow : Colors.transparent,
      ),
      checkColor: WidgetStateProperty.all(TouchlyColors.ink),
      side: const BorderSide(color: Colors.white70, width: 2),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: TouchlyColors.brandYellow,
        textStyle: const TextStyle(fontFamily: TouchlyFonts.display, fontSize: 16),
      ),
    ),
    dialogTheme: DialogThemeData(
      // Sur tablette, les fenêtres gardent une largeur de téléphone.
      constraints: const BoxConstraints(minWidth: 280, maxWidth: 520),
      backgroundColor: TouchlyColors.surface,
      shape: dialogShape,
      titleTextStyle: const TextStyle(
        fontFamily: TouchlyFonts.card,
        fontWeight: FontWeight.w800,
        fontSize: 20,
        color: Colors.white,
      shadows: const [Shadow(color: TouchlyColors.ink, offset: Offset(0, 2))],
      ),
      contentTextStyle: const TextStyle(
        fontFamily: TouchlyFonts.body,
        fontSize: 15,
        height: 1.4,
        color: TouchlyColors.textSub,
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      // Sur tablette, les feuilles du bas restent centrées et lisibles.
      constraints: const BoxConstraints(maxWidth: 640),
      backgroundColor: TouchlyColors.surface,
      modalBackgroundColor: TouchlyColors.surface,
      shape: sheetShape,
      showDragHandle: false,
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: TouchlyColors.surface,
      contentTextStyle: const TextStyle(
        fontFamily: TouchlyFonts.body,
        fontWeight: FontWeight.w600,
        color: Colors.white,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: Colors.white.withOpacity(0.6), width: 2),
      ),
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: TouchlyColors.ink,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.white.withOpacity(0.6), width: 1.5),
      ),
      textStyle: const TextStyle(fontFamily: TouchlyFonts.body, color: Colors.white, fontSize: 13),
    ),
  );
}
