import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/models/cell.dart';
import '../../core/models/game_mode.dart';

/// Paleta exacta del clásico Buscaminas Banderas de Windows Live Messenger
/// (casillas cerradas azul agua brillante, casillas abiertas amarillo dorado,
/// marco negro con borde azul celeste, paneles BLUE y RED).
class MsnPalette {
  static const outerBg = Color(0xFF0E1218);
  static const windowBorder = Color(0xFF5D8AC4);
  static const headerTop = Color(0xFF3976C2);
  static const headerBottom = Color(0xFF1F4B8A);

  // Casilla sin abrir (azul agua brillante estilo MSN)
  static const hiddenTopLeft = Color(0xFF7AD6FF);
  static const hiddenMid = Color(0xFF289FEF);
  static const hiddenBottomRight = Color(0xFF0E74CE);
  static const hiddenBevelLight = Color(0xFFB5ECFF);
  static const hiddenBevelDark = Color(0xFF0958A6);

  // Casilla abierta (amarillo dorado brillante estilo MSN)
  static const openTopLeft = Color(0xFFFFF166);
  static const openMid = Color(0xFFFFD61F);
  static const openBottomRight = Color(0xFFF2AF00);
  static const openBevelLight = Color(0xFFFFF9A6);
  static const openBevelDark = Color(0xFFD69000);

  // Casilla con bandera reclamada (fondo azul claro)
  static const claimedTop = Color(0xFF7AD4FF);
  static const claimedBottom = Color(0xFF2C98E8);

  // Colores de equipo BLUE y RED
  static const p1Blue = Color(0xFF1549D6);
  static const p1BlueLight = Color(0xFF5B93FF);
  static const p1BlueDark = Color(0xFF0B2B8C);

  static const p2Red = Color(0xFFE6222E);
  static const p2RedLight = Color(0xFFFF7A85);
  static const p2RedDark = Color(0xFF990E18);

  static const bombGold = Color(0xFFFFB703);

  static Color classicNumberColor(int n) {
    switch (n) {
      case 1:
        return const Color(0xFF163A9E);
      case 2:
        return const Color(0xFF0E7A20);
      case 3:
        return const Color(0xFFD92114);
      case 4:
        return const Color(0xFF1F2937);
      case 5:
        return const Color(0xFF7F1D1D);
      case 6:
        return const Color(0xFF0F766E);
      case 7:
        return const Color(0xFF111111);
      case 8:
        return const Color(0xFF475569);
      default:
        return const Color(0xFF111111);
    }
  }
}

/// Tablero 16x16 fiel al Buscaminas Banderas de Windows Live Messenger:
/// - Casillas sin abrir: azul brillante con reflejo de agua/cristal.
/// - Casillas abiertas: amarillo dorado con números clásicos.
/// - Banderas azul/roja ondeantes sobre fondo azul claro con sombra base.
/// - Corchetes de esquina [ ] azules y rojos marcando la última jugada de cada jugador.
class MsnFlagsBoardWidget extends StatelessWidget {
  final List<List<Cell>> grid;
  final bool bombTargeting;
  final Set<GridPoint> lastMoveP1;
  final Set<GridPoint> lastMoveP2;
  final void Function(int row, int col) onCellTap;

  const MsnFlagsBoardWidget({
    super.key,
    required this.grid,
    required this.bombTargeting,
    required this.lastMoveP1,
    required this.lastMoveP2,
    required this.onCellTap,
  });

  @override
  Widget build(BuildContext context) {
    final rows = grid.length;
    final cols = grid.first.length;

    return LayoutBuilder(
      builder: (context, constraints) {
        const chrome = 22.0;
        final availWidth = math.max(120.0, constraints.maxWidth - chrome);
        final availHeight = math.max(120.0, constraints.maxHeight - chrome);
        final cellSize = math
            .min(availWidth / cols, availHeight / rows)
            .floorToDouble()
            .clamp(14.0, 42.0);

        final board = Container(
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: const Color(0xFF1A2029),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: bombTargeting
                  ? MsnPalette.bombGold
                  : const Color(0xFF4B5563),
              width: bombTargeting ? 2.5 : 2.0,
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0x88000000),
                blurRadius: 10,
                offset: Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: List.generate(rows, (r) {
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: List.generate(cols, (c) {
                  final cell = grid[r][c];
                  final pt = GridPoint(r, c);
                  Color? bracketColor;
                  if (lastMoveP1.contains(pt)) {
                    bracketColor = MsnPalette.p1Blue;
                  } else if (lastMoveP2.contains(pt)) {
                    bracketColor = MsnPalette.p2Red;
                  }
                  return _MsnCellTile(
                    cell: cell,
                    size: cellSize,
                    bracketColor: bracketColor,
                    onTap: () => onCellTap(r, c),
                  );
                }),
              );
            }),
          ),
        );

        return InteractiveViewer(
          minScale: 1.0,
          maxScale: 2.5,
          boundaryMargin: EdgeInsets.zero,
          child: Center(child: board),
        );
      },
    );
  }
}

class _MsnCellTile extends StatelessWidget {
  final Cell cell;
  final double size;
  final Color? bracketColor;
  final VoidCallback onTap;

  const _MsnCellTile({
    required this.cell,
    required this.size,
    required this.bracketColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    Widget content;

    if (cell.isClaimed) {
      final isP1 = cell.claimedBy == PlayerSide.player1;
      content = Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [MsnPalette.claimedTop, MsnPalette.claimedBottom],
          ),
          border: Border.all(color: const Color(0xFF1978C8), width: 0.5),
        ),
        child: CustomPaint(
          painter: MsnWavingFlagPainter(
            primary: isP1 ? MsnPalette.p1Blue : MsnPalette.p2Red,
            highlight: isP1 ? MsnPalette.p1BlueLight : MsnPalette.p2RedLight,
            shadow: isP1 ? MsnPalette.p1BlueDark : MsnPalette.p2RedDark,
          ),
        ),
      );
    } else if (cell.isRevealed) {
      final bevel = (size * 0.08).clamp(1.0, 2.0);
      content = Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              MsnPalette.openTopLeft,
              MsnPalette.openMid,
              MsnPalette.openBottomRight,
            ],
          ),
          border: Border(
            top: BorderSide(color: MsnPalette.openBevelLight, width: bevel),
            left: BorderSide(color: MsnPalette.openBevelLight, width: bevel),
            right: BorderSide(color: MsnPalette.openBevelDark, width: bevel),
            bottom: BorderSide(color: MsnPalette.openBevelDark, width: bevel),
          ),
        ),
        child: cell.adjacentMines > 0
            ? Text(
                '${cell.adjacentMines}',
                style: TextStyle(
                  fontSize: size * 0.64,
                  fontWeight: FontWeight.w900,
                  height: 1.0,
                  color: MsnPalette.classicNumberColor(cell.adjacentMines),
                ),
              )
            : null,
      );
    } else {
      // Casilla cerrada azul agua brillante con reflejo diagonal característico de MSN
      final bevel = (size * 0.09).clamp(1.1, 2.2);
      content = Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              MsnPalette.hiddenTopLeft,
              MsnPalette.hiddenMid,
              MsnPalette.hiddenBottomRight,
            ],
          ),
          border: Border(
            top: BorderSide(color: MsnPalette.hiddenBevelLight, width: bevel),
            left: BorderSide(color: MsnPalette.hiddenBevelLight, width: bevel),
            right: BorderSide(color: MsnPalette.hiddenBevelDark, width: bevel),
            bottom: BorderSide(color: MsnPalette.hiddenBevelDark, width: bevel),
          ),
        ),
        child: CustomPaint(painter: _WaterTileGlossPainter()),
      );
    }

    if (bracketColor != null) {
      content = Stack(
        children: [
          content,
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: _CornerBracketsPainter(color: bracketColor!),
              ),
            ),
          ),
        ],
      );
    }

    return GestureDetector(
      onTap: onTap,
      child: content,
    );
  }
}

class _WaterTileGlossPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final gloss = Paint()
      ..color = const Color(0x45FFFFFF)
      ..style = PaintingStyle.fill;
    final path = Path()
      ..moveTo(size.width * 0.12, size.height * 0.12)
      ..lineTo(size.width * 0.52, size.height * 0.12)
      ..lineTo(size.width * 0.12, size.height * 0.52)
      ..close();
    canvas.drawPath(path, gloss);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Corchetes de esquina [ ] azules o rojos que marcan la última jugada de cada jugador.
class _CornerBracketsPainter extends CustomPainter {
  final Color color;

  const _CornerBracketsPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = (size.width * 0.12).clamp(1.8, 3.0)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.square;

    final len = size.width * 0.28;
    const pad = 1.0;
    final w = size.width - pad;
    final h = size.height - pad;

    // Top-left
    canvas.drawLine(const Offset(pad, pad), Offset(pad + len, pad), paint);
    canvas.drawLine(const Offset(pad, pad), Offset(pad, pad + len), paint);
    // Top-right
    canvas.drawLine(Offset(w - len, pad), Offset(w, pad), paint);
    canvas.drawLine(Offset(w, pad), Offset(w, pad + len), paint);
    // Bottom-left
    canvas.drawLine(Offset(pad, h - len), Offset(pad, h), paint);
    canvas.drawLine(Offset(pad, h), Offset(pad + len, h), paint);
    // Bottom-right
    canvas.drawLine(Offset(w - len, h), Offset(w, h), paint);
    canvas.drawLine(Offset(w, h - len), Offset(w, h), paint);
  }

  @override
  bool shouldRepaint(covariant _CornerBracketsPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Bandera rectangular ondeante con mástil negro inclinado y montículo de sombra,
/// exactamente como las banderas BLUE y RED del Buscaminas de Windows Live Messenger.
class MsnWavingFlagPainter extends CustomPainter {
  final Color primary;
  final Color highlight;
  final Color shadow;

  const MsnWavingFlagPainter({
    required this.primary,
    required this.highlight,
    required this.shadow,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Montículo negro en la base
    canvas.drawOval(
      Rect.fromLTRB(w * 0.18, h * 0.72, w * 0.82, h * 0.92),
      Paint()..color = const Color(0xFF111827),
    );

    // Mástil negro ligeramente inclinado
    final poleTop = Offset(w * 0.30, h * 0.16);
    final poleBottom = Offset(w * 0.44, h * 0.80);
    canvas.drawLine(
      poleTop,
      poleBottom,
      Paint()
        ..color = const Color(0xFF111827)
        ..strokeWidth = (w * 0.085).clamp(1.3, 2.4)
        ..strokeCap = StrokeCap.round,
    );

    // Paño rectangular ondeante hacia la derecha
    final flagPath = Path()
      ..moveTo(poleTop.dx, poleTop.dy)
      ..quadraticBezierTo(w * 0.56, h * 0.08, w * 0.82, h * 0.18)
      ..lineTo(w * 0.86, h * 0.50)
      ..quadraticBezierTo(w * 0.58, h * 0.42, w * 0.37, h * 0.50)
      ..close();

    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [highlight, primary, shadow],
      ).createShader(Rect.fromLTWH(w * 0.30, h * 0.10, w * 0.56, h * 0.42));

    canvas.drawPath(flagPath, fillPaint);

    // Borde oscuro nítido alrededor de la bandera
    canvas.drawPath(
      flagPath,
      Paint()
        ..color = const Color(0xFF111827)
        ..style = PaintingStyle.stroke
        ..strokeWidth = (w * 0.05).clamp(0.8, 1.4),
    );

    // Pequeño reflejo blanco en el paño
    canvas.drawLine(
      Offset(w * 0.42, h * 0.25),
      Offset(w * 0.68, h * 0.24),
      Paint()
        ..color = const Color(0x99FFFFFF)
        ..strokeWidth = (w * 0.06).clamp(0.9, 1.5)
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant MsnWavingFlagPainter oldDelegate) =>
      oldDelegate.primary != primary;
}

/// Silueta clásica del muñeco "Buddy" de Windows Live Messenger (blanco/azul o naranja).
class MsnBuddyIcon extends StatelessWidget {
  final Color fill;
  final Color border;
  final double size;

  const MsnBuddyIcon({
    super.key,
    required this.fill,
    required this.border,
    this.size = 24,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _MsnBuddyPainter(fill: fill, border: border)),
    );
  }
}

class _MsnBuddyPainter extends CustomPainter {
  final Color fill;
  final Color border;

  const _MsnBuddyPainter({required this.fill, required this.border});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final bodyPath = Path()
      ..moveTo(w * 0.16, h * 0.86)
      ..quadraticBezierTo(w * 0.20, h * 0.48, w * 0.50, h * 0.48)
      ..quadraticBezierTo(w * 0.80, h * 0.48, w * 0.84, h * 0.86)
      ..quadraticBezierTo(w * 0.50, h * 0.96, w * 0.16, h * 0.86)
      ..close();

    final fillPaint = Paint()..color = fill;
    final strokePaint = Paint()
      ..color = border
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;

    canvas.drawPath(bodyPath, fillPaint);
    canvas.drawPath(bodyPath, strokePaint);

    final headCenter = Offset(w * 0.50, h * 0.30);
    final headRadius = w * 0.19;
    canvas.drawCircle(headCenter, headRadius, fillPaint);
    canvas.drawCircle(headCenter, headRadius, strokePaint);
  }

  @override
  bool shouldRepaint(covariant _MsnBuddyPainter oldDelegate) =>
      oldDelegate.fill != fill || oldDelegate.border != border;
}
