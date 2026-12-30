import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../core/models/cell.dart';
import '../../core/models/game_mode.dart';

/// Tablero interactivo para Solitario y PvP Clásico:
/// - Casilla cerrada en modo Abrir: toque rápido abre; mantener presionado (>= 360ms)
///   coloca o quita una bandera; arrastrar cancela sin hacer nada.
/// - Número abierto (o modo Bandera): mantener presionado muestra vista previa 3x3
///   de las casillas cercanas; soltar ejecuta el toque normal (chord/bandera) y arrastrar cancela.
/// - Animación de explosión en cadena estilo Windows 7 al detonar minas.
class MinesweeperBoardWidget extends StatefulWidget {
  final List<List<Cell>> grid;
  final bool isFlagsMode;
  final bool flagInputMode;
  final bool bombTargeting;
  final Set<GridPoint> highlightedCells;
  final void Function(int row, int col) onCellTap;
  final void Function(int row, int col)? onCellLongPress;

  const MinesweeperBoardWidget({
    super.key,
    required this.grid,
    required this.isFlagsMode,
    this.flagInputMode = false,
    this.bombTargeting = false,
    this.highlightedCells = const {},
    required this.onCellTap,
    this.onCellLongPress,
  });

  @override
  State<MinesweeperBoardWidget> createState() => _MinesweeperBoardWidgetState();
}

class _MinesweeperBoardWidgetState extends State<MinesweeperBoardWidget> {
  final Set<int> _activePointers = {};
  GridPoint? _holdCell;
  Offset? _holdStartGlobal;
  bool _holdCancelled = false;
  bool _longPressTriggered = false;
  bool _showHoldPreview = false;
  Timer? _longPressTimer;
  Timer? _previewTimer;

  @override
  void dispose() {
    _longPressTimer?.cancel();
    _previewTimer?.cancel();
    super.dispose();
  }

  void _cancelHold() {
    _longPressTimer?.cancel();
    _longPressTimer = null;
    _previewTimer?.cancel();
    _previewTimer = null;
  }

  GridPoint? _pointFromLocal(
    Offset local,
    double cellSize,
    int rows,
    int cols,
  ) {
    if (local.dx < 0 ||
        local.dy < 0 ||
        local.dx >= cols * cellSize ||
        local.dy >= rows * cellSize) {
      return null;
    }
    return GridPoint(
      (local.dy ~/ cellSize).clamp(0, rows - 1),
      (local.dx ~/ cellSize).clamp(0, cols - 1),
    );
  }

  bool _isNeighborPreview(int r, int c) {
    final center = _holdCell;
    if (center == null || !_showHoldPreview) return false;
    final centerCell = widget.grid[center.row][center.col];
    if (!centerCell.isRevealed ||
        centerCell.hasMine ||
        centerCell.adjacentMines == 0) {
      return false;
    }
    return (r - center.row).abs() <= 1 && (c - center.col).abs() <= 1;
  }

  @override
  Widget build(BuildContext context) {
    final rows = widget.grid.length;
    final cols = widget.grid.first.length;

    return LayoutBuilder(
      builder: (context, constraints) {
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

        final gridColumn = Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: (e) {
            _activePointers.add(e.pointer);
            if (_activePointers.length > 1) {
              _cancelHold();
              setState(() {
                _holdCell = null;
                _holdCancelled = true;
                _showHoldPreview = false;
              });
              return;
            }
            final pt = _pointFromLocal(e.localPosition, cellSize, rows, cols);
            _cancelHold();
            setState(() {
              _holdCell = pt;
              _holdStartGlobal = e.position;
              _holdCancelled = false;
              _longPressTriggered = false;
              _showHoldPreview = false;
            });

            if (pt != null) {
              final cell = widget.grid[pt.row][pt.col];
              if (cell.isRevealed && !cell.hasMine && cell.adjacentMines > 0) {
                // Mostrar vista previa 3x3 únicamente si se mantiene presionada la casilla
                _previewTimer = Timer(const Duration(milliseconds: 180), () {
                  if (!mounted || _holdCancelled || _holdCell != pt) return;
                  HapticFeedback.selectionClick();
                  setState(() => _showHoldPreview = true);
                });
              } else if (!widget.isFlagsMode &&
                  !widget.flagInputMode &&
                  widget.onCellLongPress != null &&
                  !cell.isRevealed) {
                // En Solitario / PvP Clásico (modo Abrir): mantener presionada una casilla cerrada
                // coloca o quita bandera tras 360 ms sin abrirla.
                _longPressTimer = Timer(const Duration(milliseconds: 360), () {
                  if (!mounted || _holdCancelled || _holdCell != pt) return;
                  _longPressTriggered = true;
                  widget.onCellLongPress!(pt.row, pt.col);
                  setState(() => _holdCell = null);
                });
              }
            }
          },
          onPointerMove: (e) {
            if (_holdCell == null || _holdStartGlobal == null) return;
            final dist = (e.position - _holdStartGlobal!).distance;
            if (dist > cellSize * 0.72) {
              _cancelHold();
              HapticFeedback.selectionClick();
              setState(() {
                _holdCell = null;
                _holdCancelled = true;
                _showHoldPreview = false;
              });
            }
          },
          onPointerUp: (e) {
            _activePointers.remove(e.pointer);
            _cancelHold();
            final target = _holdCell;
            final cancelled = _holdCancelled;
            final didLongPress = _longPressTriggered;
            setState(() {
              _holdCell = null;
              _holdStartGlobal = null;
              _holdCancelled = false;
              _longPressTriggered = false;
              _showHoldPreview = false;
            });
            if (!cancelled && !didLongPress && target != null) {
              widget.onCellTap(target.row, target.col);
            }
          },
          onPointerCancel: (e) {
            _activePointers.remove(e.pointer);
            _cancelHold();
            setState(() {
              _holdCell = null;
              _holdStartGlobal = null;
              _holdCancelled = true;
              _longPressTriggered = false;
              _showHoldPreview = false;
            });
          },
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: List.generate(rows, (r) {
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: List.generate(cols, (c) {
                  final cell = widget.grid[r][c];
                  final pt = GridPoint(r, c);
                  final isHighlighted = widget.highlightedCells.contains(pt);
                  return _CellTile(
                    cell: cell,
                    size: cellSize,
                    isFlagsMode: widget.isFlagsMode,
                    isHighlighted: isHighlighted,
                    inHoldPreview: _isNeighborPreview(r, c),
                    isHoldCenter: _holdCell == pt,
                  );
                }),
              );
            }),
          ),
        );

        final boardContainer = Container(
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: widget.bombTargeting
                  ? AppColors.accentGold
                  : AppColors.border,
              width: widget.bombTargeting ? 2.0 : 1.2,
            ),
          ),
          child: gridColumn,
        );

        if (needsVerticalScroll) {
          return SingleChildScrollView(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Center(child: boardContainer),
          );
        }

        if (cols <= 9) {
          return Center(child: boardContainer);
        }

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

class _CellTile extends StatefulWidget {
  final Cell cell;
  final double size;
  final bool isFlagsMode;
  final bool isHighlighted;
  final bool inHoldPreview;
  final bool isHoldCenter;

  const _CellTile({
    required this.cell,
    required this.size,
    required this.isFlagsMode,
    required this.isHighlighted,
    required this.inHoldPreview,
    required this.isHoldCenter,
  });

  @override
  State<_CellTile> createState() => _CellTileState();
}

class _CellTileState extends State<_CellTile>
    with SingleTickerProviderStateMixin {
  late final AnimationController _blastController;
  bool _wasExploded = false;

  @override
  void initState() {
    super.initState();
    _blastController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );
    _wasExploded = widget.cell.exploded;
    if (_wasExploded) {
      _blastController.forward(from: 0);
    }
  }

  @override
  void didUpdateWidget(covariant _CellTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.cell.exploded && !_wasExploded) {
      _wasExploded = true;
      _blastController.forward(from: 0);
    } else if (!widget.cell.exploded && _wasExploded) {
      _wasExploded = false;
      _blastController.reset();
    }
  }

  @override
  void dispose() {
    _blastController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cell = widget.cell;
    final size = widget.size;

    Color bgColor = AppColors.cellHidden;
    Color borderColor = AppColors.cellHiddenBorder;
    Widget? content;

    if (widget.isFlagsMode && cell.isClaimed) {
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
          ? const Color(0xFFDC2626)
          : AppColors.cellRevealed;
      borderColor =
          cell.exploded ? const Color(0xFFFDE047) : const Color(0xFF1E293B);

      if (cell.hasMine) {
        content = Icon(
          Icons.crisis_alert_rounded,
          size: size * 0.68,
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
    } else if (!widget.isFlagsMode && cell.isFlagged) {
      bgColor = AppColors.accentGold.withValues(alpha: 0.18);
      borderColor = AppColors.accentGold;
      content = Icon(
        Icons.flag_rounded,
        size: size * 0.62,
        color: AppColors.accentGold,
      );
    }

    if (widget.isHighlighted) {
      borderColor = AppColors.cellHighlight;
    }

    Widget tile = AnimatedContainer(
      duration: const Duration(milliseconds: 120),
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(
          color: borderColor,
          width: widget.isHighlighted ? 1.8 : 0.7,
        ),
      ),
      child: content,
    );

    if (widget.inHoldPreview || cell.exploded) {
      tile = SizedBox(
        width: size,
        height: size,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            tile,
            if (widget.inHoldPreview)
              Positioned.fill(
                child: IgnorePointer(
                  child: Container(
                    decoration: BoxDecoration(
                      color: widget.isHoldCenter
                          ? AppColors.player1.withValues(alpha: 0.38)
                          : AppColors.player1.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(
                        color: widget.isHoldCenter
                            ? Colors.white
                            : AppColors.player1,
                        width: widget.isHoldCenter ? 1.8 : 1.1,
                      ),
                    ),
                  ),
                ),
              ),
            if (cell.exploded)
              Positioned.fill(
                child: IgnorePointer(
                  child: AnimatedBuilder(
                    animation: _blastController,
                    builder: (context, _) {
                      final t = _blastController.value;
                      if (t <= 0 || t >= 1) return const SizedBox.shrink();
                      final opacity = (1.0 - t).clamp(0.0, 1.0);
                      final scale = 0.5 + t * 1.45;
                      return Transform.scale(
                        scale: scale,
                        child: Container(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: RadialGradient(
                              colors: [
                                Colors.white.withValues(alpha: opacity),
                                const Color(0xFFFACC15)
                                    .withValues(alpha: opacity * 0.9),
                                const Color(0xFFEA580C)
                                    .withValues(alpha: opacity * 0.75),
                                Colors.transparent,
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
          ],
        ),
      );
    }

    return tile;
  }
}
