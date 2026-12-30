import 'dart:async';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_services.dart';
import '../../core/ai/flags_ai.dart';
import '../../core/engine/flags_engine.dart';
import '../../core/models/achievement.dart';
import '../../core/models/game_mode.dart';
import '../../core/models/player_avatar.dart';
import '../../services/multiplayer/multiplayer_transport.dart';
import '../widgets/ad_banner_widget.dart';
import '../widgets/msn_flags_board.dart';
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
  String _localPlayerName = 'Jugador';

  StreamSubscription<Map<String, dynamic>>? _msgSub;
  StreamSubscription<bool>? _connSub;

  PlayerSide get _localSide {
    if (widget.transport == null) return PlayerSide.player1;
    return widget.transport!.isHost ? PlayerSide.player1 : PlayerSide.player2;
  }

  bool get _isMyTurn => !_engine.isGameOver && _engine.currentTurn == _localSide;

  bool get _hasCustomLocalName {
    final trimmed = _localPlayerName.trim();
    return trimmed.isNotEmpty && trimmed.toLowerCase() != 'jugador';
  }

  String get _p1Header {
    if (_localSide == PlayerSide.player1) {
      return _hasCustomLocalName ? _localPlayerName : 'BLUE';
    }
    final opp = widget.transport?.opponentName.trim() ?? '';
    if (opp.isNotEmpty &&
        opp.toLowerCase() != 'jugador' &&
        opp != 'Rival Local' &&
        opp != 'Rival Online') {
      return opp;
    }
    return 'BLUE';
  }

  String get _p1SubLabel {
    if (_localSide == PlayerSide.player1) {
      return _hasCustomLocalName ? 'BLUE' : 'Tú';
    }
    return 'BLUE';
  }

  String get _p2Header {
    if (_localSide == PlayerSide.player2) {
      return _hasCustomLocalName ? _localPlayerName : 'RED';
    }
    if (widget.transport == null) {
      return 'IA (${widget.aiDifficulty?.label ?? 'Media'})';
    }
    final opp = widget.transport!.opponentName.trim();
    if (opp.isNotEmpty &&
        opp.toLowerCase() != 'jugador' &&
        opp != 'Rival Local' &&
        opp != 'Rival Online') {
      return opp;
    }
    return 'RED';
  }

  String get _p2SubLabel {
    if (_localSide == PlayerSide.player2) {
      return _hasCustomLocalName ? 'RED' : 'Tú';
    }
    return 'RED';
  }

  @override
  void initState() {
    super.initState();
    _initMatch(widget.initialSeed);
    _loadLocalName();
    _listenTransport();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        maybeShowModeRules(context, widget.services.prefs, GameMode.pvpFlags);
      }
    });
  }

  Future<void> _loadLocalName() async {
    final pgName = widget.services.playGames.playerName;
    final stored = await widget.services.prefs.getPlayerName();
    final resolved =
        (pgName != null && pgName.trim().isNotEmpty) ? pgName.trim() : stored;
    if (mounted) setState(() => _localPlayerName = resolved);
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

  void _handleBombButtonTap(PlayerSide side) {
    if (side != _localSide || _aiThinking || _engine.isGameOver) return;
    if (!_engine.hasBombLeft(side)) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            duration: Duration(seconds: 2),
            content: Text('Ya usaste tu Bomba 5×5 en esta partida.'),
          ),
        );
      return;
    }
    if (!_engine.canUseBomb(side)) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            duration: Duration(seconds: 2),
            content: Text(
              'La Bomba 5×5 se habilita en tu turno únicamente cuando vas perdiendo.',
            ),
          ),
        );
      return;
    }
    HapticFeedback.selectionClick();
    setState(() => _bombTargeting = !_bombTargeting);
  }

  void _applyMove(
    int row,
    int col, {
    required bool useBomb,
    required bool fromRemote,
  }) {
    final targetCell = _engine.grid[row][col];
    final wasZeroCell = !targetCell.hasMine && targetCell.adjacentMines == 0;

    final res = useBomb ? _engine.useBomb(row, col) : _engine.tapCell(row, col);
    if (!res.valid) return;

    final sound = widget.services.sound;
    if (res.usedBomb) {
      HapticFeedback.heavyImpact();
      sound.playBombBlast();
    } else if (res.minesFound > 0) {
      HapticFeedback.mediumImpact();
      sound.playMineFlag();
    } else if (wasZeroCell) {
      HapticFeedback.selectionClick();
      sound.playFloodOpen();
    } else {
      HapticFeedback.selectionClick();
      sound.playTileOpen();
    }

    if (fromRemote && res.turnChanged && _engine.currentTurn == _localSide) {
      Future<void>.delayed(const Duration(milliseconds: 140), () {
        if (mounted && !_engine.isGameOver) {
          sound.playTurnSwitch();
        }
      });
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
    if (didWin) {
      widget.services.sound.playVictory();
    } else {
      widget.services.sound.playDefeat();
    }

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
        backgroundColor: const Color(0xFFEAF4FF),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: MsnPalette.windowBorder, width: 2.2),
        ),
        title: Text(
          didWin ? '¡Victoria!' : 'Derrota',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w900,
            color: didWin ? MsnPalette.p1Blue : MsnPalette.p2Red,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '$_p1Header ${_engine.scoreP1}  —  ${_engine.scoreP2} $_p2Header',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w900,
                color: Color(0xFF0F172A),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              didWin
                  ? 'Alcanzaste las 26 minas primero.'
                  : 'Tu rival alcanzó las 26 minas primero.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Color(0xFF334155)),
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
            child: const Text(
              'Menú',
              style: TextStyle(color: MsnPalette.headerBottom),
            ),
          ),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: MsnPalette.headerTop,
              foregroundColor: Colors.white,
            ),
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
      backgroundColor: MsnPalette.outerBg,
      appBar: AppBar(
        flexibleSpace: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [MsnPalette.headerTop, MsnPalette.headerBottom],
            ),
          ),
        ),
        foregroundColor: Colors.white,
        title: const Text(
          'PvP Flags',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            color: Colors.white,
          ),
        ),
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
            onPressed: () => showModeRulesDialog(
              context,
              mode: GameMode.pvpFlags,
            ),
          ),
        ],
      ),
      body: Container(
        decoration: BoxDecoration(
          color: MsnPalette.outerBg,
          border: Border.all(color: MsnPalette.windowBorder, width: 2.5),
        ),
        child: Column(
          children: [
            if (_opponentDisconnected)
              Container(
                width: double.infinity,
                color: MsnPalette.p2Red,
                padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 12),
                child: const Text(
                  'El rival se ha desconectado de la partida.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
              ),
            // Panel superior estilo Windows Live Messenger (BLUE ★ 51 ★ RED)
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
              child: ListenableBuilder(
                listenable: widget.services.playGames,
                builder: (context, _) {
                  final pg = widget.services.playGames;
                  final localIsP1 = _localSide == PlayerSide.player1;
                  return Row(
                    children: [
                      Expanded(
                        child: _MsnTeamPanel(
                          teamLabel: _p1Header,
                          playerName: _p1SubLabel,
                          score: _engine.scoreP1,
                          isBlue: true,
                          isActive: _engine.currentTurn == PlayerSide.player1 &&
                              !_engine.isGameOver,
                          hasBombLeft: _engine.hasBombLeft(PlayerSide.player1),
                          canActivateBomb: localIsP1 && canBomb,
                          bombSelected: localIsP1 && _bombTargeting,
                          onBombTap: () =>
                              _handleBombButtonTap(PlayerSide.player1),
                          avatarWidget: localIsP1
                              ? PlayerAvatarWidget(
                                  selectedAvatarId: pg.selectedAvatarId,
                                  googlePhotoBytes: pg.playerPhotoBytes,
                                  size: 26,
                                  borderColor: const Color(0xFF1D4ED8),
                                  fallback: const MsnBuddyIcon(
                                    size: 24,
                                    fill: Color(0xFFF3F8FF),
                                    border: Color(0xFF1D4ED8),
                                  ),
                                )
                              : null,
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: _MsnCenterMineBadge(
                          remaining: _engine.remainingMines,
                        ),
                      ),
                      Expanded(
                        child: _MsnTeamPanel(
                          teamLabel: _p2Header,
                          playerName: _p2SubLabel,
                          score: _engine.scoreP2,
                          isBlue: false,
                          isActive: _engine.currentTurn == PlayerSide.player2 &&
                              !_engine.isGameOver,
                          hasBombLeft: _engine.hasBombLeft(PlayerSide.player2),
                          canActivateBomb: !localIsP1 && canBomb,
                          bombSelected: !localIsP1 && _bombTargeting,
                          onBombTap: () =>
                              _handleBombButtonTap(PlayerSide.player2),
                          avatarWidget: !localIsP1
                              ? PlayerAvatarWidget(
                                  selectedAvatarId: pg.selectedAvatarId,
                                  googlePhotoBytes: pg.playerPhotoBytes,
                                  size: 26,
                                  borderColor: const Color(0xFF9A3412),
                                  fallback: const MsnBuddyIcon(
                                    size: 24,
                                    fill: Color(0xFFFFC107),
                                    border: Color(0xFF9A3412),
                                  ),
                                )
                              : null,
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
            // Barra de estado de turno compacta
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 2, 8, 4),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xFF1F2733),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: _bombTargeting
                        ? MsnPalette.bombGold
                        : _isMyTurn
                            ? (_localSide == PlayerSide.player1
                                ? MsnPalette.p1BlueLight
                                : MsnPalette.p2RedLight)
                            : const Color(0xFF374151),
                    width: 1.3,
                  ),
                ),
                child: Text(
                  _bombTargeting
                      ? '💣 Mantén presionado y arrastra para apuntar (suelta para detonar)'
                      : _aiThinking
                          ? 'Tu rival está haciendo una jugada...'
                          : _isMyTurn
                              ? (_engine.currentStreak > 0
                                  ? '¡Mina encontrada! Racha ×${_engine.currentStreak} · Vuelves a jugar'
                                  : canBomb
                                      ? 'Tu turno · ¡Bomba 5×5 lista! Toca tu bomba para usarla'
                                      : 'Tu turno · Encuentra una mina (Meta: 26)')
                              : 'Tu rival está haciendo una jugada...',
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
            Expanded(
              child: MsnFlagsBoardWidget(
                grid: _engine.grid,
                bombTargeting: _bombTargeting,
                lastMoveP1: _engine.lastMoveP1,
                lastMoveP2: _engine.lastMoveP2,
                onCellTap: _onCellTap,
              ),
            ),
            AdBannerWidget(adService: widget.services.ads),
          ],
        ),
      ),
    );
  }
}

/// Marcador central oscuro con las dos estrellas plateadas ★ 51 ★ del original.
class _MsnCenterMineBadge extends StatelessWidget {
  final int remaining;

  const _MsnCenterMineBadge({required this.remaining});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFF1F242D),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFF6B7280), width: 1.2),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.star_rounded, size: 12, color: Color(0xFFD1D5DB)),
              SizedBox(width: 2),
              Icon(Icons.star_rounded, size: 12, color: Color(0xFFD1D5DB)),
            ],
          ),
          const SizedBox(height: 3),
          Container(
            width: 34,
            height: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFF6B7280), Color(0xFF1F2937)],
              ),
              border: Border.all(color: const Color(0xFFE5E7EB), width: 1.5),
            ),
            child: Text(
              '$remaining',
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w900,
                fontSize: 14,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Panel de jugador BLUE / RED fiel al diseño de Windows Live Messenger:
/// degradado brillante, encabezado BLUE/RED, silueta Buddy, bandera + puntaje y botón Bomba.
class _MsnTeamPanel extends StatelessWidget {
  final String teamLabel;
  final String playerName;
  final int score;
  final bool isBlue;
  final bool isActive;
  final bool hasBombLeft;
  final bool canActivateBomb;
  final bool bombSelected;
  final VoidCallback onBombTap;
  final Widget? avatarWidget;

  const _MsnTeamPanel({
    required this.teamLabel,
    required this.playerName,
    required this.score,
    required this.isBlue,
    required this.isActive,
    required this.hasBombLeft,
    required this.canActivateBomb,
    required this.bombSelected,
    required this.onBombTap,
    this.avatarWidget,
  });

  @override
  Widget build(BuildContext context) {
    final gradientColors = isBlue
        ? const [Color(0xFFE5F4FF), Color(0xFF6AB8F4), Color(0xFF9AD3FF)]
        : const [Color(0xFFFFD8C2), Color(0xFFF35B25), Color(0xFFFF9A62)];
    final titleColor = isBlue ? const Color(0xFF0E4EB0) : const Color(0xFFB31919);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: gradientColors,
        ),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isActive ? Colors.white : const Color(0xFF374151),
          width: isActive ? 2.2 : 1.1,
        ),
        boxShadow: isActive
            ? [
                BoxShadow(
                  color: (isBlue ? MsnPalette.p1BlueLight : MsnPalette.p2RedLight)
                      .withValues(alpha: 0.55),
                  blurRadius: 8,
                ),
              ]
            : null,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Encabezado BLUE / RED + Avatar/Foto de Google o Buddy clásico + nombre
          Row(
            children: [
              avatarWidget ??
                  MsnBuddyIcon(
                    size: 24,
                    fill: isBlue
                        ? const Color(0xFFF3F8FF)
                        : const Color(0xFFFFC107),
                    border: isBlue
                        ? const Color(0xFF1D4ED8)
                        : const Color(0xFF9A3412),
                  ),
              const SizedBox(width: 5),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      teamLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.2,
                        color: titleColor,
                      ),
                    ),
                    Text(
                      playerName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF111827),
                      ),
                    ),
                  ],
                ),
              ),
              if (isActive)
                Icon(
                  Icons.play_arrow_rounded,
                  size: 16,
                  color: titleColor,
                ),
            ],
          ),
          const SizedBox(height: 5),
          // Píldora blanca inferior: Bandera + puntaje + botón Bomba 5x5
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.92),
              borderRadius: BorderRadius.circular(7),
              border: Border.all(color: const Color(0xFF94A3B8), width: 1),
            ),
            child: Row(
              children: [
                SizedBox(
                  width: 18,
                  height: 18,
                  child: CustomPaint(
                    painter: MsnWavingFlagPainter(
                      primary: isBlue ? MsnPalette.p1Blue : MsnPalette.p2Red,
                      highlight: isBlue
                          ? MsnPalette.p1BlueLight
                          : MsnPalette.p2RedLight,
                      shadow: isBlue
                          ? MsnPalette.p1BlueDark
                          : MsnPalette.p2RedDark,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      '$score',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFF111827),
                      ),
                    ),
                  ),
                ),
                // Botón clásico de Bomba 5x5 estilo Windows Live Messenger
                MsnBombButton(
                  isBlue: isBlue,
                  hasBombLeft: hasBombLeft,
                  canActivate: canActivateBomb,
                  isSelected: bombSelected,
                  onTap: onBombTap,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
