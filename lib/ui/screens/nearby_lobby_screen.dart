import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../app/app_services.dart';
import '../../app/theme.dart';
import '../../core/models/game_mode.dart';
import '../../services/multiplayer/multiplayer_transport.dart';
import '../../services/multiplayer/nearby_transport.dart';
import 'classic_game_screen.dart';
import 'flags_game_screen.dart';

/// Lobby local 100% sin internet usando Google Nearby Connections
/// (Bluetooth + BLE + Wi-Fi Direct).
class NearbyLobbyScreen extends StatefulWidget {
  final AppServices services;
  final GameMode mode;
  final BoardSize boardSize;

  const NearbyLobbyScreen({
    super.key,
    required this.services,
    required this.mode,
    this.boardSize = BoardSize.medium,
  });

  @override
  State<NearbyLobbyScreen> createState() => _NearbyLobbyScreenState();
}

class _NearbyLobbyScreenState extends State<NearbyLobbyScreen> {
  final NearbyTransport _transport = NearbyTransport();
  bool _handedOffToGame = false;
  bool _isHosting = false;
  bool _isDiscovering = false;
  String _statusText =
      'Conéctate con otro jugador cercano sin usar internet ni emparejamiento manual.';
  List<DiscoveredPeer> _peers = const [];

  StreamSubscription<List<DiscoveredPeer>>? _peersSub;
  StreamSubscription<Map<String, dynamic>>? _msgSub;

  @override
  void initState() {
    super.initState();
    _peersSub = _transport.discoveredPeers.listen((peers) {
      if (mounted) setState(() => _peers = peers);
    });
    _msgSub = _transport.incomingMessages.listen((msg) {
      if (!mounted) return;
      if (msg['type'] == 'start') {
        final seed = (msg['seed'] as num).toInt();
        final modeName = msg['mode'] as String?;
        final resolvedMode = GameMode.values.firstWhere(
          (m) => m.name == modeName,
          orElse: () => widget.mode,
        );
        final sizeName = msg['boardSize'] as String?;
        final size = BoardSize.values.firstWhere(
          (b) => b.name == sizeName,
          orElse: () => widget.boardSize,
        );
        _launchGame(mode: resolvedMode, seed: seed, boardSize: size);
      }
    });
  }

  @override
  void dispose() {
    _peersSub?.cancel();
    _msgSub?.cancel();
    if (!_handedOffToGame) {
      _transport.dispose();
    }
    super.dispose();
  }

  Future<bool> _ensurePermissions() async {
    final granted = await _transport.requestPermissions();
    if (!granted && mounted) {
      setState(() {
        _statusText =
            'Se necesitan permisos de Bluetooth / Dispositivos cercanos para jugar sin internet.';
      });
    }
    return granted;
  }

  Future<void> _startHosting() async {
    if (!await _ensurePermissions()) return;
    final name = await widget.services.prefs.getPlayerName();
    setState(() {
      _isHosting = true;
      _isDiscovering = false;
      _statusText = 'Esperando rival cercano como "$name"...';
    });

    await _transport.startHosting(
      mode: widget.mode,
      hostName: name,
      onPeerConnected: (peerName) async {
        final seed = Random().nextInt(1 << 30);
        await _transport.send(
          MatchMessage.startMatch(
            mode: widget.mode,
            seed: seed,
            boardSize: widget.boardSize,
          ),
        );
        if (mounted) {
          _launchGame(
            mode: widget.mode,
            seed: seed,
            boardSize: widget.boardSize,
          );
        }
      },
      onError: (err) {
        if (mounted) {
          setState(() {
            _isHosting = false;
            _statusText = err;
          });
        }
      },
    );
  }

  Future<void> _startDiscovery() async {
    if (!await _ensurePermissions()) return;
    final name = await widget.services.prefs.getPlayerName();
    setState(() {
      _isDiscovering = true;
      _isHosting = false;
      _statusText = 'Buscando partidas cercanas sin internet...';
    });

    await _transport.startDiscovery(
      mode: widget.mode,
      playerName: name,
      onError: (err) {
        if (mounted) {
          setState(() {
            _isDiscovering = false;
            _statusText = err;
          });
        }
      },
    );
  }

  Future<void> _connectToPeer(DiscoveredPeer peer) async {
    final name = await widget.services.prefs.getPlayerName();
    setState(() => _statusText = 'Conectando con ${peer.name}...');
    await _transport.connectToPeer(
      playerName: name,
      peer: peer,
      onConnected: () {
        if (mounted) {
          setState(() => _statusText = 'Conectado. Iniciando partida...');
        }
      },
      onError: (err) {
        if (mounted) setState(() => _statusText = err);
      },
    );
  }

  void _launchGame({
    required GameMode mode,
    required int seed,
    required BoardSize boardSize,
  }) {
    _handedOffToGame = true;
    final Widget screen = mode == GameMode.pvpFlags
        ? FlagsGameScreen(
            services: widget.services,
            opponent: MatchOpponent.nearbyLocal,
            transport: _transport,
            initialSeed: seed,
          )
        : ClassicGameScreen(
            services: widget.services,
            mode: GameMode.pvpClassic,
            boardSize: boardSize,
            opponent: MatchOpponent.nearbyLocal,
            transport: _transport,
            initialSeed: seed,
          );

    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => screen),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Local Offline · ${widget.mode.title}')),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    const Icon(
                      Icons.bluetooth_searching_rounded,
                      color: AppColors.player1,
                      size: 30,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        _statusText,
                        style: const TextStyle(fontSize: 14, height: 1.35),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _isHosting ? null : _startHosting,
                    icon: const Icon(Icons.wifi_tethering_rounded),
                    label: const Text('Crear partida'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _isDiscovering ? null : _startDiscovery,
                    icon: const Icon(Icons.search_rounded),
                    label: const Text('Buscar rival'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            if (_isHosting)
              const Expanded(
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircularProgressIndicator(),
                      SizedBox(height: 14),
                      Text('Esperando que el otro jugador se una...'),
                    ],
                  ),
                ),
              )
            else
              Expanded(
                child: _peers.isEmpty
                    ? Center(
                        child: Text(
                          _isDiscovering
                              ? 'Escaneando dispositivos cercanos...'
                              : 'Elige "Crear partida" o "Buscar rival" para empezar.',
                          style: const TextStyle(color: Colors.white60),
                        ),
                      )
                    : ListView.separated(
                        itemCount: _peers.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (ctx, i) {
                          final peer = _peers[i];
                          return Card(
                            child: ListTile(
                              leading: const Icon(Icons.phone_android_rounded,
                                  color: AppColors.accentGreen),
                              title: Text(peer.name),
                              subtitle: const Text('Toca para unirte'),
                              trailing: const Icon(Icons.chevron_right_rounded),
                              onTap: () => _connectToPeer(peer),
                            ),
                          );
                        },
                      ),
              ),
          ],
        ),
      ),
    );
  }
}
