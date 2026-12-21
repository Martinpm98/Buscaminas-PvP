import 'package:material_ui/material_ui.dart';

class AppColors {
  static const bg = Color(0xFF0B1120);
  static const surface = Color(0xFF151F32);
  static const surfaceElevated = Color(0xFF1E293B);
  static const border = Color(0xFF334155);

  static const player1 = Color(0xFF38BDF8); // Azul eléctrico (Jugador 1)
  static const player2 = Color(0xFFF43F5E); // Rojo coral (Jugador 2)
  static const accentGold = Color(0xFFFBBF24);
  static const accentGreen = Color(0xFF22C55E);

  static const cellHidden = Color(0xFF273549);
  static const cellHiddenBorder = Color(0xFF3B4D66);
  static const cellRevealed = Color(0xFF131C2E);
  static const cellHighlight = Color(0xFFFACC15);

  static Color numberColor(int n) {
    switch (n) {
      case 1:
        return const Color(0xFF60A5FA);
      case 2:
        return const Color(0xFF4ADE80);
      case 3:
        return const Color(0xFFF87171);
      case 4:
        return const Color(0xFFA78BFA);
      case 5:
        return const Color(0xFFFB923C);
      case 6:
        return const Color(0xFF2DD4BF);
      case 7:
        return const Color(0xFFE2E8F0);
      case 8:
        return const Color(0xFF94A3B8);
      default:
        return Colors.white;
    }
  }
}

ThemeData buildAppTheme() {
  final base = ThemeData.dark(useMaterial3: true);
  return base.copyWith(
    scaffoldBackgroundColor: AppColors.bg,
    colorScheme: ColorScheme.fromSeed(
      seedColor: AppColors.player1,
      brightness: Brightness.dark,
      surface: AppColors.surface,
      primary: AppColors.player1,
      secondary: AppColors.player2,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.bg,
      elevation: 0,
      centerTitle: true,
      titleTextStyle: TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.3,
        color: Colors.white,
      ),
    ),
    cardTheme: CardThemeData(
      color: AppColors.surface,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppColors.border, width: 1),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
      ),
    ),
  );
}
