import 'dart:async';
import 'dart:math';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';

import '../../core/models/game_mode.dart';
import 'multiplayer_transport.dart';

/// Multijugador en línea con Firebase Realtime Database:
/// - Salas privadas con código de 6 caracteres.
/// - Partida rápida (Quick Match) por modo de juego.
class FirebaseTransport implements MultiplayerTransport {
  final _incomingController = StreamController<Map<String, dynamic>>.broadcast();
  final _connectionController = StreamController<bool>.broadcast();

  StreamSubscription<DatabaseEvent>? _eventsSub;
  StreamSubscription<DatabaseEvent>? _guestSub;

  DatabaseReference? _roomRef;
  String? _roomCode;
  String? _myUid;
  bool _isHost = false;
  String _opponentName = 'Rival Online';

  static bool get isFirebaseReady => Firebase.apps.isNotEmpty;

  String? get roomCode => _roomCode;

  @override
  Stream<Map<String, dynamic>> get incomingMessages => _incomingController.stream;

  @override
  Stream<bool> get connectionState => _connectionController.stream;

  @override
  bool get isHost => _isHost;

  @override
  String get opponentName => _opponentName;

  @override
  MatchOpponent get opponentType => MatchOpponent.online;

  Future<String> _ensureAuth() async {
    if (!isFirebaseReady) {
      throw StateError(
        'Firebase aún no está configurado. Agrega tu archivo android/app/google-services.json para activar el modo en línea.',
      );
    }
    final auth = FirebaseAuth.instance;
    if (auth.currentUser == null) {
      await auth.signInAnonymously();
    }
    _myUid = auth.currentUser!.uid;
    return _myUid!;
  }

  String _generateRoomCode() {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final rng = Random();
    return List.generate(6, (_) => chars[rng.nextInt(chars.length)]).join();
  }

  /// Crea una sala privada y espera a que el rival se una con el código.
  Future<String> createPrivateRoom({
    required GameMode mode,
    required String playerName,
    required BoardSize boardSize,
    required void Function(String guestName) onGuestJoined,
  }) async {
    final uid = await _ensureAuth();
    _isHost = true;
    final code = _generateRoomCode();
    _roomCode = code;

    final db = FirebaseDatabase.instance;
    _roomRef = db.ref('rooms/$code');

    await _roomRef!.set({
      'mode': mode.name,
      'boardSize': boardSize.name,
      'hostUid': uid,
      'hostName': playerName,
      'status': 'waiting',
      'createdAt': ServerValue.timestamp,
    });

    _guestSub = _roomRef!.child('guestName').onValue.listen((event) {
      final guestName = event.snapshot.value as String?;
      if (guestName != null && guestName.isNotEmpty) {
        _opponentName = guestName;
        _connectionController.add(true);
        _listenEvents();
        onGuestJoined(guestName);
      }
    });

    return code;
  }

  /// Se une a una sala existente usando su código de 6 caracteres.
  /// Verifica que la sala corresponda al mismo modo de juego.
  Future<Map<String, dynamic>> joinPrivateRoom({
    required String code,
    required String playerName,
    GameMode? expectedMode,
  }) async {
    final uid = await _ensureAuth();
    _isHost = false;
    final cleanCode = code.trim().toUpperCase();
    _roomCode = cleanCode;

    final db = FirebaseDatabase.instance;
    _roomRef = db.ref('rooms/$cleanCode');

    final snapshot = await _roomRef!.get();
    if (!snapshot.exists || snapshot.value == null) {
      throw StateError('No se encontró ninguna sala con el código $cleanCode.');
    }

    final data = Map<String, dynamic>.from(snapshot.value as Map);
    if (data['status'] != 'waiting') {
      throw StateError('La sala $cleanCode ya está en curso o llena.');
    }
    if (expectedMode != null && data['mode'] != expectedMode.name) {
      final roomMode = GameMode.values.firstWhere(
        (m) => m.name == data['mode'],
        orElse: () => expectedMode,
      );
      throw StateError(
        'La sala $cleanCode es del modo ${roomMode.title}. Entra a ${roomMode.title} para unirte.',
      );
    }

    _opponentName = (data['hostName'] as String?) ?? 'Anfitrión';

    await _roomRef!.update({
      'guestUid': uid,
      'guestName': playerName,
      'status': 'playing',
    });

    _connectionController.add(true);
    _listenEvents();
    return data;
  }

  /// Partida rápida: busca una sala abierta del mismo modo o crea una nueva.
  Future<({bool joinedExisting, String code, Map<String, dynamic>? roomData})>
      quickMatch({
    required GameMode mode,
    required String playerName,
    required BoardSize boardSize,
    required void Function(String guestName) onGuestJoined,
  }) async {
    await _ensureAuth();
    final db = FirebaseDatabase.instance;
    final queueRef = db.ref('quick_match/${mode.name}');
    final snap = await queueRef.get();

    if (snap.exists && snap.value != null) {
      final existingCode = snap.value as String;
      try {
        final roomData = await joinPrivateRoom(
          code: existingCode,
          playerName: playerName,
          expectedMode: mode,
        );
        await queueRef.remove();
        return (joinedExisting: true, code: existingCode, roomData: roomData);
      } catch (_) {
        // La sala expiró o ya se llenó; creamos una nueva
      }
    }

    final newCode = await createPrivateRoom(
      mode: mode,
      playerName: playerName,
      boardSize: boardSize,
      onGuestJoined: (guestName) {
        queueRef.remove();
        onGuestJoined(guestName);
      },
    );
    await queueRef.set(newCode);
    return (joinedExisting: false, code: newCode, roomData: null);
  }

  void _listenEvents() {
    _eventsSub?.cancel();
    _eventsSub = _roomRef!.child('events').onChildAdded.listen((event) {
      if (event.snapshot.value == null) return;
      final map = Map<String, dynamic>.from(event.snapshot.value as Map);
      if (map['senderUid'] == _myUid) return;
      _incomingController.add(map);
    });
  }

  @override
  Future<void> send(Map<String, dynamic> payload) async {
    if (_roomRef == null) return;
    final data = Map<String, dynamic>.from(payload)
      ..['senderUid'] = _myUid
      ..['ts'] = ServerValue.timestamp;
    await _roomRef!.child('events').push().set(data);
  }

  @override
  Future<void> dispose() async {
    await _eventsSub?.cancel();
    await _guestSub?.cancel();
    if (_isHost && _roomRef != null) {
      try {
        await _roomRef!.update({'status': 'closed'});
      } catch (_) {}
    }
    await _incomingController.close();
    await _connectionController.close();
  }
}
