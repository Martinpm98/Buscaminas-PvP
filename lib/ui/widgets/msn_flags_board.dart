import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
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
/// - Vista previa 5x5 interactiva al mantener presionado/arrastrar en modo Bomba.
class MsnFlagsBoardWidget extends StatefulWidget {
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
  State<MsnFlagsBoardWidget> createState() => _MsnFlagsBoardWidgetState();
}

class _MsnFlagsBoardWidgetState extends State<MsnFlagsBoardWidget> {
  final Set<int> _activePointers = {};
  GridPoint? _bombPreviewCenter;
  GridPoint? _holdCell;
  Offset? _holdStartGlobal;
  bool _holdCancelled = false;
  bool _showHoldPreview = false;
  Timer? _previewTimer;

  @override
  void dispose() {
    _previewTimer?.cancel();
    super.dispose();
  }

  void _cancelPreviewTimer() {
    _previewTimer?.cancel();
    _previewTimer = null;
  }

  @override
  void didUpdateWidget(covariant MsnFlagsBoardWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.bombTargeting && _bombPreviewCenter != null) {
      _bombPreviewCenter = null;
    }
    if (widget.bombTargeting && _holdCell != null) {
      _cancelPreviewTimer();
      _holdCell = null;
      _showHoldPreview = false;
    }
  }

  GridPoint? _pointFromOffset(
    Offset localPosition,
    double cellSize,
    int rows,
    int cols,
  ) {
    final dx = localPosition.dx;
    final dy = localPosition.dy;
    if (dx < 0 || dy < 0 || dx >= cols * cellSize || dy >= rows * cellSize) {
      return null;
    }
    final col = (dx ~/ cellSize).clamp(0, cols - 1);
    final row = (dy ~/ cellSize).clamp(0, rows - 1);
    return GridPoint(row, col);
  }

  bool _isInBombPreview(int r, int c) {
    final center = _bombPreviewCenter;
    if (center == null) return false;
    return (r - center.row).abs() <= 2 && (c - center.col).abs() <= 2;
  }

  bool _isInHoldPreview(int r, int c) {
    final center = _holdCell;
    if (center == null || !_showHoldPreview) return false;
    final centerCell = widget.grid[center.row][center.col];
    if (!centerCell.isRevealed ||
        centerCell.hasMine ||
        centerCell.isClaimed ||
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
        const chrome = 22.0;
        final availWidth = math.max(120.0, constraints.maxWidth - chrome);
        final availHeight = math.max(120.0, constraints.maxHeight - chrome);
        final cellSize = math
            .min(availWidth / cols, availHeight / rows)
            .floorToDouble()
            .clamp(14.0, 42.0);

        Widget gridWidget = Column(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(rows, (r) {
            return Row(
              mainAxisSize: MainAxisSize.min,
              children: List.generate(cols, (c) {
                final cell = widget.grid[r][c];
                final pt = GridPoint(r, c);
                Color? bracketColor;
                if (widget.lastMoveP1.contains(pt)) {
                  bracketColor = MsnPalette.p1Blue;
                } else if (widget.lastMoveP2.contains(pt)) {
                  bracketColor = MsnPalette.p2Red;
                }
                final inPreview = _isInBombPreview(r, c);
                final isPreviewCenter = _bombPreviewCenter == pt;
                final inHold = !widget.bombTargeting && _isInHoldPreview(r, c);
                final isHoldCenter = !widget.bombTargeting && _holdCell == pt;

                return _MsnCellTile(
                  cell: cell,
                  size: cellSize,
                  bracketColor: bracketColor,
                  inBombPreview: inPreview,
                  isBombPreviewCenter: isPreviewCenter,
                  inHoldPreview: inHold,
                  isHoldCenter: isHoldCenter,
                );
              }),
            );
          }),
        );

        // En modo normal: mantener presionada una casilla muestra vista previa 3x3
        // de las cercanas; al soltar hace el toque normal, y al arrastrar se cancela.
        if (widget.bombTargeting) {
          gridWidget = Listener(
            behavior: HitTestBehavior.opaque,
            onPointerDown: (event) {
              final pt = _pointFromOffset(
                event.localPosition,
                cellSize,
                rows,
                cols,
              );
              if (pt != null) {
                HapticFeedback.selectionClick();
              }
              setState(() => _bombPreviewCenter = pt);
            },
            onPointerMove: (event) {
              final pt = _pointFromOffset(
                event.localPosition,
                cellSize,
                rows,
                cols,
              );
              if (pt != _bombPreviewCenter) {
                if (pt != null) HapticFeedback.selectionClick();
                setState(() => _bombPreviewCenter = pt);
              }
            },
            onPointerUp: (event) {
              final target = _bombPreviewCenter;
              setState(() => _bombPreviewCenter = null);
              if (target != null) {
                widget.onCellTap(target.row, target.col);
              }
            },
            onPointerCancel: (_) {
              setState(() => _bombPreviewCenter = null);
            },
            child: gridWidget,
          );
        } else {
          gridWidget = Listener(
            behavior: HitTestBehavior.opaque,
            onPointerDown: (event) {
              _activePointers.add(event.pointer);
              if (_activePointers.length > 1) {
                _cancelPreviewTimer();
                setState(() {
                  _holdCell = null;
                  _holdCancelled = true;
                  _showHoldPreview = false;
                });
                return;
              }
              final pt = _pointFromOffset(
                event.localPosition,
                cellSize,
                rows,
                cols,
              );
              _cancelPreviewTimer();
              setState(() {
                _holdCell = pt;
                _holdStartGlobal = event.position;
                _holdCancelled = false;
                _showHoldPreview = false;
              });
              if (pt != null) {
                final cell = widget.grid[pt.row][pt.col];
                if (cell.isRevealed &&
                    !cell.hasMine &&
                    !cell.isClaimed &&
                    cell.adjacentMines > 0) {
                  _previewTimer = Timer(const Duration(milliseconds: 180), () {
                    if (!mounted || _holdCancelled || _holdCell != pt) return;
                    HapticFeedback.selectionClick();
                    setState(() => _showHoldPreview = true);
                  });
                }
              }
            },
            onPointerMove: (event) {
              if (_holdCell == null || _holdStartGlobal == null) return;
              final dist = (event.position - _holdStartGlobal!).distance;
              if (dist > cellSize * 0.72) {
                _cancelPreviewTimer();
                HapticFeedback.selectionClick();
                setState(() {
                  _holdCell = null;
                  _holdCancelled = true;
                  _showHoldPreview = false;
                });
              }
            },
            onPointerUp: (event) {
              _activePointers.remove(event.pointer);
              _cancelPreviewTimer();
              final target = _holdCell;
              final cancelled = _holdCancelled;
              setState(() {
                _holdCell = null;
                _holdStartGlobal = null;
                _holdCancelled = false;
                _showHoldPreview = false;
              });
              if (!cancelled && target != null) {
                widget.onCellTap(target.row, target.col);
              }
            },
            onPointerCancel: (event) {
              _activePointers.remove(event.pointer);
              _cancelPreviewTimer();
              setState(() {
                _holdCell = null;
                _holdStartGlobal = null;
                _holdCancelled = true;
                _showHoldPreview = false;
              });
            },
            child: gridWidget,
          );
        }

        final board = Container(
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: const Color(0xFF1A2029),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: widget.bombTargeting
                  ? MsnPalette.bombGold
                  : const Color(0xFF4B5563),
              width: widget.bombTargeting ? 2.5 : 2.0,
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0x88000000),
                blurRadius: 10,
                offset: Offset(0, 3),
              ),
            ],
          ),
          child: gridWidget,
        );

        return InteractiveViewer(
          panEnabled: !widget.bombTargeting,
          scaleEnabled: !widget.bombTargeting,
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
  final bool inBombPreview;
  final bool isBombPreviewCenter;
  final bool inHoldPreview;
  final bool isHoldCenter;

  const _MsnCellTile({
    required this.cell,
    required this.size,
    required this.bracketColor,
    required this.inBombPreview,
    required this.isBombPreviewCenter,
    required this.inHoldPreview,
    required this.isHoldCenter,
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

    if (bracketColor != null || inBombPreview || inHoldPreview) {
      content = Stack(
        children: [
          content,
          if (bracketColor != null)
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: _CornerBracketsPainter(color: bracketColor!),
                ),
              ),
            ),
          if (inHoldPreview)
            Positioned.fill(
              child: IgnorePointer(
                child: Container(
                  decoration: BoxDecoration(
                    color: isHoldCenter
                        ? const Color(0x66FFFFFF)
                        : const Color(0x33FFFFFF),
                    border: Border.all(
                      color: isHoldCenter
                          ? Colors.white
                          : const Color(0xCCFFF59D),
                      width: isHoldCenter ? 2.0 : 1.1,
                    ),
                  ),
                ),
              ),
            ),
          if (inBombPreview)
            Positioned.fill(
              child: IgnorePointer(
                child: Container(
                  decoration: BoxDecoration(
                    color: isBombPreviewCenter
                        ? const Color(0x99EF4444)
                        : const Color(0x66FF9800),
                    border: Border.all(
                      color: isBombPreviewCenter
                          ? Colors.white
                          : const Color(0xFFFFE066),
                      width: isBombPreviewCenter ? 1.8 : 1.0,
                    ),
                  ),
                  child: isBombPreviewCenter
                      ? Center(
                          child: Container(
                            width: size * 0.34,
                            height: size * 0.34,
                            decoration: const BoxDecoration(
                              color: Colors.white,
                              shape: BoxShape.circle,
                            ),
                          ),
                        )
                      : null,
                ),
              ),
            ),
        ],
      );
    }

    return content;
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

    canvas.drawLine(const Offset(pad, pad), Offset(pad + len, pad), paint);
    canvas.drawLine(const Offset(pad, pad), Offset(pad, pad + len), paint);
    canvas.drawLine(Offset(w - len, pad), Offset(w, pad), paint);
    canvas.drawLine(Offset(w, pad), Offset(w, pad + len), paint);
    canvas.drawLine(Offset(pad, h - len), Offset(pad, h), paint);
    canvas.drawLine(Offset(pad, h), Offset(pad + len, h), paint);
    canvas.drawLine(Offset(w - len, h), Offset(w, h), paint);
    canvas.drawLine(Offset(w, h - len), Offset(w, h), paint);
  }

  @override
  bool shouldRepaint(covariant _CornerBracketsPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Botón clásico de Bomba 5x5 de Windows Live Messenger (BLUE y RED):
/// - Disponible: fondo brillante azul/naranja con bomba negra esférica y mecha dorada.
/// - Usada: fondo azul/naranja con X blanca de contorno negro y bomba oscura abajo a la derecha.
class MsnBombButton extends StatelessWidget {
  final bool isBlue;
  final bool hasBombLeft;
  final bool canActivate;
  final bool isSelected;
  final VoidCallback? onTap;

  const MsnBombButton({
    super.key,
    required this.isBlue,
    required this.hasBombLeft,
    required this.canActivate,
    required this.isSelected,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final bgColors = isBlue
        ? const [Color(0xFFC8EEFF), Color(0xFF72CAFA), Color(0xFFB5E6FF)]
        : const [Color(0xFFFFD1A6), Color(0xFFFF7A18), Color(0xFFFFB703)];

    final borderColor = isSelected
        ? const Color(0xFFFFEE55)
        : isBlue
            ? const Color(0xFF0E4A9E)
            : const Color(0xFF9A280A);

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        width: 36,
        height: 27,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: bgColors,
          ),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: borderColor,
            width: isSelected ? 2.2 : 1.6,
          ),
          boxShadow: (canActivate || isSelected)
              ? [
                  BoxShadow(
                    color: MsnPalette.bombGold.withValues(alpha: 0.75),
                    blurRadius: 7,
                  ),
                ]
              : null,
        ),
        child: CustomPaint(
          painter: _MsnBombIconPainter(
            hasBombLeft: hasBombLeft,
            dimmed: hasBombLeft && !canActivate && !isSelected,
          ),
        ),
      ),
    );
  }
}

class _MsnBombIconPainter extends CustomPainter {
  final bool hasBombLeft;
  final bool dimmed;

  const _MsnBombIconPainter({
    required this.hasBombLeft,
    required this.dimmed,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Brillo superior estilo botón glossy MSN
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(2, 1.5, w - 4, h * 0.34),
        const Radius.circular(3),
      ),
      Paint()..color = const Color(0x55FFFFFF),
    );

    if (hasBombLeft) {
      // Bomba clásica redonda negra con brillo blanco y mecha dorada encendida
      final center = Offset(w * 0.44, h * 0.58);
      final radius = h * 0.33;

      // Mecha y chispa amarilla/dorada
      final fusePath = Path()
        ..moveTo(center.dx + radius * 0.45, center.dy - radius * 0.72)
        ..quadraticBezierTo(w * 0.64, h * 0.16, w * 0.76, h * 0.28);
      canvas.drawPath(
        fusePath,
        Paint()
          ..color = const Color(0xFF4B382A)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(w * 0.73, h * 0.27),
          width: w * 0.24,
          height: h * 0.24,
        ),
        Paint()
          ..color = dimmed ? const Color(0xFFCA8A04) : const Color(0xFFFACC15),
      );

      // Tapa pequeña de la mecha
      canvas.drawRect(
        Rect.fromCenter(
          center: Offset(center.dx + radius * 0.32, center.dy - radius * 0.76),
          width: radius * 0.55,
          height: radius * 0.38,
        ),
        Paint()..color = const Color(0xFF334155),
      );

      // Cuerpo esférico negro con brillo plateado/blanco
      final bombPaint = Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.4, -0.4),
          radius: 0.9,
          colors: const [
            Color(0xFFFFFFFF),
            Color(0xFF6B7280),
            Color(0xFF0B0F19),
          ],
          stops: const [0.0, 0.38, 0.85],
        ).createShader(Rect.fromCircle(center: center, radius: radius));
      canvas.drawCircle(center, radius, bombPaint);
    } else {
      // Estado USADO: bomba pequeña abajo a la derecha + X blanca con borde negro
      final miniCenter = Offset(w * 0.66, h * 0.66);
      final miniR = h * 0.24;
      canvas.drawCircle(
        miniCenter,
        miniR,
        Paint()
          ..shader = const RadialGradient(
            center: Alignment(-0.35, -0.35),
            colors: [Color(0xFFCBD5E1), Color(0xFF111827)],
          ).createShader(Rect.fromCircle(center: miniCenter, radius: miniR)),
      );

      final xRect = Rect.fromLTRB(w * 0.16, h * 0.18, w * 0.56, h * 0.76);
      final outlinePaint = Paint()
        ..color = const Color(0xFF111827)
        ..strokeWidth = 5.4
        ..strokeCap = StrokeCap.round;
      final fillPaint = Paint()
        ..color = Colors.white
        ..strokeWidth = 2.8
        ..strokeCap = StrokeCap.round;

      canvas.drawLine(xRect.topLeft, xRect.bottomRight, outlinePaint);
      canvas.drawLine(xRect.topRight, xRect.bottomLeft, outlinePaint);
      canvas.drawLine(xRect.topLeft, xRect.bottomRight, fillPaint);
      canvas.drawLine(xRect.topRight, xRect.bottomLeft, fillPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _MsnBombIconPainter oldDelegate) =>
      oldDelegate.hasBombLeft != hasBombLeft || oldDelegate.dimmed != dimmed;
}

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

    canvas.drawOval(
      Rect.fromLTRB(w * 0.18, h * 0.72, w * 0.82, h * 0.92),
      Paint()..color = const Color(0xFF111827),
    );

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

    canvas.drawPath(
      flagPath,
      Paint()
        ..color = const Color(0xFF111827)
        ..style = PaintingStyle.stroke
        ..strokeWidth = (w * 0.05).clamp(0.8, 1.4),
    );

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
