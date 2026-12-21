import 'package:material_ui/material_ui.dart';

import '../../app/app_services.dart';
import '../../app/theme.dart';
import '../../core/models/game_mode.dart';
import '../widgets/rules_dialog.dart';
import 'classic_game_screen.dart';
import 'flags_game_screen.dart';
import 'nearby_lobby_screen.dart';
import 'online_lobby_screen.dart';

/// Pantalla de configuración al seleccionar un modo de juego:
/// - Muestra automáticamente las reglas la primera vez ("No volver a mostrar").
/// - Para PvP Flags y PvP Clásico: En línea, Local sin internet (Bluetooth) y Contra la IA (Baja, Media, Alta).
/// - Para Solitario: Tablero Chico, Mediano y Grande (sin opciones En línea / IA).
class ModeSetupScreen extends StatefulWidget {
  final AppServices services;
  final GameMode mode;

  const ModeSetupScreen({
    super.key,
    required this.services,
    required this.mode,
  });

  @override
  State<ModeSetupScreen> createState() => _ModeSetupScreenState();
}

class _ModeSetupScreenState extends State<ModeSetupScreen> {
  AiDifficulty _aiDifficulty = AiDifficulty.medium;
  BoardSize _pvpClassicSize = BoardSize.small;
  final Map<BoardSize, int?> _soloBestTimes = {};

  @override
  void initState() {
    super.initState();
    if (widget.mode == GameMode.solo) {
      _loadSoloRecords();
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        maybeShowModeRules(context, widget.services.prefs, widget.mode);
      }
    });
  }

  Future<void> _loadSoloRecords() async {
    for (final size in BoardSize.values) {
      _soloBestTimes[size] = await widget.services.prefs.getBestSoloSeconds(size);
    }
    if (mounted) setState(() {});
  }

  String _formatRecord(int? seconds) {
    if (seconds == null) return 'Sin récord';
    final m = (seconds ~/ 60).toString().padLeft(2, '0');
    final s = (seconds % 60).toString().padLeft(2, '0');
    return 'Mejor: $m:$s';
  }

  void _startSolo(BoardSize size) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ClassicGameScreen(
          services: widget.services,
          mode: GameMode.solo,
          boardSize: size,
        ),
      ),
    );
    _loadSoloRecords();
  }

  void _startVsAi() {
    final Widget screen = widget.mode == GameMode.pvpFlags
        ? FlagsGameScreen(
            services: widget.services,
            opponent: MatchOpponent.ai,
            aiDifficulty: _aiDifficulty,
          )
        : ClassicGameScreen(
            services: widget.services,
            mode: GameMode.pvpClassic,
            boardSize: _pvpClassicSize,
            opponent: MatchOpponent.ai,
            aiDifficulty: _aiDifficulty,
          );

    Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
  }

  void _openNearbyLobby() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => NearbyLobbyScreen(
          services: widget.services,
          mode: widget.mode,
          boardSize: _pvpClassicSize,
        ),
      ),
    );
  }

  void _openOnlineLobby() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => OnlineLobbyScreen(
          services: widget.services,
          mode: widget.mode,
          boardSize: _pvpClassicSize,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.mode.title),
        actions: [
          IconButton(
            tooltip: 'Reglas del modo',
            icon: const Icon(Icons.help_outline_rounded),
            onPressed: () => showModeRulesDialog(context, mode: widget.mode),
          ),
        ],
      ),
      body: widget.mode == GameMode.solo ? _buildSoloSetup() : _buildPvpSetup(),
    );
  }

  Widget _buildSoloSetup() {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Text(
          'Elige el tamaño del tablero',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 14),
        ...BoardSize.values.map((size) {
          final color = switch (size) {
            BoardSize.small => AppColors.accentGreen,
            BoardSize.medium => AppColors.player1,
            BoardSize.large => AppColors.player2,
          };
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Card(
              child: ListTile(
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                leading: CircleAvatar(
                  backgroundColor: color.withValues(alpha: 0.16),
                  child: Icon(Icons.grid_on_rounded, color: color),
                ),
                title: Text(
                  size.label,
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
                ),
                subtitle: Text(
                  '${size.dimensionsText}  ·  ${_formatRecord(_soloBestTimes[size])}',
                  style: const TextStyle(color: Colors.white70),
                ),
                trailing: const Icon(Icons.play_arrow_rounded, size: 28),
                onTap: () => _startSolo(size),
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _buildPvpSetup() {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        if (widget.mode == GameMode.pvpClassic) ...[
          const Text(
            'Tamaño del tablero para el duelo',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          SegmentedButton<BoardSize>(
            segments: const [
              ButtonSegment(
                value: BoardSize.small,
                label: Text('Chico (9×9)'),
              ),
              ButtonSegment(
                value: BoardSize.medium,
                label: Text('Mediano (16×16)'),
              ),
            ],
            selected: {_pvpClassicSize},
            onSelectionChanged: (s) => setState(() => _pvpClassicSize = s.first),
          ),
          const SizedBox(height: 22),
        ],
        const Text(
          'Opciones de partida',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 12),
        // 1. En línea
        Card(
          child: ListTile(
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
            leading: CircleAvatar(
              backgroundColor: AppColors.player1.withValues(alpha: 0.16),
              child: const Icon(Icons.public_rounded, color: AppColors.player1),
            ),
            title: const Text(
              'En línea',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
            ),
            subtitle: const Text(
              'Partida rápida o sala privada con código (Google Play + Firebase)',
              style: TextStyle(color: Colors.white70, fontSize: 13),
            ),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: _openOnlineLobby,
          ),
        ),
        const SizedBox(height: 12),
        // 2. Local sin internet (Bluetooth / Nearby)
        Card(
          child: ListTile(
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
            leading: CircleAvatar(
              backgroundColor: AppColors.accentGreen.withValues(alpha: 0.16),
              child: const Icon(
                Icons.bluetooth_rounded,
                color: AppColors.accentGreen,
              ),
            ),
            title: const Text(
              'Local sin internet',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
            ),
            subtitle: const Text(
              'Juega cerca por Bluetooth / Wi-Fi Direct (Nearby Connections)',
              style: TextStyle(color: Colors.white70, fontSize: 13),
            ),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: _openNearbyLobby,
          ),
        ),
        const SizedBox(height: 12),
        // 3. Contra la IA (Baja, Media, Alta)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      backgroundColor: AppColors.player2.withValues(alpha: 0.16),
                      child: const Icon(
                        Icons.smart_toy_rounded,
                        color: AppColors.player2,
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Contra la IA',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 16,
                            ),
                          ),
                          Text(
                            'Elige la dificultad y practica sin conexión',
                            style: TextStyle(color: Colors.white70, fontSize: 13),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                SegmentedButton<AiDifficulty>(
                  segments: AiDifficulty.values
                      .map(
                        (d) => ButtonSegment(
                          value: d,
                          label: Text(d.label),
                        ),
                      )
                      .toList(),
                  selected: {_aiDifficulty},
                  onSelectionChanged: (s) =>
                      setState(() => _aiDifficulty = s.first),
                ),
                const SizedBox(height: 8),
                Text(
                  _aiDifficulty.description,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 12, color: Colors.white60),
                ),
                const SizedBox(height: 14),
                FilledButton.icon(
                  onPressed: _startVsAi,
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: Text('Jugar contra IA (${_aiDifficulty.label})'),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
