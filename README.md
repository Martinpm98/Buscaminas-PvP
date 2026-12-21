# Buscaminas PvP

Juego de buscaminas competitivo y clásico para Android desarrollado en **Flutter**, inspirado en el clásico *Minesweeper Flags* de Windows Live Messenger.

## Modos de juego
- **PvP Flags:** Tablero compartido 16×16 con 51 minas. Turnos alternos; encontrar una mina suma +1 punto y otorga otro turno. Incluye la clásica **Bomba 5×5** (1 uso cuando vas perdiendo). Gana el primero en llegar a 26 minas.
- **PvP Clásico:** Duelo directo en tableros paralelos con la misma semilla. Gana el primero en despejar el tablero o quien permanezca activo si el rival detona una mina.
- **Solitario:** Buscaminas tradicional individual con tableros **Chico (9×9)**, **Mediano (16×16)** y **Grande (16×30)**.

## Opciones de partida (Modos PvP)
- **En línea:** Partida rápida y salas privadas por código (Firebase Realtime Database).
- **Local sin internet:** Conexión P2P por Bluetooth / Wi-Fi Direct sin emparejamiento manual (Google Nearby Connections).
- **Contra la IA:** Dificultad **Baja**, **Media** y **Alta**.

## Servicios integrados
- **Google Play Games Services v2:** Inicio de sesión y sección de **Logros** (obtenidos, pendientes y vista oficial de Google).
- **Google AdMob:** Banners y anuncios intersticiales (configurado con IDs de prueba en desarrollo).

Consulta [`CONFIGURACION_PRODUCCION.md`](CONFIGURACION_PRODUCCION.md) para conectar tus credenciales de Firebase, Google Play Console y AdMob antes de publicar en Google Play.
