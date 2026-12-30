import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../app/app_services.dart';
import '../../app/theme.dart';
import '../../core/ai/classic_ai.dart';
import '../../core/engine/classic_engine.dart';
import '../../core/models/achievement.dart';
import '../../core/models/game_mode.dart';
import '../../services/multiplayer/multiplayer_transport.dart';
import '../widgets/ad_banner_widget.dart';
import '../widgets/board_widget.dart';
import '../widgets/rules_dialog.dart';

/// Pantalla compartida para:
/// - **Solitario** (Chico, Mediano, Grande)
/// - **PvP Clásico** (Contra IA, Local sin internet, o En línea)
class ClassicGameScreen extends StatefulWidget {
  final AppServices services;
  final GameMode mode; // GameMode.solo o GameMode.pvpClassic
  final BoardSize boardSize;
  final MatchOpponent? opponent;
  final AiDifficulty? aiDifficulty;
  final MultiplayerTransport? transport;
  final int? initialSeed;

  const ClassicGameScreen({
    super.key,
    required this.services,
    required this.mode,
    required this.boardSize,
    this.opponent,
    this.aiDifficulty,
    this.transport,
    this.initialSeed,
  });

  @override
  State<ClassicGameScreen> createState() => _ClassicGameScreenState();
}

class _ClassicGameScreenState extends State<ClassicGameScreen> {
  late ClassicEngine _engine;
  ClassicEngine? _aiEngine;
  ClassicAi? _ai;

  Timer? _clockTimer;
  Timer? _aiTimer;
  Timer? _explosionTimer;
  int _elapsedSeconds = 0;
  bool _flagMode = false;
  bool _matchEnded = false;

  double _opponentProgress = 0.0;
  String _opponentStatus = 'playing';

  StreamSubscription<Map<String, dynamic>>? _msgSub;
  StreamSubscription<bool>? _connSub;

  bool get _isPvp => widget.mode == GameMode.pvpClassic;

  String get _opponentLabel {
    if (widget.transport != null) return widget.transport!.opponentName;
    return 'IA (${widget.aiDifficulty?.label ?? 'Media'})';
  }

  @override
  void initState() {
    super.initState();
    _initMatch(widget.initialSeed);
    _listenTransport();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        maybeShowModeRules(context, widget.services.prefs, widget.mode);
      }
    });
  }

  void _initMatch(int? seed) {
    _clockTimer?.cancel();
    _aiTimer?.cancel();
    _explosionTimer?.cancel();

    final matchSeed = seed ?? Random().nextInt(1 << 30);
    _engine = ClassicEngine(
      size: widget.boardSize,
      seed: matchSeed,
      deterministicOpening: _isPvp,
      sequentialExplosion: true,
    );
    _elapsedSeconds = 0;
    _matchEnded = false;
    _opponentProgress = 0.0;
    _opponentStatus = 'playing';

    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && !_matchEnded) {
        setState(() => _elapsedSeconds++);
      }
    });

    if (_isPvp && widget.opponent == MatchOpponent.ai) {
      _aiEngine = ClassicEngine(
        size: widget.boardSize,
        seed: matchSeed,
        deterministicOpening: true,
      );
      _ai = ClassicAi(difficulty: widget.aiDifficulty ?? AiDifficulty.medium);
      _opponentProgress = _aiEngine!.progress;
      _aiTimer = Timer.periodic(_ai!.stepInterval, (_) {
        if (!mounted || _matchEnded || _aiEngine == null) return;
        _ai!.performStep(_aiEngine!);
        setState(() {
          _opponentProgress = _aiEngine!.progress;
          _opponentStatus = _aiEngine!.status.name;
        });
        if (_aiEngine!.status == ClassicStatus.won) {
          _finishPvpMatch(
            didWin: false,
            reason: '$_opponentLabel completó el tablero primero.',
          );
        } else if (_aiEngine!.status == ClassicStatus.lost) {
          _finishPvpMatch(
            didWin: true,
            reason: '$_opponentLabel detonó una mina. ¡Ganaste por supervivencia!',
          );
        }
      });
    }
  }

  void _listenTransport() {
    final transport = widget.transport;
    if (transport == null) return;

    _msgSub = transport.incomingMessages.listen((msg) {
      if (!mounted) return;
      final type = msg['type'] as String?;
      if (type == 'classic_state') {
        final prog = (msg['progress'] as num?)?.toDouble() ?? 0.0;
        final status = (msg['status'] as String?) ?? 'playing';
        setState(() {
          _opponentProgress = prog;
          _opponentStatus = status;
        });
        if (!_matchEnded) {
          if (status == 'won') {
            _finishPvpMatch(
              didWin: false,
              reason: '$_opponentLabel completó el tablero primero.',
            );
          } else if (status == 'lost') {
            _finishPvpMatch(
              didWin: true,
              reason: '$_opponentLabel detonó una mina. ¡Ganaste!',
            );
          }
        }
      } else if (type == 'rematch') {
        final newSeed = (msg['seed'] as num).toInt();
        setState(() => _initMatch(newSeed));
      }
    });

    _connSub = transport.connectionState.listen((connected) {
      if (!mounted || connected || _matchEnded) return;
      _finishPvpMatch(
        didWin: true,
        reason: '$_opponentLabel se desconectó de la partida.',
      );
    });
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    _aiTimer?.cancel();
    _explosionTimer?.cancel();
    _msgSub?.cancel();
    _connSub?.cancel();
    widget.transport?.dispose();
    super.dispose();
  }

  void _onCellTap(int row, int col) {
    if (_matchEnded) return;
    final cell = _engine.grid[row][col];
    final wasZeroCell = !cell.hasMine && cell.adjacentMines == 0;

    bool changed;
    if (cell.isRevealed) {
      changed = _engine.chord(row, col);
    } else if (_flagMode) {
      changed = _engine.toggleFlag(row, col);
    } else {
      changed = _engine.reveal(row, col);
    }

    if (!changed) return;
    HapticFeedback.selectionClick();
    if (_flagMode && !cell.isRevealed) {
      widget.services.sound.playMineFlag();
    } else if (_engine.status == ClassicStatus.playing) {
      if (wasZeroCell) {
        widget.services.sound.playFloodOpen();
      } else {
        widget.services.sound.playTileOpen();
      }
    }
    setState(() {});
    _syncAfterMove();
  }

  void _onCellLongPress(int row, int col) {
    if (_matchEnded) return;
    if (_engine.toggleFlag(row, col)) {
      HapticFeedback.mediumImpact();
      widget.services.sound.playMineFlag();
      setState(() {});
    }
  }

  void _syncAfterMove() {
    if (_isPvp && widget.transport != null) {
      widget.transport!.send(
        MatchMessage.classicState(
          progress: _engine.progress,
          status: _engine.status.name,
        ),
      );
    }

    if (_engine.status == ClassicStatus.won) {
      widget.services.sound.playVictory();
      if (_isPvp) {
        _finishPvpMatch(
          didWin: true,
          reason: '¡Completaste el tablero antes que $_opponentLabel!',
        );
      } else {
        _finishSoloMatch(won: true);
      }
    } else if (_engine.status == ClassicStatus.lost) {
      HapticFeedback.heavyImpact();
      widget.services.sound.playBombBlast();
      _playChainExplosionAndFinish();
    }
  }

  /// Animación de explosión en cadena estilo Buscaminas de Windows 7:
  /// detona todas las demás minas del tablero desde la más cercana a la más lejana
  /// antes de mostrar el cuadro de resultado.
  void _playChainExplosionAndFinish() {
    if (_matchEnded) return;
    _matchEnded = true;
    _clockTimer?.cancel();
    _aiTimer?.cancel();

    final remainingMines = _engine.otherMinesOrderedByDistance();
    if (remainingMines.isEmpty) {
      _completeLossAfterAnimation();
      return;
    }

    int idx = 0;
    final stepMs = (1100 ~/ remainingMines.length).clamp(24, 95);
    _explosionTimer = Timer.periodic(Duration(milliseconds: stepMs), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (idx >= remainingMines.length) {
        timer.cancel();
        Future<void>.delayed(const Duration(milliseconds: 420), () {
          if (mounted) _completeLossAfterAnimation();
        });
        return;
      }

      final pt = remainingMines[idx];
      _engine.detonateMineAt(pt.row, pt.col);
      if (idx % 3 == 0) {
        HapticFeedback.lightImpact();
        widget.services.sound.playBombBlast();
      }
      idx++;
      setState(() {});
    });
  }

  void _completeLossAfterAnimation() {
    if (_isPvp) {
      _finishPvpMatch(
        didWin: false,
        reason: 'Detonaste una mina. $_opponentLabel gana la partida.',
        alreadyEnded: true,
      );
    } else {
      _finishSoloMatch(won: false);
    }
  }

  Future<void> _finishSoloMatch({required bool won}) async {
    _matchEnded = true;
    _clockTimer?.cancel();
    bool isNewRecord = false;

    if (won) {
      isNewRecord = await widget.services.prefs.saveBestSoloSecondsIfBetter(
        widget.boardSize,
        _elapsedSeconds,
      );
      await widget.services.playGames
          .unlockAchievement(AchievementCatalog.soloMaster);
    }

    widget.services.ads.onMatchCompleted();
    if (!mounted) return;
    _showResultDialog(
      title: won ? '¡Tablero Completado!' : '¡Bum! Mina detonada',
      subtitle: won
          ? 'Tiempo: ${_formatTime(_elapsedSeconds)}${isNewRecord ? '\n🏆 ¡Nuevo récord personal!' : ''}'
          : 'Inténtalo de nuevo.',
      didWin: won,
    );
  }

  Future<void> _finishPvpMatch({
    required bool didWin,
    required String reason,
    bool alreadyEnded = false,
  }) async {
    if (_matchEnded && !alreadyEnded) return;
    _matchEnded = true;
    _clockTimer?.cancel();
    _aiTimer?.cancel();

    final pg = widget.services.playGames;
    if (widget.opponent == MatchOpponent.nearbyLocal) {
      await pg.unlockAchievement(AchievementCatalog.nearbyDuel);
    } else if (widget.opponent == MatchOpponent.online) {
      await pg.unlockAchievement(AchievementCatalog.onlineDuel);
    }

    if (didWin) {
      await pg.unlockAchievement(AchievementCatalog.firstWin);
      await pg.unlockAchievement(AchievementCatalog.classicSurvivor);
      if (widget.opponent == MatchOpponent.ai &&
          widget.aiDifficulty == AiDifficulty.high) {
        await pg.unlockAchievement(AchievementCatalog.beatHardAi);
      }
    }

    widget.services.ads.onMatchCompleted();
    if (!mounted) return;
    _showResultDialog(
      title: didWin ? '¡Victoria!' : 'Derrota',
      subtitle: '$reason\nTiempo: ${_formatTime(_elapsedSeconds)}',
      didWin: didWin,
    );
  }

  void _showResultDialog({
    required String title,
    required String subtitle,
    required bool didWin,
  }) {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          title,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            color: didWin ? AppColors.accentGreen : AppColors.player2,
          ),
        ),
        content: Text(
          subtitle,
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.white70, height: 1.4),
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
            label: const Text('Jugar de nuevo'),
          ),
        ],
      ),
    );
  }

  String _formatTime(int totalSeconds) {
    final m = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final s = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('${widget.mode.title} · ${widget.boardSize.label}'),
        actions: [
          ListenableBuilder(
            listenable: widget.services.sound,
            builder: (context, _) {
              final on = widget.services.sound.enabled;
              return IconButton(
                tooltip: on ? 'Silenciar sonido' : 'Activar sonido',
                icon: Icon(
                  on ? Icons.volume_up_rounded : Icons.volume_off_rounded,
                ),
                onPressed: widget.services.sound.toggleSound,
              );
            },
          ),
          IconButton(
            tooltip: 'Ver reglas',
            icon: const Icon(Icons.help_outline_rounded),
            onPressed: () => showModeRulesDialog(context, mode: widget.mode),
          ),
        ],
      ),
      body: Column(
        children: [
          // Barra superior de estadísticas + botón modo bandera
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
            child: Row(
              children: [
                _StatChip(
                  icon: Icons.flag_rounded,
                  color: AppColors.accentGold,
                  label: '${_engine.remainingFlags}',
                ),
                const SizedBox(width: 6),
                _StatChip(
                  icon: Icons.timer_rounded,
                  color: AppColors.player1,
                  label: _formatTime(_elapsedSeconds),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: SegmentedButton<bool>(
                        showSelectedIcon: false,
                        style: const ButtonStyle(
                          visualDensity: VisualDensity.compact,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        segments: const [
                          ButtonSegment(
                            value: false,
                            icon: Icon(Icons.touch_app_rounded, size: 16),
                            label: Text('Abrir'),
                          ),
                          ButtonSegment(
                            value: true,
                            icon: Icon(Icons.flag_rounded, size: 16),
                            label: Text('Bandera'),
                          ),
                        ],
                        selected: {_flagMode},
                        onSelectionChanged: (s) =>
                            setState(() => _flagMode = s.first),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (_isPvp)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  children: [
                    _ProgressRow(
                      label: 'Tú',
                      progress: _engine.progress,
                      color: AppColors.player1,
                    ),
                    const SizedBox(height: 6),
                    _ProgressRow(
                      label: _opponentStatus == 'lost'
                          ? '$_opponentLabel (Detonó mina)'
                          : _opponentLabel,
                      progress: _opponentProgress,
                      color: AppColors.player2,
                    ),
                  ],
                ),
              ),
            ),
          Expanded(
            child: MinesweeperBoardWidget(
              grid: _engine.grid,
              isFlagsMode: false,
              flagInputMode: _flagMode,
              onCellTap: _onCellTap,
              onCellLongPress: _onCellLongPress,
            ),
          ),
          AdBannerWidget(adService: widget.services.ads),
        ],
      ),
    );
  }
}

class _StatChip extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;

  const _StatChip({
    required this.icon,
    required this.color,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
          ),
        ],
      ),
    );
  }
}

class _ProgressRow extends StatelessWidget {
  final String label;
  final double progress;
  final Color color;

  const _ProgressRow({
    required this.label,
    required this.progress,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final pct = (progress * 100).round();
    return Row(
      children: [
        SizedBox(
          width: 110,
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          ),
        ),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 8,
              backgroundColor: AppColors.surfaceElevated,
              valueColor: AlwaysStoppedAnimation(color),
            ),
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 38,
          child: Text(
            '$pct%',
            textAlign: TextAlign.right,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ),
      ],
    );
  }
}
