import 'dart:collection';
import 'dart:math';

import '../models/cell.dart';
import '../models/game_mode.dart';

class FlagsMoveResult {
  final bool valid;
  final int minesFound;
  final bool usedBomb;
  final bool turnChanged;
  final PlayerSide? winner;

  const FlagsMoveResult({
    required this.valid,
    this.minesFound = 0,
    this.usedBomb = false,
    this.turnChanged = false,
    this.winner,
  });

  static const invalid = FlagsMoveResult(valid: false);
}

/// Motor oficial del modo PvP Flags (fiel a Windows Live Messenger Minesweeper Flags).
/// - Tablero 16x16 con 51 minas.
/// - Gana el primero en reclamar 26 minas.
/// - Si destapas una mina: +1 punto, colocas tu bandera y vuelves a jugar.
/// - Si destapas un número o casilla vacía: pasa el turno.
/// - Bomba 5x5: 1 uso por jugador, solo disponible cuando vas perdiendo.
class FlagsEngine {
  static const int boardRows = 16;
  static const int boardCols = 16;
  static const int totalMines = 51;
  static const int targetMinesToWin = 26;

  final int seed;
  late final List<List<Cell>> grid;

  PlayerSide currentTurn = PlayerSide.player1;
  PlayerSide? winner;

  int scoreP1 = 0;
  int scoreP2 = 0;

  bool bombUsedP1 = false;
  bool bombUsedP2 = false;

  int currentStreak = 0;
  int maxStreakP1 = 0;
  int maxStreakP2 = 0;

  Set<GridPoint> lastMoveCells = {};
  Set<GridPoint> lastMoveP1 = {};
  Set<GridPoint> lastMoveP2 = {};
  PlayerSide? lastMoveBy;

  FlagsEngine({int? seed}) : seed = seed ?? Random().nextInt(1 << 30) {
    _initBoard();
  }

  void _initBoard() {
    grid = List.generate(
      boardRows,
      (r) => List.generate(boardCols, (c) => Cell(row: r, col: c)),
    );

    final rng = Random(seed);
    final positions = List<int>.generate(boardRows * boardCols, (i) => i);
    // Fisher-Yates shuffle determinista para que ambos dispositivos generen el mismo tablero.
    for (int i = positions.length - 1; i > 0; i--) {
      final j = rng.nextInt(i + 1);
      final tmp = positions[i];
      positions[i] = positions[j];
      positions[j] = tmp;
    }

    for (int i = 0; i < totalMines; i++) {
      final pos = positions[i];
      final r = pos ~/ boardCols;
      final c = pos % boardCols;
      grid[r][c].hasMine = true;
    }

    for (int r = 0; r < boardRows; r++) {
      for (int c = 0; c < boardCols; c++) {
        if (!grid[r][c].hasMine) {
          grid[r][c].adjacentMines = _countAdjacentMines(r, c);
        }
      }
    }
  }

  int _countAdjacentMines(int row, int col) {
    int count = 0;
    for (int dr = -1; dr <= 1; dr++) {
      for (int dc = -1; dc <= 1; dc++) {
        if (dr == 0 && dc == 0) continue;
        final nr = row + dr;
        final nc = col + dc;
        if (_inBounds(nr, nc) && grid[nr][nc].hasMine) {
          count++;
        }
      }
    }
    return count;
  }

  bool _inBounds(int r, int c) =>
      r >= 0 && r < boardRows && c >= 0 && c < boardCols;

  bool get isGameOver => winner != null;

  int get remainingMines => totalMines - scoreP1 - scoreP2;

  int scoreOf(PlayerSide side) => side == PlayerSide.player1 ? scoreP1 : scoreP2;

  bool hasBombLeft(PlayerSide side) =>
      side == PlayerSide.player1 ? !bombUsedP1 : !bombUsedP2;

  /// En MSN Messenger la bomba 5x5 solo puede usarse una vez y únicamente si vas perdiendo.
  bool canUseBomb(PlayerSide side) {
    if (isGameOver) return false;
    if (currentTurn != side) return false;
    if (!hasBombLeft(side)) return false;
    return scoreOf(side) < scoreOf(side.opponent);
  }

  FlagsMoveResult tapCell(int row, int col) {
    if (isGameOver || !_inBounds(row, col)) return FlagsMoveResult.invalid;
    final cell = grid[row][col];
    if (cell.isOpenOrClaimed) return FlagsMoveResult.invalid;

    final actor = currentTurn;
    lastMoveBy = actor;
    lastMoveCells = {GridPoint(row, col)};
    if (actor == PlayerSide.player1) {
      lastMoveP1 = {GridPoint(row, col)};
    } else {
      lastMoveP2 = {GridPoint(row, col)};
    }

    if (cell.hasMine) {
      cell.claimedBy = actor;
      cell.isRevealed = true;
      _incrementScore(actor);
      currentStreak++;
      if (actor == PlayerSide.player1 && currentStreak > maxStreakP1) {
        maxStreakP1 = currentStreak;
      } else if (actor == PlayerSide.player2 && currentStreak > maxStreakP2) {
        maxStreakP2 = currentStreak;
      }

      _checkWinner();
      return FlagsMoveResult(
        valid: true,
        minesFound: 1,
        turnChanged: false,
        winner: winner,
      );
    } else {
      _floodReveal(row, col);
      currentStreak = 0;
      currentTurn = actor.opponent;
      return FlagsMoveResult(
        valid: true,
        minesFound: 0,
        turnChanged: true,
        winner: winner,
      );
    }
  }

  /// Lanza la bomba 5x5 centrada en (row, col): reclama todas las minas dentro
  /// y revela las casillas seguras del área; al finalizar pasa el turno.
  FlagsMoveResult useBomb(int row, int col) {
    if (!_inBounds(row, col)) return FlagsMoveResult.invalid;
    final actor = currentTurn;
    if (!canUseBomb(actor)) return FlagsMoveResult.invalid;

    if (actor == PlayerSide.player1) {
      bombUsedP1 = true;
    } else {
      bombUsedP2 = true;
    }

    lastMoveBy = actor;
    final affected = <GridPoint>{};
    int minesFound = 0;

    for (int dr = -2; dr <= 2; dr++) {
      for (int dc = -2; dc <= 2; dc++) {
        final nr = row + dr;
        final nc = col + dc;
        if (!_inBounds(nr, nc)) continue;
        final cell = grid[nr][nc];
        affected.add(GridPoint(nr, nc));
        if (cell.isOpenOrClaimed) continue;

        if (cell.hasMine) {
          cell.claimedBy = actor;
          cell.isRevealed = true;
          _incrementScore(actor);
          minesFound++;
        } else {
          _floodReveal(nr, nc);
        }
      }
    }

    lastMoveCells = affected;
    if (actor == PlayerSide.player1) {
      lastMoveP1 = affected;
    } else {
      lastMoveP2 = affected;
    }
    currentStreak = 0;
    _checkWinner();
    if (!isGameOver) {
      currentTurn = actor.opponent;
    }

    return FlagsMoveResult(
      valid: true,
      minesFound: minesFound,
      usedBomb: true,
      turnChanged: !isGameOver,
      winner: winner,
    );
  }

  void _incrementScore(PlayerSide side) {
    if (side == PlayerSide.player1) {
      scoreP1++;
    } else {
      scoreP2++;
    }
  }

  void _checkWinner() {
    if (scoreP1 >= targetMinesToWin) {
      winner = PlayerSide.player1;
    } else if (scoreP2 >= targetMinesToWin) {
      winner = PlayerSide.player2;
    }
  }

  void _floodReveal(int startRow, int startCol) {
    final queue = Queue<GridPoint>()..add(GridPoint(startRow, startCol));
    while (queue.isNotEmpty) {
      final pt = queue.removeFirst();
      final cell = grid[pt.row][pt.col];
      if (cell.isOpenOrClaimed || cell.hasMine) continue;
      cell.isRevealed = true;

      if (cell.adjacentMines == 0) {
        for (int dr = -1; dr <= 1; dr++) {
          for (int dc = -1; dc <= 1; dc++) {
            if (dr == 0 && dc == 0) continue;
            final nr = pt.row + dr;
            final nc = pt.col + dc;
            if (_inBounds(nr, nc)) {
              final next = grid[nr][nc];
              if (!next.isOpenOrClaimed && !next.hasMine) {
                queue.add(GridPoint(nr, nc));
              }
            }
          }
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
