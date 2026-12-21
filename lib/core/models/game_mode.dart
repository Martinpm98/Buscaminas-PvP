enum GameMode {
  pvpFlags,
  pvpClassic,
  solo;

  String get title {
    switch (this) {
      case GameMode.pvpFlags:
        return 'PvP Flags';
      case GameMode.pvpClassic:
        return 'PvP Clásico';
      case GameMode.solo:
        return 'Solitario';
    }
  }

  String get subtitle {
    switch (this) {
      case GameMode.pvpFlags:
        return 'Encuentra más minas que tu rival por turnos';
      case GameMode.pvpClassic:
        return 'Completa el tablero primero o sobrevive al rival';
      case GameMode.solo:
        return 'Buscaminas tradicional en 3 tamaños';
    }
  }

  String get rulesKey => 'hide_rules_$name';

  List<String> get rulesBullets {
    switch (this) {
      case GameMode.pvpFlags:
        return const [
          'Tablero compartido de 16×16 con 51 minas ocultas.',
          'Juegan por turnos: el objetivo es ENCONTRAR las minas, no evitarlas.',
          'Si destapas una mina, colocas tu bandera, sumas +1 punto y vuelves a jugar.',
          'Si destapas un número o casilla vacía, termina tu turno y juega el rival.',
          'Bomba 5×5: tienes 1 uso por partida, disponible solo cuando vas perdiendo. Revela un área 5×5, reclama todas las minas dentro y pasa el turno.',
          'Gana el primer jugador en alcanzar 26 minas.',
        ];
      case GameMode.pvpClassic:
        return const [
          'Ambos jugadores compiten en paralelo con la misma distribución de minas.',
          'Destapa todas las casillas seguras sin detonar ninguna mina.',
          'Usa el modo bandera (o mantén presionado) para marcar minas sospechosas.',
          'Gana el primero en completar su tablero al 100%.',
          'Si un jugador detona una mina, pierde inmediatamente y gana el adversario.',
        ];
      case GameMode.solo:
        return const [
          'Elige tablero Chico (9×9), Mediano (16×16) o Grande (16×30).',
          'Tu primer toque siempre es seguro.',
          'Cada número indica cuántas minas hay en las 8 casillas vecinas.',
          'Usa el botón de bandera (o mantén presionado) para marcar minas y toca un número resuelto para abrir sus vecinas.',
          'Ganas al despejar todas las casillas sin mina en el menor tiempo posible.',
        ];
    }
  }
}

enum MatchOpponent {
  online,
  nearbyLocal,
  ai;

  String get label {
    switch (this) {
      case MatchOpponent.online:
        return 'En línea';
      case MatchOpponent.nearbyLocal:
        return 'Local sin internet (Bluetooth)';
      case MatchOpponent.ai:
        return 'Contra la IA';
    }
  }
}

enum AiDifficulty {
  low,
  medium,
  high;

  String get label {
    switch (this) {
      case AiDifficulty.low:
        return 'Baja';
      case AiDifficulty.medium:
        return 'Media';
      case AiDifficulty.high:
        return 'Alta';
    }
  }

  String get description {
    switch (this) {
      case AiDifficulty.low:
        return 'Relajada, comete errores frecuentes';
      case AiDifficulty.medium:
        return 'Equilibrada, deduce jugadas básicas';
      case AiDifficulty.high:
        return 'Estratégica, aprovecha probabilidades y bomba';
    }
  }
}

enum BoardSize {
  small,
  medium,
  large;

  String get label {
    switch (this) {
      case BoardSize.small:
        return 'Chico';
      case BoardSize.medium:
        return 'Mediano';
      case BoardSize.large:
        return 'Grande';
    }
  }

  int get rows {
    switch (this) {
      case BoardSize.small:
        return 9;
      case BoardSize.medium:
        return 16;
      case BoardSize.large:
        return 30;
    }
  }

  int get cols {
    switch (this) {
      case BoardSize.small:
        return 9;
      case BoardSize.medium:
        return 16;
      case BoardSize.large:
        return 16;
    }
  }

  int get mines {
    switch (this) {
      case BoardSize.small:
        return 10;
      case BoardSize.medium:
        return 40;
      case BoardSize.large:
        return 99;
    }
  }

  String get dimensionsText => '$cols×$rows · $mines minas';
}

enum PlayerSide {
  player1,
  player2;

  PlayerSide get opponent =>
      this == PlayerSide.player1 ? PlayerSide.player2 : PlayerSide.player1;
}
