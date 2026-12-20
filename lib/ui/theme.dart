// GymNexus v2 theme — colours from the approved mockup.
import 'package:material_ui/material_ui.dart';

import '../logic/calc.dart';

class GX {
  static const navy = Color(0xFF111827);
  static const navy2 = Color(0xFF1E2A47);
  static const brand = Color(0xFF38BDF8);
  static const primary = Color(0xFF6C5DD3);
  static const primaryD = Color(0xFF5444BF);
  static const primaryS = Color(0xFFDDD7FA);
  static const mint = Color(0xFF3A9F78);
  static const mintS = Color(0xFFCBEBDD);
  static const peach = Color(0xFFDD7F45);
  static const peachS = Color(0xFFFADBC6);
  static const coral = Color(0xFFD2525A);
  static const coralS = Color(0xFFF6CDD0);
  static const sky = Color(0xFF3C8BCB);
  static const skyS = Color(0xFFCDE2F5);
  static const butter = Color(0xFFC9982A);
  static const butterS = Color(0xFFF5E5B3);
  static const whatsapp = Color(0xFF25A35A);

  static const gLav = [Color(0xFF7E6FE3), Color(0xFF5A4AC6)];
  static const gMint = [Color(0xFF4DB98D), Color(0xFF2F9168)];
  static const gPeach = [Color(0xFFF09C64), Color(0xFFD5733A)];
  static const gCoral = [Color(0xFFE4707A), Color(0xFFC34852)];
  static const gSky = [Color(0xFF5FA8E0), Color(0xFF3A80BE)];
  static const gradients = [gLav, gMint, gPeach, gCoral, gSky];

  static LinearGradient grad(List<Color> c) =>
      LinearGradient(colors: c, begin: Alignment.topLeft, end: Alignment.bottomRight);

  static List<Color> gradientFor(String seed) {
    var h = 0;
    for (final c in seed.codeUnits) {
      h = (h * 31 + c) & 0x7fffffff;
    }
    return gradients[h % gradients.length];
  }
}

/// Theme-dependent surface colours (light / dark from mockup).
class Pal extends ThemeExtension<Pal> {
  final Color canvas, card, soft, line, ink, muted, primary, primaryD, primaryS;
  const Pal({
    required this.canvas,
    required this.card,
    required this.soft,
    required this.line,
    required this.ink,
    required this.muted,
    required this.primary,
    required this.primaryD,
    required this.primaryS,
  });
  static const light = Pal(
    canvas: Color(0xFFE6E3EE),
    card: Color(0xFFFFFFFF),
    soft: Color(0xFFF3F1F8),
    line: Color(0xFFD8D3E4),
    ink: Color(0xFF1F2233),
    muted: Color(0xFF62677D),
    primary: GX.primary,
    primaryD: GX.primaryD,
    primaryS: GX.primaryS,
  );
  static const dark = Pal(
    canvas: Color(0xFF121626),
    card: Color(0xFF1C2238),
    soft: Color(0xFF262D47),
    line: Color(0xFF2E3654),
    ink: Color(0xFFECEBF5),
    muted: Color(0xFFA2A7C0),
    primary: Color(0xFF9A8CF0),
    primaryD: Color(0xFFC9C0FF),
    primaryS: Color(0xFF3A3474),
  );
  @override
  Pal copyWith() => this;
  @override
  Pal lerp(ThemeExtension<Pal>? other, double t) => t < 0.5 ? this : (other as Pal? ?? this);
}

extension PalX on BuildContext {
  Pal get pal => Theme.of(this).extension<Pal>() ?? Pal.light;
  bool get isDark => Theme.of(this).brightness == Brightness.dark;
}

ThemeData buildTheme(Brightness b) {
  final pal = b == Brightness.dark ? Pal.dark : Pal.light;
  final scheme = ColorScheme.fromSeed(seedColor: GX.primary, brightness: b).copyWith(
    primary: pal.primary,
    onPrimary: b == Brightness.dark ? const Color(0xFF15122E) : Colors.white,
    primaryContainer: pal.primaryS,
    onPrimaryContainer: pal.primaryD,
    surface: pal.card,
    onSurface: pal.ink,
    onSurfaceVariant: pal.muted,
    outline: pal.line,
    outlineVariant: pal.line,
    error: GX.coral,
  );
  final base = ThemeData(
    useMaterial3: true,
    brightness: b,
    colorScheme: scheme,
    fontFamily: 'IBMPlexSans',
    scaffoldBackgroundColor: pal.canvas,
    extensions: [pal],
  );
  final r12 = BorderRadius.circular(12);
  return base.copyWith(
    appBarTheme: AppBarTheme(
      backgroundColor: pal.card,
      foregroundColor: pal.ink,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0.5,
      titleTextStyle: TextStyle(
          fontFamily: 'IBMPlexSans', fontWeight: FontWeight.w700, fontSize: 18, color: pal.ink),
      shape: Border(bottom: BorderSide(color: pal.line)),
    ),
    cardTheme: CardThemeData(
      color: pal.card,
      surfaceTintColor: Colors.transparent,
      elevation: 0.6,
      shadowColor: const Color(0x33281E50),
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: pal.card,
      surfaceTintColor: Colors.transparent,
      indicatorColor: pal.primaryS,
      height: 66,
      labelTextStyle: WidgetStateProperty.resolveWith((s) => TextStyle(
          fontFamily: 'IBMPlexSans',
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: s.contains(WidgetState.selected) ? pal.primaryD : pal.muted)),
      iconTheme: WidgetStateProperty.resolveWith(
          (s) => IconThemeData(color: s.contains(WidgetState.selected) ? pal.primaryD : pal.muted)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: pal.card,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      labelStyle: TextStyle(color: pal.muted, fontWeight: FontWeight.w600),
      border: OutlineInputBorder(borderRadius: r12, borderSide: BorderSide(color: pal.line, width: 1.5)),
      enabledBorder:
          OutlineInputBorder(borderRadius: r12, borderSide: BorderSide(color: pal.line, width: 1.5)),
      focusedBorder:
          OutlineInputBorder(borderRadius: r12, borderSide: BorderSide(color: pal.primary, width: 2)),
      errorBorder: OutlineInputBorder(borderRadius: r12, borderSide: const BorderSide(color: GX.coral, width: 1.5)),
      focusedErrorBorder:
          OutlineInputBorder(borderRadius: r12, borderSide: const BorderSide(color: GX.coral, width: 2)),
      errorStyle: const TextStyle(color: GX.coral, fontWeight: FontWeight.w600),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: pal.primary,
        foregroundColor: scheme.onPrimary,
        textStyle: const TextStyle(fontFamily: 'IBMPlexSans', fontWeight: FontWeight.w700, fontSize: 14),
        shape: RoundedRectangleBorder(borderRadius: r12),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: pal.ink,
        side: BorderSide(color: pal.line, width: 1.5),
        backgroundColor: pal.card,
        textStyle: const TextStyle(fontFamily: 'IBMPlexSans', fontWeight: FontWeight.w700, fontSize: 13),
        shape: RoundedRectangleBorder(borderRadius: r12),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: pal.primary,
      foregroundColor: scheme.onPrimary,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    ),
    chipTheme: ChipThemeData(
      shape: RoundedRectangleBorder(borderRadius: r12),
      side: BorderSide(color: pal.line, width: 1.5),
      backgroundColor: pal.card,
      selectedColor: pal.primary,
      labelStyle: TextStyle(fontFamily: 'IBMPlexSans', fontWeight: FontWeight.w600, fontSize: 12, color: pal.ink),
      secondaryLabelStyle: TextStyle(
          fontFamily: 'IBMPlexSans', fontWeight: FontWeight.w600, fontSize: 12, color: scheme.onPrimary),
      checkmarkColor: scheme.onPrimary,
      showCheckmark: false,
    ),
    dividerTheme: DividerThemeData(color: pal.soft, space: 1, thickness: 1),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
    datePickerTheme: DatePickerThemeData(
      headerBackgroundColor: pal.primary,
      headerForegroundColor: scheme.onPrimary,
      backgroundColor: pal.card,
      surfaceTintColor: Colors.transparent,
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: pal.card,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
    ),
    dialogTheme: DialogThemeData(backgroundColor: pal.card, surfaceTintColor: Colors.transparent),
  );
}

/// Status chip colours (bg, fg) for light / dark.
(Color, Color) statusColors(MemberStatus s, {bool partPaid = false, bool dark = false}) {
  if (partPaid && s != MemberStatus.frozen && s != MemberStatus.noPlan) {
    return dark ? (const Color(0xFF574A1F), const Color(0xFFF5E5B3)) : (GX.butterS, const Color(0xFF6B5012));
  }
  return switch (s) {
    MemberStatus.active =>
      dark ? (const Color(0xFF1F4A3B), const Color(0xFF9FE3C4)) : (GX.mintS, const Color(0xFF1E6A4B)),
    MemberStatus.expiring =>
      dark ? (const Color(0xFF57361F), const Color(0xFFFFC9A3)) : (GX.peachS, const Color(0xFF8A4316)),
    MemberStatus.overdue =>
      dark ? (const Color(0xFF5A262C), const Color(0xFFFFB4B9)) : (GX.coralS, const Color(0xFF8C2830)),
    MemberStatus.frozen =>
      dark ? (const Color(0xFF1F3A57), const Color(0xFFB8D8F5)) : (GX.skyS, const Color(0xFF1E5786)),
    MemberStatus.noPlan =>
      dark ? (const Color(0xFF2E3654), const Color(0xFFA2A7C0)) : (const Color(0xFFE3E1E8), const Color(0xFF62677D)),
  };
}
