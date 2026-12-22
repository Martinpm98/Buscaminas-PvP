import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:nearby_connections/nearby_connections.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../core/models/game_mode.dart';
import 'multiplayer_transport.dart';

class DiscoveredPeer {
  final String endpointId;
  final String name;

  const DiscoveredPeer({required this.endpointId, required this.name});
}

/// Multijugador local 100% sin internet usando Google Nearby Connections
/// (Bluetooth + BLE + Wi-Fi Direct P2P sin emparejamiento manual).
class NearbyTransport implements MultiplayerTransport {
  static String serviceIdFor(GameMode mode) =>
      'com.buscaminaspvp.nearby.${mode.name}';

  final Nearby _nearby = Nearby();
  final _incomingController = StreamController<Map<String, dynamic>>.broadcast();
  final _connectionController = StreamController<bool>.broadcast();
  final _peersController = StreamController<List<DiscoveredPeer>>.broadcast();

  final Map<String, DiscoveredPeer> _discoveredPeers = {};

  bool _isHost = false;
  String? _connectedEndpointId;
  String _opponentName = 'Rival Local';

  @override
  Stream<Map<String, dynamic>> get incomingMessages => _incomingController.stream;

  @override
  Stream<bool> get connectionState => _connectionController.stream;

  Stream<List<DiscoveredPeer>> get discoveredPeers => _peersController.stream;

  @override
  bool get isHost => _isHost;

  @override
  String get opponentName => _opponentName;

  @override
  MatchOpponent get opponentType => MatchOpponent.nearbyLocal;

  Future<bool> requestPermissions() async {
    final statuses = await [
      Permission.bluetoothScan,
      Permission.bluetoothConnect,
      Permission.bluetoothAdvertise,
      Permission.nearbyWifiDevices,
      Permission.locationWhenInUse,
    ].request();

    // En Android 12+ se requieren permisos Bluetooth; en Android <= 11 se usa Location.
    final btGranted = (statuses[Permission.bluetoothScan]?.isGranted ?? true) &&
        (statuses[Permission.bluetoothConnect]?.isGranted ?? true) &&
        (statuses[Permission.bluetoothAdvertise]?.isGranted ?? true);
    final locGranted = statuses[Permission.locationWhenInUse]?.isGranted ?? true;
    return btGranted || locGranted;
  }

  /// Anfitrión: anuncia la partida localmente solo para jugadores del mismo modo.
  Future<void> startHosting({
    required GameMode mode,
    required String hostName,
    required void Function(String peerName) onPeerConnected,
    required void Function(String error) onError,
  }) async {
    _isHost = true;
    try {
      await _nearby.stopAdvertising();
      await _nearby.stopDiscovery();
      await _nearby.startAdvertising(
        hostName,
        Strategy.P2P_POINT_TO_POINT,
        serviceId: serviceIdFor(mode),
        onConnectionInitiated: (endpointId, info) async {
          _opponentName = info.endpointName;
          await _nearby.acceptConnection(
            endpointId,
            onPayLoadRecieved: (endId, payload) => _handlePayload(payload),
          );
        },
        onConnectionResult: (endpointId, status) {
          if (status == Status.CONNECTED) {
            _connectedEndpointId = endpointId;
            _nearby.stopAdvertising();
            _connectionController.add(true);
            onPeerConnected(_opponentName);
          } else {
            onError('No se pudo establecer conexión ($status).');
          }
        },
        onDisconnected: (endpointId) {
          if (_connectedEndpointId == endpointId) {
            _connectedEndpointId = null;
            _connectionController.add(false);
          }
        },
      );
    } catch (e) {
      onError('Error iniciando partida local: $e');
    }
  }

  /// Invitado: busca únicamente partidas locales cercanas del mismo modo.
  Future<void> startDiscovery({
    required GameMode mode,
    required String playerName,
    required void Function(String error) onError,
  }) async {
    _isHost = false;
    _discoveredPeers.clear();
    _peersController.add(const []);
    try {
      await _nearby.stopAdvertising();
      await _nearby.stopDiscovery();
      await _nearby.startDiscovery(
        playerName,
        Strategy.P2P_POINT_TO_POINT,
        serviceId: serviceIdFor(mode),
        onEndpointFound: (endpointId, name, svcId) {
          _discoveredPeers[endpointId] = DiscoveredPeer(
            endpointId: endpointId,
            name: name,
          );
          _peersController.add(_discoveredPeers.values.toList());
        },
        onEndpointLost: (endpointId) {
          if (endpointId != null) {
            _discoveredPeers.remove(endpointId);
            _peersController.add(_discoveredPeers.values.toList());
          }
        },
      );
    } catch (e) {
      onError('Error buscando partidas cercanas: $e');
    }
  }

  Future<void> connectToPeer({
    required String playerName,
    required DiscoveredPeer peer,
    required void Function() onConnected,
    required void Function(String error) onError,
  }) async {
    try {
      _opponentName = peer.name;
      await _nearby.requestConnection(
        playerName,
        peer.endpointId,
        onConnectionInitiated: (endpointId, info) async {
          await _nearby.acceptConnection(
            endpointId,
            onPayLoadRecieved: (endId, payload) => _handlePayload(payload),
          );
        },
        onConnectionResult: (endpointId, status) {
          if (status == Status.CONNECTED) {
            _connectedEndpointId = endpointId;
            _nearby.stopDiscovery();
            _connectionController.add(true);
            onConnected();
          } else {
            onError('Conexión rechazada o fallida ($status).');
          }
        },
        onDisconnected: (endpointId) {
          if (_connectedEndpointId == endpointId) {
            _connectedEndpointId = null;
            _connectionController.add(false);
          }
        },
      );
    } catch (e) {
      onError('Error conectando con ${peer.name}: $e');
    }
  }

  void _handlePayload(Payload payload) {
    if (payload.type != PayloadType.BYTES || payload.bytes == null) return;
    try {
      final decoded = utf8.decode(payload.bytes!);
      final map = jsonDecode(decoded) as Map<String, dynamic>;
      _incomingController.add(map);
    } catch (_) {
      // Ignorar paquetes malformados
    }
  }

  @override
  Future<void> send(Map<String, dynamic> payload) async {
    final endpointId = _connectedEndpointId;
    if (endpointId == null) return;
    final bytes = Uint8List.fromList(utf8.encode(jsonEncode(payload)));
    await _nearby.sendBytesPayload(endpointId, bytes);
  }

  @override
  Future<void> dispose() async {
    try {
      await _nearby.stopAdvertising();
      await _nearby.stopDiscovery();
      await _nearby.stopAllEndpoints();
    } catch (_) {}
    await _incomingController.close();
    await _connectionController.close();
    await _peersController.close();
  }
}
