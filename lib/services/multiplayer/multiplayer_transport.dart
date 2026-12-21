import 'dart:async';

import '../../core/models/game_mode.dart';

/// Interfaz unificada de transporte multijugador para:
/// - NearbyTransport (Local sin internet vía Bluetooth + Wi-Fi Direct)
/// - FirebaseTransport (En línea vía Firebase Realtime Database)
abstract class MultiplayerTransport {
  Stream<Map<String, dynamic>> get incomingMessages;
  Stream<bool> get connectionState;

  bool get isHost;
  String get opponentName;
  MatchOpponent get opponentType;

  Future<void> send(Map<String, dynamic> payload);
  Future<void> dispose();
}

class MatchMessage {
  static Map<String, dynamic> startMatch({
    required GameMode mode,
    required int seed,
    BoardSize boardSize = BoardSize.medium,
  }) =>
      {
        'type': 'start',
        'mode': mode.name,
        'seed': seed,
        'boardSize': boardSize.name,
      };

  static Map<String, dynamic> flagsMove({
    required int row,
    required int col,
    required bool useBomb,
  }) =>
      {
        'type': 'flags_move',
        'row': row,
        'col': col,
        'useBomb': useBomb,
      };

  static Map<String, dynamic> classicState({
    required double progress,
    required String status, // 'playing' | 'won' | 'lost'
  }) =>
      {
        'type': 'classic_state',
        'progress': progress,
        'status': status,
      };

  static Map<String, dynamic> rematch({required int seed}) => {
        'type': 'rematch',
        'seed': seed,
      };
}
