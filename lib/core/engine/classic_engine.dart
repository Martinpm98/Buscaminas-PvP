import 'dart:collection';
import 'dart:math';

import '../models/cell.dart';
import '../models/game_mode.dart';

enum ClassicStatus { playing, won, lost }

/// Motor de Buscaminas clásico usado tanto en Solitario como en PvP Clásico.
/// - En Solitario: el primer toque siempre es seguro (las minas se colocan después).
/// - En PvP Clásico: ambos jugadores reciben la misma semilla y una apertura inicial
///   idéntica segura para garantizar un duelo justo desde el segundo 0.
class ClassicEngine {
  final BoardSize size;
  final int seed;
  final bool deterministicOpening;

  late final List<List<Cell>> grid;
  bool _minesPlaced = false;
  ClassicStatus status = ClassicStatus.playing;
  int revealedSafeCount = 0;
  int flagsPlaced = 0;

  ClassicEngine({
    required this.size,
    int? seed,
    this.deterministicOpening = false,
  }) : seed = seed ?? Random().nextInt(1 << 30) {
    grid = List.generate(
      size.rows,
      (r) => List.generate(size.cols, (c) => Cell(row: r, col: c)),
    );

    if (deterministicOpening) {
      final centerR = size.rows ~/ 2;
      final centerC = size.cols ~/ 2;
      _placeMines(avoidRow: centerR, avoidCol: centerC);
      reveal(centerR, centerC);
    }
  }

  int get rows => size.rows;
  int get cols => size.cols;
  int get totalMines => size.mines;
  int get totalSafeCells => rows * cols - totalMines;
  int get remainingFlags => totalMines - flagsPlaced;

  double get progress =>
      totalSafeCells == 0 ? 0.0 : (revealedSafeCount / totalSafeCells).clamp(0.0, 1.0);

  bool get isGameOver => status != ClassicStatus.playing;

  bool _inBounds(int r, int c) => r >= 0 && r < rows && c >= 0 && c < cols;

  void _placeMines({required int avoidRow, required int avoidCol}) {
    final rng = Random(seed);
    final candidates = <int>[];
    for (int r = 0; r < rows; r++) {
      for (int c = 0; c < cols; c++) {
        if ((r - avoidRow).abs() <= 1 && (c - avoidCol).abs() <= 1) continue;
        candidates.add(r * cols + c);
      }
    }

    for (int i = candidates.length - 1; i > 0; i--) {
      final j = rng.nextInt(i + 1);
      final tmp = candidates[i];
      candidates[i] = candidates[j];
      candidates[j] = tmp;
    }

    for (int i = 0; i < totalMines && i < candidates.length; i++) {
      final pos = candidates[i];
      grid[pos ~/ cols][pos % cols].hasMine = true;
    }

    for (int r = 0; r < rows; r++) {
      for (int c = 0; c < cols; c++) {
        if (!grid[r][c].hasMine) {
          int count = 0;
          for (final n in neighborsOf(r, c)) {
            if (n.hasMine) count++;
          }
          grid[r][c].adjacentMines = count;
        }
      }
    }
    _minesPlaced = true;
  }

  bool reveal(int row, int col) {
    if (isGameOver || !_inBounds(row, col)) return false;
    final cell = grid[row][col];
    if (cell.isRevealed || cell.isFlagged) return false;

    if (!_minesPlaced) {
      _placeMines(avoidRow: row, avoidCol: col);
    }

    if (cell.hasMine) {
      cell.isRevealed = true;
      cell.exploded = true;
      status = ClassicStatus.lost;
      _revealAllMines();
      return true;
    }

    _floodReveal(row, col);
    if (revealedSafeCount >= totalSafeCells) {
      status = ClassicStatus.won;
      _autoFlagRemainingMines();
    }
    return true;
  }

  bool toggleFlag(int row, int col) {
    if (isGameOver || !_inBounds(row, col)) return false;
    final cell = grid[row][col];
    if (cell.isRevealed) return false;
    cell.isFlagged = !cell.isFlagged;
    flagsPlaced += cell.isFlagged ? 1 : -1;
    return true;
  }

  /// Chord: al tocar un número ya revelado con tantas banderas adyacentes como indica,
  /// abre automáticamente el resto de vecinas sin bandera.
  bool chord(int row, int col) {
    if (isGameOver || !_inBounds(row, col)) return false;
    final cell = grid[row][col];
    if (!cell.isRevealed || cell.adjacentMines == 0) return false;

    final neighbors = neighborsOf(row, col);
    final flaggedCount = neighbors.where((n) => n.isFlagged).length;
    if (flaggedCount != cell.adjacentMines) return false;

    bool changed = false;
    for (final n in neighbors) {
      if (!n.isRevealed && !n.isFlagged) {
        if (reveal(n.row, n.col)) changed = true;
        if (isGameOver) break;
      }
    }
    return changed;
  }

  void _floodReveal(int startRow, int startCol) {
    final queue = Queue<GridPoint>()..add(GridPoint(startRow, startCol));
    while (queue.isNotEmpty) {
      final pt = queue.removeFirst();
      final cell = grid[pt.row][pt.col];
      if (cell.isRevealed || cell.isFlagged || cell.hasMine) continue;
      cell.isRevealed = true;
      revealedSafeCount++;

      if (cell.adjacentMines == 0) {
        for (final n in neighborsOf(pt.row, pt.col)) {
          if (!n.isRevealed && !n.isFlagged && !n.hasMine) {
            queue.add(GridPoint(n.row, n.col));
          }
        }
      }
    }
  }

  void _revealAllMines() {
    for (final row in grid) {
      for (final cell in row) {
        if (cell.hasMine) {
          cell.isRevealed = true;
        }
      }
    }
  }

  void _autoFlagRemainingMines() {
    for (final row in grid) {
      for (final cell in row) {
        if (cell.hasMine && !cell.isFlagged) {
          cell.isFlagged = true;
          flagsPlaced++;
        }
      }
    }
  }

  List<Cell> neighborsOf(int row, int col) {
    final result = <Cell>[];
    for (int dr = -1; dr <= 1; dr++) {
      for (int dc = -1; dc <= 1; dc++) {
        if (dr == 0 && dc == 0) continue;
        final nr = row + dr;
        final nc = col + dc;
        if (_inBounds(nr, nc)) {
          result.add(grid[nr][nc]);
        }
      }
    }
    return result;
  }
}
