import 'dart:math';

import '../engine/classic_engine.dart';
import '../models/cell.dart';
import '../models/game_mode.dart';

/// IA para el modo PvP Clásico: resuelve su propio tablero paralelo
/// a una velocidad y precisión acordes al nivel de dificultad.
class ClassicAi {
  final AiDifficulty difficulty;
  final Random _rng;

  ClassicAi({required this.difficulty, int? seed}) : _rng = Random(seed);

  Duration get stepInterval => switch (difficulty) {
        AiDifficulty.low => const Duration(milliseconds: 1250),
        AiDifficulty.medium => const Duration(milliseconds: 780),
        AiDifficulty.high => const Duration(milliseconds: 460),
      };

  /// Ejecuta una acción de la IA sobre su tablero paralelo.
  void performStep(ClassicEngine engine) {
    if (engine.isGameOver) return;

    final knownMines = <GridPoint>{};
    final knownSafe = <GridPoint>{};

    for (int r = 0; r < engine.rows; r++) {
      for (int c = 0; c < engine.cols; c++) {
        final cell = engine.grid[r][c];
        if (!cell.isRevealed || cell.adjacentMines == 0) continue;

        final neighbors = engine.neighborsOf(r, c);
        final flagged = neighbors.where((n) => n.isFlagged).toList();
        final unrevealed =
            neighbors.where((n) => !n.isRevealed && !n.isFlagged).toList();
        if (unrevealed.isEmpty) continue;

        final remainingMines = cell.adjacentMines - flagged.length;
        if (remainingMines == 0) {
          for (final u in unrevealed) {
            knownSafe.add(GridPoint(u.row, u.col));
          }
        } else if (remainingMines == unrevealed.length) {
          for (final u in unrevealed) {
            knownMines.add(GridPoint(u.row, u.col));
          }
        }
      }
    }

    // 1. Marcar una mina segura para habilitar nuevas deducciones.
    if (knownMines.isNotEmpty) {
      final pick = knownMines.first;
      engine.toggleFlag(pick.row, pick.col);
      return;
    }

    // 2. Revelar una casilla segura deducida.
    if (knownSafe.isNotEmpty) {
      // En dificultad baja hay una pequeña probabilidad de descuido.
      if (difficulty == AiDifficulty.low && _rng.nextDouble() < 0.06) {
        _randomGuess(engine);
        return;
      }
      final list = knownSafe.toList();
      final pick = list[_rng.nextInt(list.length)];
      engine.reveal(pick.row, pick.col);
      return;
    }

    // 3. Sin deducción directa: elegir la casilla oculta con menor riesgo estimado.
    _smartGuess(engine);
  }

  void _smartGuess(ClassicEngine engine) {
    final candidates = <GridPoint>[];
    final risk = <GridPoint, double>{};

    for (int r = 0; r < engine.rows; r++) {
      for (int c = 0; c < engine.cols; c++) {
        final cell = engine.grid[r][c];
        if (!cell.isRevealed && !cell.isFlagged) {
          candidates.add(GridPoint(r, c));
        }
      }
    }
    if (candidates.isEmpty) return;

    for (int r = 0; r < engine.rows; r++) {
      for (int c = 0; c < engine.cols; c++) {
        final cell = engine.grid[r][c];
        if (!cell.isRevealed || cell.adjacentMines == 0) continue;
        final neighbors = engine.neighborsOf(r, c);
        final flagged = neighbors.where((n) => n.isFlagged).length;
        final unrevealed =
            neighbors.where((n) => !n.isRevealed && !n.isFlagged).toList();
        if (unrevealed.isEmpty) continue;
        final p = (cell.adjacentMines - flagged) / unrevealed.length;
        for (final u in unrevealed) {
          final pt = GridPoint(u.row, u.col);
          final prev = risk[pt] ?? 0.0;
          if (p > prev) risk[pt] = p;
        }
      }
    }

    if (difficulty == AiDifficulty.low) {
      _randomGuess(engine);
      return;
    }

    candidates.sort((a, b) {
      final ra = risk[a] ?? 0.20;
      final rb = risk[b] ?? 0.20;
      return ra.compareTo(rb);
    });

    final pick = candidates.first;
    engine.reveal(pick.row, pick.col);
  }

  void _randomGuess(ClassicEngine engine) {
    final candidates = <GridPoint>[];
    for (int r = 0; r < engine.rows; r++) {
      for (int c = 0; c < engine.cols; c++) {
        final cell = engine.grid[r][c];
        if (!cell.isRevealed && !cell.isFlagged) {
          candidates.add(GridPoint(r, c));
        }
      }
    }
    if (candidates.isEmpty) return;
    final pick = candidates[_rng.nextInt(candidates.length)];
    engine.reveal(pick.row, pick.col);
  }
}
