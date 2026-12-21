import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../core/models/cell.dart';
import '../../core/models/game_mode.dart';

class MinesweeperBoardWidget extends StatelessWidget {
  final List<List<Cell>> grid;
  final bool isFlagsMode;
  final bool bombTargeting;
  final Set<GridPoint> highlightedCells;
  final void Function(int row, int col) onCellTap;
  final void Function(int row, int col)? onCellLongPress;

  const MinesweeperBoardWidget({
    super.key,
    required this.grid,
    required this.isFlagsMode,
    this.bombTargeting = false,
    this.highlightedCells = const {},
    required this.onCellTap,
    this.onCellLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final rows = grid.length;
    final cols = grid.first.length;

    return LayoutBuilder(
      builder: (context, constraints) {
        // Descontamos margen exterior + padding (6px) + borde (4px) para evitar cualquier overflow.
        const chrome = 20.0;
        final availWidth = math.max(120.0, constraints.maxWidth - chrome);
        final availHeight = math.max(120.0, constraints.maxHeight - chrome);

        final bool needsVerticalScroll = rows > 16;
        final double cellSize = needsVerticalScroll
            ? (availWidth / cols).floorToDouble().clamp(18.0, 34.0)
            : math
                .min(availWidth / cols, availHeight / rows)
                .floorToDouble()
                .clamp(14.0, 44.0);

        final boardContainer = Container(
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: bombTargeting ? AppColors.accentGold : AppColors.border,
              width: bombTargeting ? 2.0 : 1.2,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: List.generate(rows, (r) {
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: List.generate(cols, (c) {
                  final cell = grid[r][c];
                  final isHighlighted =
                      highlightedCells.contains(GridPoint(r, c));
                  return _CellTile(
                    cell: cell,
                    size: cellSize,
                    isFlagsMode: isFlagsMode,
                    isHighlighted: isHighlighted,
                    onTap: () => onCellTap(r, c),
                    onLongPress: onCellLongPress == null
                        ? null
                        : () => onCellLongPress!(r, c),
                  );
                }),
              );
            }),
          ),
        );

        // Tablero Grande (16x30): scroll vertical limpio sin desplazamiento horizontal suelto.
        if (needsVerticalScroll) {
          return SingleChildScrollView(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Center(child: boardContainer),
          );
        }

        // Tablero Chico (9x9): completamente fijo y centrado, sin arrastre.
        if (cols <= 9) {
          return Center(child: boardContainer);
        }

        // Tableros 16x16 (Mediano y PvP Flags): fijo al 100% en escala 1x;
        // solo se desplaza si el usuario hace pellizco (pinch-to-zoom) para acercar.
        return InteractiveViewer(
          minScale: 1.0,
          maxScale: 2.5,
          boundaryMargin: EdgeInsets.zero,
          child: Center(child: boardContainer),
        );
      },
    );
  }
}

class _CellTile extends StatelessWidget {
  final Cell cell;
  final double size;
  final bool isFlagsMode;
  final bool isHighlighted;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  const _CellTile({
    required this.cell,
    required this.size,
    required this.isFlagsMode,
    required this.isHighlighted,
    required this.onTap,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    Color bgColor = AppColors.cellHidden;
    Color borderColor = AppColors.cellHiddenBorder;
    Widget? content;

    if (isFlagsMode && cell.isClaimed) {
      final isP1 = cell.claimedBy == PlayerSide.player1;
      final sideColor = isP1 ? AppColors.player1 : AppColors.player2;
      bgColor = sideColor.withValues(alpha: 0.24);
      borderColor = sideColor;
      content = Icon(
        Icons.flag_rounded,
        size: size * 0.68,
        color: sideColor,
      );
    } else if (cell.isRevealed) {
      bgColor = cell.exploded
          ? AppColors.player2.withValues(alpha: 0.85)
          : AppColors.cellRevealed;
      borderColor = const Color(0xFF1E293B);

      if (cell.hasMine) {
        content = Icon(
          Icons.crisis_alert_rounded,
          size: size * 0.65,
          color: cell.exploded ? Colors.white : AppColors.player2,
        );
      } else if (cell.adjacentMines > 0) {
        content = Text(
          '${cell.adjacentMines}',
          style: TextStyle(
            fontSize: size * 0.56,
            fontWeight: FontWeight.w800,
            color: AppColors.numberColor(cell.adjacentMines),
          ),
        );
      }
    } else if (!isFlagsMode && cell.isFlagged) {
      bgColor = AppColors.accentGold.withValues(alpha: 0.18);
      borderColor = AppColors.accentGold;
      content = Icon(
        Icons.flag_rounded,
        size: size * 0.62,
        color: AppColors.accentGold,
      );
    }

    if (isHighlighted) {
      borderColor = AppColors.cellHighlight;
    }

    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(4),
          border: Border.all(
            color: borderColor,
            width: isHighlighted ? 1.8 : 0.7,
          ),
        ),
        child: content,
      ),
    );
  }
}
