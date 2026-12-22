// Recipe Genie design tokens: colours, gradients, type scale and spacing.
// Built on iOS system colours so light and dark mode both feel native.

import 'package:flutter/cupertino.dart';

abstract final class Brand {
  static const orange = Color(0xFFFF7A3D);
  static const pink = Color(0xFFFF3D77);
  static const violet = Color(0xFF9B5CFF);
  static const mint = Color(0xFF34C77B);

  static const genie = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [orange, pink, violet],
  );

  static const warm = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFFFA14A), orange, pink],
  );

  static const danger = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFFF5A4E), Color(0xFFE0245E)],
  );

  /// A stable, appetising gradient for a dish without a photo.
  static List<Color> dishGradient(String seed) {
    const palettes = [
      [Color(0xFFFFB25B), Color(0xFFFF6B4A)],
      [Color(0xFFFF8A80), Color(0xFFE0457B)],
      [Color(0xFFFFD36E), Color(0xFFFF8A3D)],
      [Color(0xFF7EE0A1), Color(0xFF1FA37A)],
      [Color(0xFF9FB8FF), Color(0xFF7A5CFF)],
      [Color(0xFFFFA8C5), Color(0xFFB45CFF)],
      [Color(0xFF8EE3E0), Color(0xFF3A8DFF)],
      [Color(0xFFF7C59F), Color(0xFFD9774B)],
    ];
    var h = 0;
    for (final c in seed.codeUnits) {
      h = (h * 31 + c) & 0x7fffffff;
    }
    return palettes[h % palettes.length];
  }
}

/// Colours resolved for the current brightness.
class Palette {
  Palette._(this.context, this.isDark);
  final BuildContext context;
  final bool isDark;

  static Palette of(BuildContext context) =>
      Palette._(context, CupertinoTheme.brightnessOf(context) == Brightness.dark);

  Color _r(Color c) => CupertinoDynamicColor.resolve(c, context);

  Color get bg => isDark ? const Color(0xFF000000) : const Color(0xFFF2F2F7);
  Color get card => isDark ? const Color(0xFF1C1C1E) : const Color(0xFFFFFFFF);
  Color get cardHigh => isDark ? const Color(0xFF2C2C2E) : const Color(0xFFF2F2F7);
  Color get label => _r(CupertinoColors.label);
  Color get secondary => _r(CupertinoColors.secondaryLabel);
  Color get tertiary => _r(CupertinoColors.tertiaryLabel);
  Color get separator => _r(CupertinoColors.separator);
  Color get fill => _r(CupertinoColors.tertiarySystemFill);
  Color get fillStrong => _r(CupertinoColors.secondarySystemFill);
  Color get red => _r(CupertinoColors.systemRed);
  Color get green => _r(CupertinoColors.systemGreen);
  Color get orange => _r(CupertinoColors.systemOrange);
  Color get yellow => _r(CupertinoColors.systemYellow);
  Color get blue => _r(CupertinoColors.systemBlue);
  Color get accent => Brand.orange;

  /// Liquid-glass surface tint.
  Color get glass => isDark ? const Color(0x8C1C1C1E) : const Color(0xB8FFFFFF);
  Color get glassBorder => isDark ? const Color(0x2EFFFFFF) : const Color(0x14000000);
  Color get glassHighlight => isDark ? const Color(0x1FFFFFFF) : const Color(0xCCFFFFFF);
  Color get shadow => isDark ? const Color(0x66000000) : const Color(0x1A000000);
}

/// Apple's type scale.
abstract final class T {
  static const _d = 'CupertinoSystemDisplay';
  static const _t = 'CupertinoSystemText';

  static const largeTitle = TextStyle(fontFamily: _d, fontSize: 34, fontWeight: FontWeight.w700, letterSpacing: 0.37, height: 1.12);
  static const hero = TextStyle(fontFamily: _d, fontSize: 40, fontWeight: FontWeight.w800, letterSpacing: -0.6, height: 1.05);
  static const title1 = TextStyle(fontFamily: _d, fontSize: 28, fontWeight: FontWeight.w700, letterSpacing: 0.36, height: 1.15);
  static const title2 = TextStyle(fontFamily: _d, fontSize: 22, fontWeight: FontWeight.w700, letterSpacing: 0.35, height: 1.2);
  static const title3 = TextStyle(fontFamily: _d, fontSize: 20, fontWeight: FontWeight.w600, letterSpacing: 0.38, height: 1.25);
  static const headline = TextStyle(fontFamily: _t, fontSize: 17, fontWeight: FontWeight.w600, letterSpacing: -0.41, height: 1.3);
  static const body = TextStyle(fontFamily: _t, fontSize: 17, fontWeight: FontWeight.w400, letterSpacing: -0.41, height: 1.3);
  static const callout = TextStyle(fontFamily: _t, fontSize: 16, fontWeight: FontWeight.w400, letterSpacing: -0.32, height: 1.3);
  static const subhead = TextStyle(fontFamily: _t, fontSize: 15, fontWeight: FontWeight.w400, letterSpacing: -0.24, height: 1.3);
  static const subheadBold = TextStyle(fontFamily: _t, fontSize: 15, fontWeight: FontWeight.w600, letterSpacing: -0.24, height: 1.3);
  static const footnote = TextStyle(fontFamily: _t, fontSize: 13, fontWeight: FontWeight.w400, letterSpacing: -0.08, height: 1.3);
  static const footnoteBold = TextStyle(fontFamily: _t, fontSize: 13, fontWeight: FontWeight.w600, letterSpacing: -0.08, height: 1.3);
  static const caption = TextStyle(fontFamily: _t, fontSize: 12, fontWeight: FontWeight.w400, letterSpacing: 0, height: 1.3);
  static const captionBold = TextStyle(fontFamily: _t, fontSize: 12, fontWeight: FontWeight.w600, letterSpacing: 0, height: 1.3);
  static const overline = TextStyle(fontFamily: _t, fontSize: 12, fontWeight: FontWeight.w600, letterSpacing: 0.6, height: 1.3);
  static const timer = TextStyle(fontFamily: _d, fontSize: 56, fontWeight: FontWeight.w300, letterSpacing: -1, fontFeatures: [FontFeature.tabularFigures()]);
}

abstract final class Insets {
  static const page = 20.0;
  static const card = 16.0;
  static const radius = 22.0;
  static const radiusSmall = 14.0;

  /// Space reserved under scrolling content for the floating tab bar.
  static const tabBarClearance = 110.0;
}

CupertinoThemeData buildTheme(Brightness brightness) => CupertinoThemeData(
      brightness: brightness,
      primaryColor: Brand.orange,
      primaryContrastingColor: CupertinoColors.white,
      scaffoldBackgroundColor: brightness == Brightness.dark ? const Color(0xFF000000) : const Color(0xFFF2F2F7),
      barBackgroundColor: brightness == Brightness.dark ? const Color(0xB3121212) : const Color(0xCCF9F9F9),
      applyThemeToAll: true,
    );

String formatMinutes(int minutes) {
  if (minutes < 60) return '$minutes min';
  final h = minutes ~/ 60;
  final m = minutes % 60;
  return m == 0 ? '$h h' : '$h h $m min';
}

String formatClock(int seconds) {
  final s = seconds.abs();
  final h = s ~/ 3600;
  final m = (s % 3600) ~/ 60;
  final sec = s % 60;
  final mm = m.toString().padLeft(h > 0 ? 2 : 1, '0');
  final ss = sec.toString().padLeft(2, '0');
  return h > 0 ? '$h:$mm:$ss' : '$mm:$ss';
}

String greeting(DateTime now) {
  final h = now.hour;
  if (h < 5) return 'Late night cravings';
  if (h < 12) return 'Good morning';
  if (h < 17) return 'Good afternoon';
  return 'Good evening';
}
