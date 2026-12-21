import 'dart:math';

import '../engine/flags_engine.dart';
import '../models/cell.dart';
import '../models/game_mode.dart';

class FlagsAiDecision {
  final int row;
  final int col;
  final bool useBomb;

  const FlagsAiDecision({
    required this.row,
    required this.col,
    this.useBomb = false,
  });
}

/// Inteligencia artificial para PvP Flags con niveles Baja, Media y Alta.
/// Solo utiliza información visible del tablero (sin hacer trampa).
class FlagsAi {
  final AiDifficulty difficulty;
  final Random _rng;

  FlagsAi({required this.difficulty, int? seed}) : _rng = Random(seed);

  FlagsAiDecision chooseMove(FlagsEngine engine, PlayerSide aiSide) {
    final guaranteedMines = <GridPoint>{};
    final guaranteedSafe = <GridPoint>{};
    final mineProbabilities = <GridPoint, double>{};

    // Analizar todas las casillas numéricas reveladas.
    for (int r = 0; r < FlagsEngine.boardRows; r++) {
      for (int c = 0; c < FlagsEngine.boardCols; c++) {
        final cell = engine.grid[r][c];
        if (!cell.isRevealed || cell.hasMine || cell.adjacentMines == 0) continue;

        final neighbors = engine.neighborsOf(r, c);
        final claimed = neighbors.where((n) => n.isClaimed).length;
        final hidden = neighbors.where((n) => !n.isOpenOrClaimed).toList();
        if (hidden.isEmpty) continue;

        final remaining = cell.adjacentMines - claimed;
        if (remaining <= 0) {
          for (final h in hidden) {
            guaranteedSafe.add(GridPoint(h.row, h.col));
          }
        } else if (remaining == hidden.length) {
          for (final h in hidden) {
            guaranteedMines.add(GridPoint(h.row, h.col));
          }
        } else {
          final p = remaining / hidden.length;
          for (final h in hidden) {
            final pt = GridPoint(h.row, h.col);
            final prev = mineProbabilities[pt] ?? 0.0;
            if (p > prev) mineProbabilities[pt] = p;
          }
        }
      }
    }

    // Evaluar uso estratégico de la bomba 5x5 si la IA va perdiendo.
    if (engine.canUseBomb(aiSide)) {
      final deficit = engine.scoreOf(aiSide.opponent) - engine.scoreOf(aiSide);
      final shouldConsiderBomb = switch (difficulty) {
        AiDifficulty.low => deficit >= 6 && _rng.nextDouble() < 0.25,
        AiDifficulty.medium => deficit >= 4 && _rng.nextDouble() < 0.5,
        AiDifficulty.high => deficit >= 3,
      };
      if (shouldConsiderBomb) {
        final bombTarget = _findBestBombCenter(
          engine,
          guaranteedMines,
          guaranteedSafe,
          mineProbabilities,
        );
        if (bombTarget != null) {
          return FlagsAiDecision(
            row: bombTarget.row,
            col: bombTarget.col,
            useBomb: true,
          );
        }
      }
    }

    // 1. Minas deducidas al 100%.
    if (guaranteedMines.isNotEmpty) {
      final useDeductionChance = switch (difficulty) {
        AiDifficulty.low => 0.45,
        AiDifficulty.medium => 0.80,
        AiDifficulty.high => 1.0,
      };
      if (_rng.nextDouble() <= useDeductionChance) {
        final list = guaranteedMines.toList();
        final pick = list[_rng.nextInt(list.length)];
        return FlagsAiDecision(row: pick.row, col: pick.col);
      }
    }

    // 2. Candidatos con mayor probabilidad (en Media y Alta).
    if (difficulty != AiDifficulty.low && mineProbabilities.isNotEmpty) {
      final filtered = mineProbabilities.entries
          .where((e) => !guaranteedSafe.contains(e.key))
          .toList();
      if (filtered.isNotEmpty) {
        filtered.sort((a, b) => b.value.compareTo(a.value));
        final bestProb = filtered.first.value;
        if (difficulty == AiDifficulty.high || bestProb >= 0.45) {
          final top = filtered.where((e) => (e.value - bestProb).abs() < 0.05).toList();
          final pick = top[_rng.nextInt(top.length)].key;
          return FlagsAiDecision(row: pick.row, col: pick.col);
        }
      }
    }

    // 3. Elegir una casilla oculta evitando las seguras conocidas (en Media/Alta).
    final allHidden = <GridPoint>[];
    final nonSafeHidden = <GridPoint>[];
    for (int r = 0; r < FlagsEngine.boardRows; r++) {
      for (int c = 0; c < FlagsEngine.boardCols; c++) {
        if (!engine.grid[r][c].isOpenOrClaimed) {
          final pt = GridPoint(r, c);
          allHidden.add(pt);
          if (!guaranteedSafe.contains(pt)) {
            nonSafeHidden.add(pt);
          }
        }
      }
    }

    final pool = (difficulty != AiDifficulty.low && nonSafeHidden.isNotEmpty)
        ? nonSafeHidden
        : allHidden;
    final pick = pool[_rng.nextInt(pool.length)];
    return FlagsAiDecision(row: pick.row, col: pick.col);
  }

  GridPoint? _findBestBombCenter(
    FlagsEngine engine,
    Set<GridPoint> guaranteedMines,
    Set<GridPoint> guaranteedSafe,
    Map<GridPoint, double> probs,
  ) {
    final totalHidden = _countHidden(engine);
    if (totalHidden == 0) return null;
    final baseProb = engine.remainingMines / totalHidden;

    GridPoint? bestCenter;
    double bestScore = 0;

    for (int r = 2; r < FlagsEngine.boardRows - 2; r++) {
      for (int c = 2; c < FlagsEngine.boardCols - 2; c++) {
        double expected = 0;
        for (int dr = -2; dr <= 2; dr++) {
          for (int dc = -2; dc <= 2; dc++) {
            final nr = r + dr;
            final nc = c + dc;
            if (engine.grid[nr][nc].isOpenOrClaimed) continue;
            final pt = GridPoint(nr, nc);
            if (guaranteedMines.contains(pt)) {
              expected += 1.0;
            } else if (guaranteedSafe.contains(pt)) {
              expected += 0.0;
            } else {
              expected += probs[pt] ?? baseProb;
            }
          }
        }
        if (expected > bestScore) {
          bestScore = expected;
          bestCenter = GridPoint(r, c);
        }
      }
    }

    final minThreshold = difficulty == AiDifficulty.high ? 3.2 : 2.5;
    return bestScore >= minThreshold ? bestCenter : null;
  }

  int _countHidden(FlagsEngine engine) {
    int count = 0;
    for (final row in engine.grid) {
      for (final cell in row) {
        if (!cell.isOpenOrClaimed) count++;
      }
    }
    return count;
  }
}
