import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Mode de thème modifiable à l'exécution (bouton clair/sombre).
final ValueNotifier<ThemeMode> themeModeNotifier = ValueNotifier(ThemeMode.system);

/// Couleurs sémantiques identiques au tableau de bord HTML.
@immutable
class PartageColors extends ThemeExtension<PartageColors> {
  final Color pos, posBg, neg, negBg, warn, warnBg, soft, planBg, emerald;
  const PartageColors({
    required this.pos,
    required this.posBg,
    required this.neg,
    required this.negBg,
    required this.warn,
    required this.warnBg,
    required this.soft,
    required this.planBg,
    required this.emerald,
  });

  static const light = PartageColors(
    pos: Color(0xFF1B7F5C), posBg: Color(0xFFE6F4EE),
    neg: Color(0xFFB42318), negBg: Color(0xFFFDECEA),
    warn: Color(0xFF9A6700), warnBg: Color(0xFFFFF6E0),
    soft: Color(0xFFEEF1F5), planBg: Color(0xFF1F3A5F),
    emerald: Color(0xFF2EB872),
  );

  static const dark = PartageColors(
    pos: Color(0xFF4CC38A), posBg: Color(0xFF11332A),
    neg: Color(0xFFF2766B), negBg: Color(0xFF3D1A17),
    warn: Color(0xFFE0A93B), warnBg: Color(0xFF382A0C),
    soft: Color(0xFF1D2838), planBg: Color(0xFF24476F),
    emerald: Color(0xFF2EB872),
  );

  @override
  PartageColors copyWith() => this;

  @override
  PartageColors lerp(ThemeExtension<PartageColors>? other, double t) =>
      t < 0.5 ? this : (other as PartageColors? ?? this);
}

extension PartageThemeX on BuildContext {
  PartageColors get pc => Theme.of(this).extension<PartageColors>()!;
}

const _paletteClair = [
  Color(0xFF1F3A5F), Color(0xFF2A9D8F), Color(0xFFC8963E), Color(0xFF6B7FA3),
  Color(0xFF8A5A83), Color(0xFF5C9EAD), Color(0xFFA3A380), Color(0xFF7D8597),
];
const _paletteSombre = [
  Color(0xFF7AA2D6), Color(0xFF5CC4B5), Color(0xFFE0B366), Color(0xFFA3B3D1),
  Color(0xFFC08FB8), Color(0xFF8CC7D6), Color(0xFFC9C9A0), Color(0xFFA8B0C0),
];

/// Palette des barres/graphiques (sobre, sans rouge ni vert vif).
List<Color> chartPalette(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark ? _paletteSombre : _paletteClair;

/// Logo « Partage. » (assets/logo.svg).
class PartageLogo extends StatelessWidget {
  final double size;
  const PartageLogo({super.key, this.size = 32});

  @override
  Widget build(BuildContext context) =>
      SvgPicture.asset('assets/logo.svg', width: size, height: size);
}

/// Nom de marque avec le point émeraude du logo.
class PartageWordmark extends StatelessWidget {
  const PartageWordmark({super.key});

  @override
  Widget build(BuildContext context) {
    return Text.rich(TextSpan(children: [
      const TextSpan(text: 'Partage'),
      TextSpan(text: '.', style: TextStyle(color: context.pc.emerald)),
    ]));
  }
}

class AppTheme {
  AppTheme._();

  static ThemeData get light => _build(
        const ColorScheme.light(
          primary: Color(0xFF1F3A5F),
          onPrimary: Colors.white,
          primaryContainer: Color(0xFFE8EEF6),
          onPrimaryContainer: Color(0xFF1F3A5F),
          secondary: Color(0xFF2EB872),
          onSecondary: Colors.white,
          secondaryContainer: Color(0xFFE8EEF6),
          onSecondaryContainer: Color(0xFF1F3A5F),
          tertiary: Color(0xFF2A9D8F),
          surface: Colors.white,
          onSurface: Color(0xFF1A2433),
          onSurfaceVariant: Color(0xFF5B6778),
          outline: Color(0xFFD9DFE7),
          outlineVariant: Color(0xFFD9DFE7),
          error: Color(0xFFB42318),
          errorContainer: Color(0xFFFDECEA),
          onErrorContainer: Color(0xFFB42318),
        ),
        bg: const Color(0xFFF4F6F8),
        ext: PartageColors.light,
      );

  static ThemeData get dark => _build(
        const ColorScheme.dark(
          primary: Color(0xFF7AA2D6),
          onPrimary: Color(0xFF0F1620),
          primaryContainer: Color(0xFF1C2F4A),
          onPrimaryContainer: Color(0xFF7AA2D6),
          secondary: Color(0xFF2EB872),
          onSecondary: Color(0xFF0F1620),
          secondaryContainer: Color(0xFF1C2F4A),
          onSecondaryContainer: Color(0xFF7AA2D6),
          tertiary: Color(0xFF5CC4B5),
          surface: Color(0xFF161F2C),
          onSurface: Color(0xFFE8EDF4),
          onSurfaceVariant: Color(0xFF93A0B3),
          outline: Color(0xFF2A384B),
          outlineVariant: Color(0xFF2A384B),
          error: Color(0xFFF2766B),
          errorContainer: Color(0xFF3D1A17),
          onErrorContainer: Color(0xFFF2766B),
        ),
        bg: const Color(0xFF0F1620),
        ext: PartageColors.dark,
      );

  static ThemeData _build(ColorScheme cs, {required Color bg, required PartageColors ext}) {
    final r8 = BorderRadius.circular(8);
    OutlineInputBorder border(Color c, [double w = 1]) =>
        OutlineInputBorder(borderRadius: r8, borderSide: BorderSide(color: c, width: w));

    return ThemeData(
      useMaterial3: true,
      colorScheme: cs,
      scaffoldBackgroundColor: bg,
      extensions: [ext],
      appBarTheme: AppBarTheme(
        centerTitle: false,
        backgroundColor: cs.surface,
        foregroundColor: cs.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        shape: Border(bottom: BorderSide(color: cs.outline)),
        titleTextStyle: TextStyle(
            fontSize: 20, fontWeight: FontWeight.w800, letterSpacing: -0.3, color: cs.onSurface),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: bg,
        border: border(cs.outline),
        enabledBorder: border(cs.outline),
        focusedBorder: border(cs.primary, 1.5),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          shape: RoundedRectangleBorder(borderRadius: r8),
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: ext.emerald,
        foregroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      chipTheme: ChipThemeData(
        side: BorderSide(color: cs.outline),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
        selectedColor: cs.primaryContainer,
        checkmarkColor: cs.primary,
        labelStyle: TextStyle(color: cs.onSurface, fontWeight: FontWeight.w600, fontSize: 13),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: cs.surface,
        indicatorColor: cs.primaryContainer,
        surfaceTintColor: Colors.transparent,
      ),
      dividerTheme: DividerThemeData(color: cs.outline, space: 1),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: r8),
      ),
    );
  }
}
