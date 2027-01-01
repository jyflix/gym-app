import 'package:cupertino_ui/cupertino_ui.dart'
    show CupertinoPageTransitionsBuilder;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../motion/page_slab.dart';
import 'palette.dart';
import 'plates.dart';
import 'tokens.dart';
import 'type.dart';

/// Builds the Material theme for one role plate and one brightness.
ThemeData buildKTheme(
  Plate plate,
  Brightness brightness, {
  bool colourless = false,
}) {
  final k = KPalette.of(plate, brightness, colourless: colourless);
  final scheme = ColorScheme(
    brightness: brightness,
    primary: k.accent,
    onPrimary: k.onAccent,
    primaryContainer: k.accentSoft,
    onPrimaryContainer: k.accentInk,
    secondary: k.ink,
    onSecondary: k.bg,
    secondaryContainer: k.sunken,
    onSecondaryContainer: k.ink,
    surface: k.surface,
    onSurface: k.ink,
    onSurfaceVariant: k.muted,
    surfaceContainerHighest: k.sunken,
    surfaceContainerHigh: k.raised,
    surfaceContainer: k.surface,
    outline: k.faint,
    outlineVariant: k.line,
    error: k.bad,
    onError: k.isDark ? const Color(0xFF14171B) : Colors.white,
    scrim: Colors.black,
    shadow: Colors.black,
    inverseSurface: k.ink,
    onInverseSurface: k.bg,
    surfaceTint: Colors.transparent,
  );

  TextStyle s(TextStyle base) => base.tint(k.ink);
  final text = TextTheme(
    displayLarge: s(KType.hero),
    displayMedium: s(KType.display),
    displaySmall: s(KType.display),
    headlineLarge: s(KType.display),
    headlineMedium: s(KType.title),
    headlineSmall: s(KType.title),
    titleLarge: s(KType.title),
    titleMedium: s(KType.heading),
    titleSmall: s(KType.strong),
    bodyLarge: s(KType.body),
    bodyMedium: s(KType.body),
    bodySmall: s(KType.caption),
    labelLarge: s(KType.label),
    labelMedium: s(KType.caption),
    labelSmall: s(KType.micro),
  );

  OutlineInputBorder border(Color c, [double w = 1.5]) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(Corner.control),
    borderSide: BorderSide(color: c, width: w),
  );

  return ThemeData(
    brightness: brightness,
    colorScheme: scheme,
    extensions: [k],
    fontFamily: KType.family,
    textTheme: text,
    primaryTextTheme: text,
    scaffoldBackgroundColor: k.bg,
    canvasColor: k.bg,
    // Touch feedback is mass (things give under your thumb), not ink.
    splashFactory: NoSplash.splashFactory,
    splashColor: Colors.transparent,
    highlightColor: Colors.transparent,
    hoverColor: k.ink.withValues(alpha: .04),
    focusColor: k.accent.withValues(alpha: .16),
    dividerColor: k.line,
    dividerTheme: DividerThemeData(color: k.line, thickness: 1, space: 1),
    iconTheme: IconThemeData(color: k.ink, size: 22),
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: SlabPageTransitionsBuilder(),
        TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        // For the web preview on a computer.
        TargetPlatform.linux: SlabPageTransitionsBuilder(),
        TargetPlatform.macOS: SlabPageTransitionsBuilder(),
        TargetPlatform.windows: SlabPageTransitionsBuilder(),
      },
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: k.bg,
      foregroundColor: k.ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      systemOverlayStyle: k.isDark
          ? SystemUiOverlayStyle.light
          : SystemUiOverlayStyle.dark,
      titleTextStyle: KType.heading.tint(k.ink),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Colors.transparent,
      elevation: 0,
    ),
    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      fillColor: k.sunken,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      hintStyle: KType.body.tint(k.faint),
      labelStyle: KType.body.tint(k.muted),
      floatingLabelStyle: KType.caption.tint(k.accentInk),
      errorStyle: KType.caption.tint(k.bad),
      helperStyle: KType.caption.tint(k.muted),
      border: border(Colors.transparent),
      enabledBorder: border(Colors.transparent),
      disabledBorder: border(Colors.transparent),
      focusedBorder: border(k.accentInk, 2),
      errorBorder: border(k.bad),
      focusedErrorBorder: border(k.bad, 2),
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: k.accentInk,
      selectionColor: k.accent.withValues(alpha: .28),
      selectionHandleColor: k.accentInk,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: k.surface,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Corner.sheet),
      ),
      titleTextStyle: KType.title.tint(k.ink),
      contentTextStyle: KType.body.tint(k.muted),
    ),
    datePickerTheme: DatePickerThemeData(
      backgroundColor: k.surface,
      headerBackgroundColor: k.accent,
      headerForegroundColor: k.onAccent,
      dayStyle: KType.label,
      weekdayStyle: KType.micro,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Corner.sheet),
      ),
    ),
    timePickerTheme: TimePickerThemeData(
      backgroundColor: k.surface,
      hourMinuteTextStyle: KType.hero.size(44),
      dayPeriodTextStyle: KType.label,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Corner.sheet),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: k.accentInk,
        textStyle: KType.label,
      ),
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: k.ink,
        borderRadius: BorderRadius.circular(Corner.tag),
      ),
      textStyle: KType.caption.tint(k.bg),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: k.accent),
  );
}
