import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../app/app_services.dart';
import '../../app/theme.dart';
import '../../core/ai/flags_ai.dart';
import '../../core/engine/flags_engine.dart';
import '../../core/models/achievement.dart';
import '../../core/models/game_mode.dart';
import '../../services/multiplayer/multiplayer_transport.dart';
import '../widgets/ad_banner_widget.dart';
import '../widgets/board_widget.dart';
import '../widgets/rules_dialog.dart';

class FlagsGameScreen extends StatefulWidget {
  final AppServices services;
  final MatchOpponent opponent;
  final AiDifficulty? aiDifficulty;
  final MultiplayerTransport? transport;
  final int? initialSeed;

  const FlagsGameScreen({
    super.key,
    required this.services,
    required this.opponent,
    this.aiDifficulty,
    this.transport,
    this.initialSeed,
  });

  @override
  State<FlagsGameScreen> createState() => _FlagsGameScreenState();
}

class _FlagsGameScreenState extends State<FlagsGameScreen> {
  late FlagsEngine _engine;
  FlagsAi? _ai;
  bool _bombTargeting = false;
  bool _aiThinking = false;
  bool _opponentDisconnected = false;

  StreamSubscription<Map<String, dynamic>>? _msgSub;
  StreamSubscription<bool>? _connSub;

  PlayerSide get _localSide {
    if (widget.transport == null) return PlayerSide.player1;
    return widget.transport!.isHost ? PlayerSide.player1 : PlayerSide.player2;
  }

  bool get _isMyTurn => !_engine.isGameOver && _engine.currentTurn == _localSide;

  String get _p1Name {
    if (widget.transport == null) return 'Tú';
    return widget.transport!.isHost ? 'Tú' : widget.transport!.opponentName;
  }

  String get _p2Name {
    if (widget.transport == null) {
      return 'IA (${widget.aiDifficulty?.label ?? 'Media'})';
    }
    return widget.transport!.isHost ? widget.transport!.opponentName : 'Tú';
  }

  @override
  void initState() {
    super.initState();
    _initMatch(widget.initialSeed);
    _listenTransport();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        maybeShowModeRules(context, widget.services.prefs, GameMode.pvpFlags);
      }
    });
  }

  void _initMatch(int? seed) {
    _engine = FlagsEngine(seed: seed);
    _bombTargeting = false;
    _aiThinking = false;
    _ai = widget.opponent == MatchOpponent.ai
        ? FlagsAi(difficulty: widget.aiDifficulty ?? AiDifficulty.medium)
        : null;
  }

  void _listenTransport() {
    final transport = widget.transport;
    if (transport == null) return;

    _msgSub = transport.incomingMessages.listen((msg) {
      if (!mounted) return;
      final type = msg['type'] as String?;
      if (type == 'flags_move') {
        final row = (msg['row'] as num).toInt();
        final col = (msg['col'] as num).toInt();
        final useBomb = msg['useBomb'] == true;
        _applyMove(row, col, useBomb: useBomb, fromRemote: true);
      } else if (type == 'rematch') {
        final newSeed = (msg['seed'] as num).toInt();
        setState(() => _initMatch(newSeed));
      }
    });

    _connSub = transport.connectionState.listen((connected) {
      if (!mounted) return;
      if (!connected) {
        setState(() => _opponentDisconnected = true);
      }
    });
  }

  @override
  void dispose() {
    _msgSub?.cancel();
    _connSub?.cancel();
    widget.transport?.dispose();
    super.dispose();
  }

  void _onCellTap(int row, int col) {
    if (!_isMyTurn || _aiThinking || _opponentDisconnected) return;
    final useBomb = _bombTargeting;
    _applyMove(row, col, useBomb: useBomb, fromRemote: false);
  }

  void _applyMove(
    int row,
    int col, {
    required bool useBomb,
    required bool fromRemote,
  }) {
    final res = useBomb ? _engine.useBomb(row, col) : _engine.tapCell(row, col);
    if (!res.valid) return;

    if (res.minesFound > 0) {
      HapticFeedback.mediumImpact();
    } else {
      HapticFeedback.selectionClick();
    }

    setState(() {
      _bombTargeting = false;
    });

    if (!fromRemote && widget.transport != null) {
      widget.transport!.send(
        MatchMessage.flagsMove(row: row, col: col, useBomb: useBomb),
      );
    }

    if (_engine.isGameOver) {
      _onMatchFinished();
      return;
    }

    if (widget.opponent == MatchOpponent.ai &&
        _engine.currentTurn == PlayerSide.player2) {
      _scheduleAiTurn();
    }
  }

  Future<void> _scheduleAiTurn() async {
    if (_ai == null || _engine.isGameOver) return;
    setState(() => _aiThinking = true);
    await Future<void>.delayed(const Duration(milliseconds: 650));
    if (!mounted || _engine.isGameOver) return;

    final decision = _ai!.chooseMove(_engine, PlayerSide.player2);
    setState(() => _aiThinking = false);
    _applyMove(
      decision.row,
      decision.col,
      useBomb: decision.useBomb,
      fromRemote: true,
    );
  }

  Future<void> _onMatchFinished() async {
    final didWin = _engine.winner == _localSide;
    final pg = widget.services.playGames;

    if (widget.opponent == MatchOpponent.nearbyLocal) {
      await pg.unlockAchievement(AchievementCatalog.nearbyDuel);
    } else if (widget.opponent == MatchOpponent.online) {
      await pg.unlockAchievement(AchievementCatalog.onlineDuel);
    }

    if (didWin) {
      await pg.unlockAchievement(AchievementCatalog.firstWin);
      final localMaxStreak = _localSide == PlayerSide.player1
          ? _engine.maxStreakP1
          : _engine.maxStreakP2;
      if (localMaxStreak >= 5) {
        await pg.unlockAchievement(AchievementCatalog.mineStreak5);
      }
      final localUsedBomb = _localSide == PlayerSide.player1
          ? _engine.bombUsedP1
          : _engine.bombUsedP2;
      if (localUsedBomb) {
        await pg.unlockAchievement(AchievementCatalog.bombComeback);
      }
      if (widget.opponent == MatchOpponent.ai &&
          widget.aiDifficulty == AiDifficulty.high) {
        await pg.unlockAchievement(AchievementCatalog.beatHardAi);
      }
    }

    widget.services.ads.onMatchCompleted();
    if (!mounted) return;
    _showResultDialog(didWin);
  }

  void _showResultDialog(bool didWin) {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          didWin ? '¡Victoria!' : 'Derrota',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w800,
            color: didWin ? AppColors.accentGreen : AppColors.player2,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '$_p1Name ${_engine.scoreP1}  —  ${_engine.scoreP2} $_p2Name',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Text(
              didWin
                  ? 'Alcanzaste las 26 minas primero.'
                  : 'Tu rival alcanzó las 26 minas primero.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white70),
            ),
          ],
        ),
        actionsAlignment: MainAxisAlignment.spaceEvenly,
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              Navigator.of(context).pop();
            },
            child: const Text('Menú'),
          ),
          FilledButton.icon(
            onPressed: () {
              Navigator.of(ctx).pop();
              final newSeed = Random().nextInt(1 << 30);
              setState(() => _initMatch(newSeed));
              widget.transport?.send(MatchMessage.rematch(seed: newSeed));
            },
            icon: const Icon(Icons.replay_rounded),
            label: const Text('Revancha'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final canBomb = _engine.canUseBomb(_localSide) && !_aiThinking;

    return Scaffold(
      appBar: AppBar(
        title: const Text('PvP Flags'),
        actions: [
          IconButton(
            tooltip: 'Ver reglas',
            icon: const Icon(Icons.help_outline_rounded),
            onPressed: () => showModeRulesDialog(
              context,
              mode: GameMode.pvpFlags,
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          if (_opponentDisconnected)
            Container(
              width: double.infinity,
              color: AppColors.player2.withValues(alpha: 0.2),
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
              child: const Text(
                'El rival se ha desconectado de la partida.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.player2, fontWeight: FontWeight.w600),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
            child: Row(
              children: [
                Expanded(
                  child: _PlayerScoreCard(
                    name: _p1Name,
                    score: _engine.scoreP1,
                    color: AppColors.player1,
                    isActive: _engine.currentTurn == PlayerSide.player1 &&
                        !_engine.isGameOver,
                    hasBomb: _engine.hasBombLeft(PlayerSide.player1),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Column(
                    children: [
                      const Icon(Icons.flag_circle_rounded,
                          color: AppColors.accentGold, size: 26),
                      Text(
                        '${_engine.remainingMines}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                        ),
                      ),
                      const Text(
                        'restantes',
                        style: TextStyle(fontSize: 10, color: Colors.white60),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: _PlayerScoreCard(
                    name: _p2Name,
                    score: _engine.scoreP2,
                    color: AppColors.player2,
                    isActive: _engine.currentTurn == PlayerSide.player2 &&
                        !_engine.isGameOver,
                    hasBomb: _engine.hasBombLeft(PlayerSide.player2),
                  ),
                ),
              ],
            ),
          ),
          // Barra de estado de turno + botón de Bomba 5x5
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Row(
              children: [
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceElevated,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: _isMyTurn
                            ? (_localSide == PlayerSide.player1
                                ? AppColors.player1
                                : AppColors.player2)
                            : AppColors.border,
                      ),
                    ),
                    child: Text(
                      _bombTargeting
                          ? '💣 Toca el centro del área 5×5 para detonar'
                          : _aiThinking
                              ? 'La IA está pensando...'
                              : _isMyTurn
                                  ? 'Tu turno · Busca una mina (Meta: 26)'
                                  : 'Turno del rival...',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton.icon(
                  onPressed: canBomb
                      ? () => setState(() => _bombTargeting = !_bombTargeting)
                      : null,
                  style: FilledButton.styleFrom(
                    backgroundColor: _bombTargeting
                        ? AppColors.accentGold
                        : AppColors.surfaceElevated,
                    foregroundColor:
                        _bombTargeting ? Colors.black : AppColors.accentGold,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                  ),
                  icon: const Icon(Icons.local_fire_department_rounded, size: 18),
                  label: Text(_bombTargeting ? 'Cancelar' : 'Bomba 5×5'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Expanded(
            child: MinesweeperBoardWidget(
              grid: _engine.grid,
              isFlagsMode: true,
              bombTargeting: _bombTargeting,
              highlightedCells: _engine.lastMoveCells,
              onCellTap: _onCellTap,
            ),
          ),
          AdBannerWidget(adService: widget.services.ads),
        ],
      ),
    );
  }
}

class _PlayerScoreCard extends StatelessWidget {
  final String name;
  final int score;
  final Color color;
  final bool isActive;
  final bool hasBomb;

  const _PlayerScoreCard({
    required this.name,
    required this.score,
    required this.color,
    required this.isActive,
    required this.hasBomb,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      decoration: BoxDecoration(
        color: isActive ? color.withValues(alpha: 0.16) : AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isActive ? color : AppColors.border,
          width: isActive ? 2 : 1,
        ),
      ),
      child: Row(
        children: [
          Icon(Icons.flag_rounded, color: color, size: 18),
          const SizedBox(width: 6),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Colors.white70,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '$score / 26',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                          color: color,
                        ),
                      ),
                      if (hasBomb) ...[
                        const SizedBox(width: 4),
                        const Icon(
                          Icons.local_fire_department_rounded,
                          size: 14,
                          color: AppColors.accentGold,
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
