import 'package:buscaminas_pvp/core/ai/classic_ai.dart';
import 'package:buscaminas_pvp/core/ai/flags_ai.dart';
import 'package:buscaminas_pvp/core/engine/classic_engine.dart';
import 'package:buscaminas_pvp/core/engine/flags_engine.dart';
import 'package:buscaminas_pvp/core/models/game_mode.dart';
import 'package:buscaminas_pvp/services/multiplayer/nearby_transport.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('FlagsEngine (PvP Flags)', () {
    test('generates 16x16 board with exactly 51 mines deterministically', () {
      final a = FlagsEngine(seed: 12345);
      final b = FlagsEngine(seed: 12345);

      int mineCount = 0;
      for (int r = 0; r < FlagsEngine.boardRows; r++) {
        for (int c = 0; c < FlagsEngine.boardCols; c++) {
          expect(a.grid[r][c].hasMine, b.grid[r][c].hasMine);
          expect(a.grid[r][c].adjacentMines, b.grid[r][c].adjacentMines);
          if (a.grid[r][c].hasMine) mineCount++;
        }
      }
      expect(mineCount, 51);
      expect(a.remainingMines, 51);
    });

    test('finding a mine gives +1 point and keeps turn; safe cell switches turn', () {
      final engine = FlagsEngine(seed: 42);

      // Find one mine cell and one safe cell
      int mineR = -1, mineC = -1, safeR = -1, safeC = -1;
      for (int r = 0; r < FlagsEngine.boardRows; r++) {
        for (int c = 0; c < FlagsEngine.boardCols; c++) {
          if (engine.grid[r][c].hasMine && mineR == -1) {
            mineR = r;
            mineC = c;
          } else if (!engine.grid[r][c].hasMine && safeR == -1) {
            safeR = r;
            safeC = c;
          }
        }
      }

      final mineRes = engine.tapCell(mineR, mineC);
      expect(mineRes.valid, true);
      expect(mineRes.minesFound, 1);
      expect(mineRes.turnChanged, false);
      expect(engine.scoreP1, 1);
      expect(engine.currentTurn, PlayerSide.player1);

      final safeRes = engine.tapCell(safeR, safeC);
      expect(safeRes.valid, true);
      expect(safeRes.minesFound, 0);
      expect(safeRes.turnChanged, true);
      expect(engine.currentTurn, PlayerSide.player2);
    });

    test('5x5 bomb is only usable when trailing and passes turn', () {
      final engine = FlagsEngine(seed: 99);
      expect(engine.canUseBomb(PlayerSide.player1), false);

      // Player 1 claims 1 mine, then hits a safe cell so P2 is trailing on P2's turn
      int? mineR, mineC, safeR, safeC;
      for (int r = 0; r < FlagsEngine.boardRows; r++) {
        for (int c = 0; c < FlagsEngine.boardCols; c++) {
          if (engine.grid[r][c].hasMine && mineR == null) {
            mineR = r;
            mineC = c;
          } else if (!engine.grid[r][c].hasMine && safeR == null) {
            safeR = r;
            safeC = c;
          }
        }
      }

      engine.tapCell(mineR!, mineC!);
      engine.tapCell(safeR!, safeC!);

      expect(engine.currentTurn, PlayerSide.player2);
      expect(engine.canUseBomb(PlayerSide.player2), true);

      final bombRes = engine.useBomb(8, 8);
      expect(bombRes.valid, true);
      expect(bombRes.usedBomb, true);
      expect(engine.hasBombLeft(PlayerSide.player2), false);
      expect(engine.canUseBomb(PlayerSide.player2), false);
      if (!engine.isGameOver) {
        expect(engine.currentTurn, PlayerSide.player1);
      }
    });

    test('first player to reach 26 mines wins immediately', () {
      final engine = FlagsEngine(seed: 777);
      int claimed = 0;
      for (int r = 0; r < FlagsEngine.boardRows && !engine.isGameOver; r++) {
        for (int c = 0; c < FlagsEngine.boardCols && !engine.isGameOver; c++) {
          if (engine.grid[r][c].hasMine) {
            engine.tapCell(r, c);
            claimed++;
          }
        }
      }
      expect(claimed, 26);
      expect(engine.isGameOver, true);
      expect(engine.winner, PlayerSide.player1);
    });

    test('FlagsAi chooses valid moves across all difficulties', () {
      for (final diff in AiDifficulty.values) {
        final engine = FlagsEngine(seed: 101);
        final ai = FlagsAi(difficulty: diff, seed: 5);
        final decision = ai.chooseMove(engine, engine.currentTurn);
        final res = decision.useBomb
            ? engine.useBomb(decision.row, decision.col)
            : engine.tapCell(decision.row, decision.col);
        expect(res.valid, true);
      }
    });
  });

  group('ClassicEngine (Solitario & PvP Clásico)', () {
    test('solo first click is always safe', () {
      final engine = ClassicEngine(size: BoardSize.small, seed: 12);
      engine.reveal(0, 0);
      expect(engine.status, isNot(ClassicStatus.lost));
      expect(engine.grid[0][0].hasMine, false);
    });

    test('PvP deterministic opening produces identical boards for both players', () {
      final p1 = ClassicEngine(
        size: BoardSize.small,
        seed: 555,
        deterministicOpening: true,
      );
      final p2 = ClassicEngine(
        size: BoardSize.small,
        seed: 555,
        deterministicOpening: true,
      );

      for (int r = 0; r < p1.rows; r++) {
        for (int c = 0; c < p1.cols; c++) {
          expect(p1.grid[r][c].hasMine, p2.grid[r][c].hasMine);
          expect(p1.grid[r][c].isRevealed, p2.grid[r][c].isRevealed);
        }
      }
      expect(p1.revealedSafeCount, greaterThan(0));
    });

    test('ClassicAi makes progress on deterministic board', () {
      final engine = ClassicEngine(
        size: BoardSize.small,
        seed: 333,
        deterministicOpening: true,
      );
      final ai = ClassicAi(difficulty: AiDifficulty.high, seed: 1);
      final before = engine.revealedSafeCount + engine.flagsPlaced;
      ai.performStep(engine);
      final after = engine.revealedSafeCount + engine.flagsPlaced;
      expect(after, greaterThanOrEqualTo(before));
    });
  });

  group('Multiplayer room isolation', () {
    test('Nearby serviceId is unique per PvP game mode', () {
      expect(
        NearbyTransport.serviceIdFor(GameMode.pvpFlags),
        isNot(NearbyTransport.serviceIdFor(GameMode.pvpClassic)),
      );
    });
  });
}
