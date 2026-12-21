import 'package:material_ui/material_ui.dart';

/// Cute storybook color palette presets adapted for Cozy Paper & Tactile Bento.
enum CozyPaletteId {
  matcha('matcha', 'Matcha'),
  lavender('lavender', 'Oải hương'),
  peach('peach', 'Đào sữa'),
  sky('sky', 'Bầu trời'),
  berry('berry', 'Dâu kem');

  const CozyPaletteId(this.id, this.label);
  final String id;
  final String label;

  static CozyPaletteId fromId(String? raw) {
    return CozyPaletteId.values.firstWhere(
      (p) => p.id == raw,
      orElse: () => CozyPaletteId.matcha,
    );
  }
}

class CozyPalette {
  const CozyPalette({
    required this.id,
    required this.paper,
    required this.card,
    required this.ink,
    required this.inkMuted,
    required this.border,
    required this.nav,
    required this.navOn,
    required this.accent,
    required this.accentSoft,
    required this.shadowHard,
    required this.swatch,
    required this.pastelSage,
    required this.pastelHoney,
    required this.pastelPeach,
    required this.pastelSky,
    required this.pastelBerry,
    required this.danger,
  });

  final CozyPaletteId id;
  final Color paper;
  final Color card;
  final Color ink;
  final Color inkMuted;
  final Color border;
  final Color nav;
  final Color navOn;
  final Color accent;
  final Color accentSoft;
  final Color shadowHard;
  final Color swatch;
  final Color pastelSage;
  final Color pastelHoney;
  final Color pastelPeach;
  final Color pastelSky;
  final Color pastelBerry;
  final Color danger;

  static CozyPalette of(CozyPaletteId id, {required bool isDark}) {
    final base = switch (id) {
      CozyPaletteId.matcha => (
        paper: const Color(0xFFFFFAF0),
        card: const Color(0xFFFFFEFA),
        ink: const Color(0xFF2B3318),
        muted: const Color(0xFF636B4F),
        border: const Color(0xFFE3DCC7),
        nav: const Color(0xFF4A5A27),
        accent: const Color(0xFFEFA53A),
        accentSoft: const Color(0xFFF4CA5C),
        shadow: const Color(0xFFD5CCB2),
      ),
      CozyPaletteId.lavender => (
        paper: const Color(0xFFFBF8FF),
        card: const Color(0xFFFFFEFF),
        ink: const Color(0xFF2B254A),
        muted: const Color(0xFF665F86),
        border: const Color(0xFFE2DCF0),
        nav: const Color(0xFF524A96),
        accent: const Color(0xFFF0A854),
        accentSoft: const Color(0xFFF7D488),
        shadow: const Color(0xFFCFC6E4),
      ),
      CozyPaletteId.peach => (
        paper: const Color(0xFFFFF7F2),
        card: const Color(0xFFFFFCFA),
        ink: const Color(0xFF422A22),
        muted: const Color(0xFF7B5D53),
        border: const Color(0xFFEFDDD3),
        nav: const Color(0xFFB5573E),
        accent: const Color(0xFFEFA53A),
        accentSoft: const Color(0xFFF8C99B),
        shadow: const Color(0xFFDEC3B5),
      ),
      CozyPaletteId.sky => (
        paper: const Color(0xFFF4FAFF),
        card: const Color(0xFFFEFFFF),
        ink: const Color(0xFF1F3245),
        muted: const Color(0xFF556E84),
        border: const Color(0xFFD4E4F0),
        nav: const Color(0xFF2E6A94),
        accent: const Color(0xFFF0A944),
        accentSoft: const Color(0xFFF6D27A),
        shadow: const Color(0xFFBDD2E2),
      ),
      CozyPaletteId.berry => (
        paper: const Color(0xFFFFF6F9),
        card: const Color(0xFFFFFCFD),
        ink: const Color(0xFF452432),
        muted: const Color(0xFF7F5868),
        border: const Color(0xFFEED6DF),
        nav: const Color(0xFF9E4466),
        accent: const Color(0xFFE8A849),
        accentSoft: const Color(0xFFF8C8DC),
        shadow: const Color(0xFFDEC0CB),
      ),
    };

    if (!isDark) {
      return CozyPalette(
        id: id,
        paper: base.paper,
        card: base.card,
        ink: base.ink,
        inkMuted: base.muted,
        border: base.border,
        nav: base.nav,
        navOn: const Color(0xFFFFFEFA),
        accent: base.accent,
        accentSoft: base.accentSoft,
        shadowHard: base.shadow,
        swatch: base.nav,
        pastelSage: const Color(0xFFEAF3DC),
        pastelHoney: const Color(0xFFFDF1D4),
        pastelPeach: const Color(0xFFFCE6DD),
        pastelSky: const Color(0xFFE5EFFA),
        pastelBerry: const Color(0xFFFBE6EF),
        danger: const Color(0xFFD9534F),
      );
    }

    // Gentle warm dark mode — keeps lively pastel accents inside bento cards.
    return CozyPalette(
      id: id,
      paper: const Color(0xFF1E2019),
      card: const Color(0xFF2A2D23),
      ink: const Color(0xFFF7F2E4),
      inkMuted: const Color(0xFFC2BBA5),
      border: const Color(0xFF424737),
      nav: Color.lerp(base.nav, const Color(0xFF141610), 0.25)!,
      navOn: const Color(0xFFFFF9EA),
      accent: base.accent,
      accentSoft: base.accentSoft,
      shadowHard: const Color(0xFF141610),
      swatch: base.nav,
      pastelSage: const Color(0xFF334125),
      pastelHoney: const Color(0xFF46381D),
      pastelPeach: const Color(0xFF462D26),
      pastelSky: const Color(0xFF233747),
      pastelBerry: const Color(0xFF422634),
      danger: const Color(0xFFEF7A76),
    );
  }
}

/// ThemeExtension exposing Cozy tokens to every widget via `context.cozy`.
class CozyThemeExt extends ThemeExtension<CozyThemeExt> {
  const CozyThemeExt({required this.palette, required this.isDark});

  final CozyPalette palette;
  final bool isDark;

  @override
  CozyThemeExt copyWith({CozyPalette? palette, bool? isDark}) => CozyThemeExt(
    palette: palette ?? this.palette,
    isDark: isDark ?? this.isDark,
  );

  @override
  CozyThemeExt lerp(ThemeExtension<CozyThemeExt>? other, double t) {
    if (other is! CozyThemeExt) return this;
    return t < 0.5 ? this : other;
  }
}

extension CozyContextX on BuildContext {
  CozyPalette get cozy {
    final ext = Theme.of(this).extension<CozyThemeExt>();
    return ext?.palette ??
        CozyPalette.of(
          CozyPaletteId.matcha,
          isDark: Theme.of(this).brightness == Brightness.dark,
        );
  }

  bool get reduceMotion => MediaQuery.disableAnimationsOf(this);
}

/// Tactile radii scale (button 14, card 20, bento 26, pill 999).
abstract final class CozyRadii {
  static const double button = 14;
  static const double card = 20;
  static const double bento = 26;
  static const double pill = 999;
}

/// Spring curve `cubic-bezier(0.34, 1.56, 0.64, 1)` for pop-ins & mascot.
const Curve kCozySpring = Cubic(0.34, 1.56, 0.64, 1.0);
