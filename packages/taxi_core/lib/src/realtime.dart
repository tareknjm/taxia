import 'package:socket_io_client/socket_io_client.dart' as io;

import 'models.dart';

/// Connexion temps réel ; voir docs/TEMPS_REEL.md. Se rétablit seule et reçoit alors un `sync`.
class Realtime {
  Realtime({required this.onSync, required this.onNotification, required this.onOnline, this.onTaxi});

  final void Function(Json state) onSync;
  final void Function(String event, Json payload) onNotification;
  final void Function(bool online) onOnline;
  final void Function(Json taxi)? onTaxi;
  final _seen = <String>{};
  io.Socket? _socket;

  void connect(String url, String token) {
    final socket = io.io(
      url,
      io.OptionBuilder()
          .setTransports(['websocket'])
          .setAuth({'token': token})
          .enableForceNew()
          .disableAutoConnect()
          .setReconnectionDelayMax(5000)
          .build(),
    );
    _socket = socket;
    socket.onConnect((_) => onOnline(true));
    socket.onDisconnect((_) => onOnline(false));
    socket.onConnectError((_) => onOnline(false));
    socket.on('sync', (data) {
      final state = _acknowledge(data);
      for (final n in state['missed'] as List) {
        _seen.add(n['id'] as String);
      }
      onSync(state);
    });
    socket.on('notification', (data) {
      final n = _acknowledge(data);
      // Un même message peut arriver deux fois (reprise après coupure).
      if (_seen.add(n['id'] as String)) onNotification(n['event'], Json.from(n['payload']));
    });
    socket.on('taxi', (data) => onTaxi?.call(Json.from(data as Map)));
    socket.connect();
  }

  void dispose() {
    _socket?.dispose();
    _socket = null;
  }

  /// Avec un accusé demandé, la bibliothèque livre `[message, fonction]`.
  static Json _acknowledge(dynamic data) {
    if (data is! List) return Json.from(data as Map);
    if (data.last is Function) (data.last as Function)(null);
    return Json.from(data.first as Map);
  }
}
