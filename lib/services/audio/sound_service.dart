import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

import '../../core/storage/preferences_service.dart';

/// Servicio de efectos de sonido estilo Windows Live Messenger Minesweeper Flags.
/// Usa reproducción de baja latencia con archivos WAV embebidos (100% offline).
class SoundService extends ChangeNotifier {
  final PreferencesService _prefs;
  final List<AudioPlayer> _pool = [];
  int _nextPlayerIndex = 0;
  bool _enabled = true;
  bool _initialized = false;

  SoundService(this._prefs);

  bool get enabled => _enabled;

  Future<void> init() async {
    _enabled = await _prefs.isSoundEnabled();
    if (!_initialized && !kIsWeb) {
      try {
        for (int i = 0; i < 4; i++) {
          final p = AudioPlayer();
          await p.setPlayerMode(PlayerMode.lowLatency);
          _pool.add(p);
        }
        _initialized = true;
      } catch (_) {
        // Entorno de pruebas sin plugin nativo de audio
      }
    }
    notifyListeners();
  }

  Future<void> toggleSound() async {
    _enabled = !_enabled;
    await _prefs.setSoundEnabled(_enabled);
    notifyListeners();
  }

  Future<void> _play(String fileName, {double volume = 0.85}) async {
    if (!_enabled || _pool.isEmpty) return;
    try {
      final player = _pool[_nextPlayerIndex];
      _nextPlayerIndex = (_nextPlayerIndex + 1) % _pool.length;
      await player.stop();
      await player.play(AssetSource('sounds/$fileName'), volume: volume);
    } catch (_) {
      // Ignorar si el dispositivo no puede reproducir audio
    }
  }

  void playTileOpen() => _play('tile_open.wav', volume: 0.75);
  void playFloodOpen() => _play('flood_open.wav', volume: 0.8);
  void playMineFlag() => _play('mine_flag.wav', volume: 0.95);
  void playBombBlast() => _play('bomb_blast.wav', volume: 1.0);
  void playTurnSwitch() => _play('turn_switch.wav', volume: 0.65);
  void playVictory() => _play('victory.wav', volume: 0.95);
  void playDefeat() => _play('defeat.wav', volume: 0.9);
}
