import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../app/app_services.dart';
import '../../app/theme.dart';
import '../../core/models/game_mode.dart';
import '../../services/multiplayer/firebase_transport.dart';
import '../../services/multiplayer/multiplayer_transport.dart';
import 'classic_game_screen.dart';
import 'flags_game_screen.dart';

/// Lobby En Línea (Firebase Realtime Database + perfil Google Play Games):
/// - Partida rápida (Quick Match)
/// - Crear sala privada con código de 6 caracteres
/// - Unirse con código
class OnlineLobbyScreen extends StatefulWidget {
  final AppServices services;
  final GameMode mode;
  final BoardSize boardSize;

  const OnlineLobbyScreen({
    super.key,
    required this.services,
    required this.mode,
    this.boardSize = BoardSize.medium,
  });

  @override
  State<OnlineLobbyScreen> createState() => _OnlineLobbyScreenState();
}

class _OnlineLobbyScreenState extends State<OnlineLobbyScreen> {
  final FirebaseTransport _transport = FirebaseTransport();
  final TextEditingController _codeController = TextEditingController();

  bool _handedOffToGame = false;
  bool _busy = false;
  String? _waitingRoomCode;
  String? _errorText;

  StreamSubscription<Map<String, dynamic>>? _msgSub;

  @override
  void initState() {
    super.initState();
    _msgSub = _transport.incomingMessages.listen((msg) {
      if (!mounted) return;
      if (msg['type'] == 'start') {
        final seed = (msg['seed'] as num).toInt();
        final sizeName = msg['boardSize'] as String?;
        final size = BoardSize.values.firstWhere(
          (b) => b.name == sizeName,
          orElse: () => widget.boardSize,
        );
        _launchGame(seed: seed, boardSize: size);
      }
    });
  }

  @override
  void dispose() {
    _msgSub?.cancel();
    _codeController.dispose();
    if (!_handedOffToGame) {
      _transport.dispose();
    }
    super.dispose();
  }

  Future<void> _onQuickMatch() async {
    setState(() {
      _busy = true;
      _errorText = null;
    });
    try {
      final playerName = await widget.services.prefs.getPlayerName();
      final res = await _transport.quickMatch(
        mode: widget.mode,
        playerName: playerName,
        boardSize: widget.boardSize,
        onGuestJoined: (guestName) => _hostStartMatch(),
      );
      if (res.joinedExisting) {
        setState(() => _waitingRoomCode = res.code);
      } else {
        setState(() {
          _busy = false;
          _waitingRoomCode = res.code;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _errorText = e.toString().replaceFirst('Bad state: ', '');
        });
      }
    }
  }

  Future<void> _onCreatePrivateRoom() async {
    setState(() {
      _busy = true;
      _errorText = null;
    });
    try {
      final playerName = await widget.services.prefs.getPlayerName();
      final code = await _transport.createPrivateRoom(
        mode: widget.mode,
        playerName: playerName,
        boardSize: widget.boardSize,
        onGuestJoined: (_) => _hostStartMatch(),
      );
      if (mounted) {
        setState(() {
          _busy = false;
          _waitingRoomCode = code;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _errorText = e.toString().replaceFirst('Bad state: ', '');
        });
      }
    }
  }

  Future<void> _onJoinRoom() async {
    final code = _codeController.text.trim().toUpperCase();
    if (code.length < 4) {
      setState(() => _errorText = 'Ingresa un código de sala válido.');
      return;
    }
    setState(() {
      _busy = true;
      _errorText = null;
    });
    try {
      final playerName = await widget.services.prefs.getPlayerName();
      await _transport.joinPrivateRoom(
        code: code,
        playerName: playerName,
        expectedMode: widget.mode,
      );
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _errorText = e.toString().replaceFirst('Bad state: ', '');
        });
      }
    }
  }

  Future<void> _hostStartMatch() async {
    final seed = Random().nextInt(1 << 30);
    await _transport.send(
      MatchMessage.startMatch(
        mode: widget.mode,
        seed: seed,
        boardSize: widget.boardSize,
      ),
    );
    if (mounted) {
      _launchGame(seed: seed, boardSize: widget.boardSize);
    }
  }

  void _launchGame({required int seed, required BoardSize boardSize}) {
    _handedOffToGame = true;
    final Widget screen = widget.mode == GameMode.pvpFlags
        ? FlagsGameScreen(
            services: widget.services,
            opponent: MatchOpponent.online,
            transport: _transport,
            initialSeed: seed,
          )
        : ClassicGameScreen(
            services: widget.services,
            mode: GameMode.pvpClassic,
            boardSize: boardSize,
            opponent: MatchOpponent.online,
            transport: _transport,
            initialSeed: seed,
          );

    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => screen),
    );
  }

  @override
  Widget build(BuildContext context) {
    final firebaseReady = FirebaseTransport.isFirebaseReady;

    return Scaffold(
      appBar: AppBar(title: Text('En Línea · ${widget.mode.title}')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          if (!firebaseReady)
            Card(
              color: AppColors.accentGold.withValues(alpha: 0.12),
              child: const Padding(
                padding: EdgeInsets.all(14),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.info_outline_rounded, color: AppColors.accentGold),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Firebase aún no está conectado. Agrega android/app/google-services.json desde Firebase Console (Realtime Database) para habilitar las partidas en línea.',
                        style: TextStyle(fontSize: 13, height: 1.35),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          if (_errorText != null) ...[
            const SizedBox(height: 12),
            Card(
              color: AppColors.player2.withValues(alpha: 0.16),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Text(
                  _errorText!,
                  style: const TextStyle(color: AppColors.player2),
                ),
              ),
            ),
          ],
          const SizedBox(height: 16),
          if (_waitingRoomCode != null)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    const Text(
                      'Código de tu sala',
                      style: TextStyle(color: Colors.white70),
                    ),
                    const SizedBox(height: 8),
                    SelectableText(
                      _waitingRoomCode!,
                      style: const TextStyle(
                        fontSize: 32,
                        letterSpacing: 6,
                        fontWeight: FontWeight.w900,
                        color: AppColors.player1,
                      ),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: _waitingRoomCode!));
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Código copiado')),
                        );
                      },
                      icon: const Icon(Icons.copy_rounded, size: 18),
                      label: const Text('Copiar código'),
                    ),
                    const SizedBox(height: 16),
                    const CircularProgressIndicator(),
                    const SizedBox(height: 10),
                    const Text('Esperando a que se una tu rival...'),
                  ],
                ),
              ),
            )
          else ...[
            FilledButton.icon(
              onPressed: _busy ? null : _onQuickMatch,
              icon: const Icon(Icons.flash_on_rounded),
              label: const Text('Partida rápida'),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _busy ? null : _onCreatePrivateRoom,
              icon: const Icon(Icons.add_circle_outline_rounded),
              label: const Text('Crear sala privada'),
            ),
            const SizedBox(height: 24),
            const Text(
              'Unirse con código de sala',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _codeController,
                    textCapitalization: TextCapitalization.characters,
                    maxLength: 6,
                    decoration: InputDecoration(
                      counterText: '',
                      hintText: 'Ej. AB4K9Z',
                      filled: true,
                      fillColor: AppColors.surface,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                FilledButton(
                  onPressed: _busy ? null : _onJoinRoom,
                  child: const Text('Unirse'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
