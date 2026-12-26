/// The Sync Music look. Everything comes from the icon: two notes held together by a loop.
///
///   blue  = you        pink = your people
///   lime  = in sync    gold = the thing to tap
///
/// Flat colour only. No gradients, blur or glow.
library;

import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';

import 'package:flutter/services.dart';

abstract final class C {
  static const ink = Color(0xFF150A26);
  static const plum = Color(0xFF231340);
  static const plumUp = Color(0xFF34205A);
  static const line = Color(0xFF4A2F74);
  static const text = Color(0xFFF7F2FF);
  static const soft = Color(0xFFC3B4DC);

  static const blue = Color(0xFF3BA0FF);
  static const pink = Color(0xFFFF5C97);
  static const lime = Color(0xFFB9E53C);
  static const gold = Color(0xFFFFB627);
  static const violet = Color(0xFFA982FF);

  /// Room paints, by the server's themeIndex.
  static const paints = [blue, pink, lime, gold, violet];
  static const paintNames = ['Blue', 'Pink', 'Lime', 'Gold', 'Violet'];
}

/// Type. Anybody stretches sideways, so width carries the volume; Onest does the reading.
abstract final class T {
  static TextStyle display(double size, {double width = 110, double weight = 850, Color color = C.text}) => TextStyle(
    fontFamily: 'Anybody',
    fontSize: size,
    height: 1.0,
    letterSpacing: -size * 0.015,
    color: color,
    fontWeight: FontWeight.w800,
    fontVariations: [FontVariation('wght', weight), FontVariation('wdth', width)],
  );

  /// Emoji come from the phone. The named font is only there for machines without one.
  static TextStyle emoji(double size) => TextStyle(fontSize: size, height: 1.2, fontFamilyFallback: _emoji);
  static const _emoji = ['NotoColorEmoji'];

  static TextStyle body(double size, {double weight = 500, Color color = C.text, double height = 1.35}) => TextStyle(
    fontFamily: 'Onest',
    fontFamilyFallback: _emoji,
    fontSize: size,
    height: height,
    color: color,
    fontWeight: weight >= 650 ? FontWeight.w700 : FontWeight.w500,
    fontVariations: [FontVariation('wght', weight)],
  );
}

/// Motion. Things that respond to a finger use springs; things that arrive use [Motion.enter].
abstract final class Motion {
  static const spring = SpringDescription(mass: 1, stiffness: 420, damping: 24);
  static const enter = Cubic(0.05, 0.7, 0.1, 1);
  static const exit = Cubic(0.3, 0, 0.8, 0.15);
  static const fast = Duration(milliseconds: 180);
  static const medium = Duration(milliseconds: 380);
  static const slow = Duration(milliseconds: 620);

  static bool reduced(BuildContext context) => MediaQuery.disableAnimationsOf(context);
}

ThemeData brandTheme() {
  final base = ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    fontFamily: 'Onest',
    scaffoldBackgroundColor: C.ink,
    colorScheme: const ColorScheme.dark(
      primary: C.gold,
      onPrimary: C.ink,
      secondary: C.blue,
      onSecondary: C.ink,
      surface: C.ink,
      onSurface: C.text,
      error: C.pink,
      onError: C.ink,
    ),
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
  );
  return base.copyWith(
    textTheme: base.textTheme.apply(bodyColor: C.text, displayColor: C.text),
    textSelectionTheme: const TextSelectionThemeData(cursorColor: C.gold, selectionColor: Color(0x66FFB627), selectionHandleColor: C.gold),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: C.text,
      contentTextStyle: T.body(15, weight: 650, color: C.ink),
      actionTextColor: const Color(0xFF7A3BE0),
      shape: const StadiumBorder(),
      elevation: 0,
      insetPadding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
    ),
    tooltipTheme: TooltipThemeData(
      decoration: const ShapeDecoration(
        color: C.ink,
        shape: StadiumBorder(side: BorderSide(color: C.line)),
      ),
      textStyle: T.body(14, weight: 650),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      margin: const EdgeInsets.all(8),
      waitDuration: const Duration(milliseconds: 350),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? C.ink : C.soft),
      trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? C.lime : C.plumUp),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: C.plumUp,
      hintStyle: T.body(16, color: C.soft),
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 17),
      border: const OutlineInputBorder(borderSide: BorderSide.none, borderRadius: BorderRadius.all(Radius.circular(28))),
      focusedBorder: const OutlineInputBorder(
        borderSide: BorderSide(color: C.gold, width: 2),
        borderRadius: BorderRadius.all(Radius.circular(28)),
      ),
    ),
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {TargetPlatform.android: PredictiveBackPageTransitionsBuilder(), TargetPlatform.iOS: CupertinoPageTransitionsBuilder()},
    ),
  );
}

const lightOnDark = SystemUiOverlayStyle(
  statusBarColor: Colors.transparent,
  statusBarIconBrightness: Brightness.light,
  statusBarBrightness: Brightness.dark,
  systemNavigationBarColor: C.ink,
  systemNavigationBarIconBrightness: Brightness.light,
);
const darkOnPaint = SystemUiOverlayStyle(
  statusBarColor: Colors.transparent,
  statusBarIconBrightness: Brightness.dark,
  statusBarBrightness: Brightness.light,
  systemNavigationBarColor: C.ink,
  systemNavigationBarIconBrightness: Brightness.light,
);
