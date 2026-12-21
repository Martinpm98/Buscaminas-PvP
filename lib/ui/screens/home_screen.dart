import 'package:material_ui/material_ui.dart';

import '../../app/app_services.dart';
import '../../app/theme.dart';
import '../../core/models/achievement.dart';
import '../../core/models/game_mode.dart';
import '../widgets/ad_banner_widget.dart';
import 'achievements_screen.dart';
import 'mode_setup_screen.dart';

class HomeScreen extends StatefulWidget {
  final AppServices services;

  const HomeScreen({super.key, required this.services});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String _playerName = 'Jugador';

  @override
  void initState() {
    super.initState();
    _loadPlayerName();
  }

  Future<void> _loadPlayerName() async {
    final name = await widget.services.prefs.getPlayerName();
    if (mounted) setState(() => _playerName = name);
  }

  Future<void> _editPlayerName() async {
    final controller = TextEditingController(text: _playerName);
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Nombre de jugador'),
        content: TextField(
          controller: controller,
          maxLength: 18,
          decoration: const InputDecoration(
            hintText: 'Tu apodo para partidas PvP',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () async {
              await widget.services.prefs.setPlayerName(controller.text);
              await _loadPlayerName();
              if (ctx.mounted) Navigator.of(ctx).pop();
            },
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
  }

  void _openMode(GameMode mode) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ModeSetupScreen(
          services: widget.services,
          mode: mode,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
                children: [
                  // Encabezado con perfil y Google Play Games
                  Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [AppColors.player1, AppColors.player2],
                          ),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Icon(
                          Icons.flag_rounded,
                          color: Colors.white,
                          size: 28,
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Buscaminas PvP',
                              style: TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 0.2,
                              ),
                            ),
                            Text(
                              'Flags · Clásico · Solitario',
                              style: TextStyle(
                                fontSize: 13,
                                color: Colors.white60,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Cambiar nombre',
                        icon: const Icon(Icons.person_outline_rounded),
                        onPressed: _editPlayerName,
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  // Estado de Google Play Games
                  ListenableBuilder(
                    listenable: widget.services.playGames,
                    builder: (context, _) {
                      final pg = widget.services.playGames;
                      return Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.sports_esports_rounded,
                              color: pg.isSignedIn
                                  ? AppColors.accentGreen
                                  : Colors.white54,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                pg.isSignedIn
                                    ? 'Play Games: ${pg.playerName ?? _playerName}'
                                    : 'Jugador: $_playerName',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                            if (!pg.isSignedIn)
                              TextButton(
                                onPressed: () => pg.signIn(),
                                child: const Text('Conectar Play Games'),
                              ),
                          ],
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 22),
                  const Text(
                    'Modos de juego',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: Colors.white70,
                    ),
                  ),
                  const SizedBox(height: 12),
                  _ModeCard(
                    mode: GameMode.pvpFlags,
                    icon: Icons.flag_rounded,
                    accent: AppColors.player1,
                    badge: 'ESTILO MESSENGER',
                    onTap: () => _openMode(GameMode.pvpFlags),
                  ),
                  const SizedBox(height: 12),
                  _ModeCard(
                    mode: GameMode.pvpClassic,
                    icon: Icons.bolt_rounded,
                    accent: AppColors.player2,
                    badge: 'DUELO DIRECTO',
                    onTap: () => _openMode(GameMode.pvpClassic),
                  ),
                  const SizedBox(height: 12),
                  _ModeCard(
                    mode: GameMode.solo,
                    icon: Icons.grid_on_rounded,
                    accent: AppColors.accentGreen,
                    badge: 'CHICO · MEDIANO · GRANDE',
                    onTap: () => _openMode(GameMode.solo),
                  ),
                  const SizedBox(height: 20),
                  // Sección de Logros
                  ListenableBuilder(
                    listenable: widget.services.playGames,
                    builder: (context, _) {
                      final count = widget.services.playGames.unlockedIds.length;
                      final total = AchievementCatalog.all.length;
                      return Card(
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 8,
                          ),
                          leading: CircleAvatar(
                            backgroundColor:
                                AppColors.accentGold.withValues(alpha: 0.16),
                            child: const Icon(
                              Icons.emoji_events_rounded,
                              color: AppColors.accentGold,
                            ),
                          ),
                          title: const Text(
                            'Logros',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 16,
                            ),
                          ),
                          subtitle: Text(
                            '$count de $total obtenidos · Google Play Games',
                            style: const TextStyle(color: Colors.white70),
                          ),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => AchievementsScreen(
                                  services: widget.services,
                                ),
                              ),
                            );
                          },
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
            AdBannerWidget(adService: widget.services.ads),
          ],
        ),
      ),
    );
  }
}

class _ModeCard extends StatelessWidget {
  final GameMode mode;
  final IconData icon;
  final Color accent;
  final String badge;
  final VoidCallback onTap;

  const _ModeCard({
    required this.mode,
    required this.icon,
    required this.accent,
    required this.badge,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Ink(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: accent.withValues(alpha: 0.55), width: 1.4),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              accent.withValues(alpha: 0.15),
              AppColors.surface,
            ],
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 54,
              height: 54,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, color: accent, size: 30),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      badge,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: accent,
                        letterSpacing: 0.6,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    mode.title,
                    style: const TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    mode.subtitle,
                    style: const TextStyle(
                      fontSize: 13,
                      color: Colors.white70,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, size: 28),
          ],
        ),
      ),
    );
  }
}
