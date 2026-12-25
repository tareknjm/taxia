import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:latlong2/latlong.dart';
import 'package:taxi_core/taxi_core.dart';

import 'position_source.dart';

/// État de l'application chauffeur. Le serveur fait foi : chaque événement déclenche une relecture.
class DriverController extends ChangeNotifier {
  DriverController(this.session, {PositionSource Function(TaxiLine? line)? source})
      : _customSource = source {
    _realtime = Realtime(onSync: _onSync, onNotification: _onNotification, onOnline: _onOnline)
      ..connect(api.baseUrl, api.token!);
    _load();
  }

  /// Fréquence d'envoi du cahier des charges (§07).
  static const sendEvery = Duration(seconds: 5);

  final Session session;
  final PositionSource Function(TaxiLine?)? _customSource;
  late final Realtime _realtime;
  PositionSource? _source;
  Timer? _sender;
  int _seq = 0;
  bool _sending = false, _sendingWalkIns = false, _disposed = false;
  int? _wantedWalkIns;

  bool loading = true, online = true;
  Object? loadError;
  String? gpsProblem;
  Dossier? dossier;
  Ride? ride;
  TaxiLine? line;
  LatLng? position;
  List<Booking> bookings = [];

  TaxiApi get api => session.api;
  List<Booking> get requests => [for (final b in bookings) if (b.pending && b.secondsLeft() > 0) b];
  List<Booking> get groups => [for (final b in bookings) if (b.active && !b.pending) b];

  /// Passagers de la rue et places libres, tout de suite après l'appui, avant la réponse du serveur.
  int get walkIns => _wantedWalkIns ?? ride?.walkIns ?? 0;
  int get freeSeats => ride == null ? 0 : ride!.free + ride!.walkIns - walkIns;

  Future<void> _load() async {
    loadError = null;
    try {
      dossier = await api.dossier();
      await _setRide(await api.currentRide());
      if (ride != null) bookings = await api.incoming();
    } catch (e) {
      loadError = e;
    }
    loading = false;
    _changed();
  }

  Future<void> reload() => _load();

  void _onOnline(bool value) {
    online = value;
    _changed();
  }

  Future<void> _onSync(Json state) async {
    bookings = [for (final b in state['bookings'] as List) Booking.fromJson(Json.from(b as Map))];
    await _setRide(state['ride'] == null ? null : Ride.fromJson(Json.from(state['ride'] as Map)));
    _changed();
  }

  Future<void> _onNotification(String event, Json payload) async {
    if (event == 'booking.pending') {
      SystemSound.play(SystemSoundType.alert);
      HapticFeedback.heavyImpact();
    }
    try {
      if (event.startsWith('account.')) await session.refreshUser();
      await refresh();
    } catch (_) {
      // Relu à la prochaine connexion temps réel.
    }
  }

  Future<void> refresh() async {
    final freshRide = await api.currentRide();
    bookings = await api.incoming();
    await _setRide(freshRide);
    _changed();
  }

  Future<void> saveDossier(Map<String, dynamic> body) async {
    dossier = await api.saveDossier(body);
    _changed();
    dossier = await api.submitDossier();
    _changed();
  }

  Future<void> reloadDossier() async {
    dossier = await api.dossier();
    _changed();
  }

  Future<void> open(TaxiLine chosen, int capacity) async {
    line = chosen;
    await _setRide(await api.openRide(chosen.id, capacity));
    _changed();
  }

  Future<void> close() async {
    await api.closeRide(ride!.id);
    await _setRide(null);
    bookings = [];
    _changed();
  }

  /// Au terminus : même capacité, dans l'autre sens.
  Future<void> turnBack() async {
    final back = await api.turnBack(ride!.id);
    bookings = [];
    await _setRide(back);
    _changed();
  }

  /// Plusieurs appuis rapprochés se suivent sans se perdre : seul le dernier total compte.
  /// L'écart part du compte à jour, pas de celui affiché : deux appuis entre deux images comptent deux fois.
  Future<void> addWalkIns(int delta) async {
    if (ride == null || delta > freeSeats || walkIns + delta < 0) return;
    _wantedWalkIns = walkIns + delta;
    _changed();
    if (_sendingWalkIns) return;
    _sendingWalkIns = true;
    try {
      while (ride != null && _wantedWalkIns != ride!.walkIns) {
        final fresh = await api.setWalkIns(ride!.id, _wantedWalkIns!);
        if (ride?.id != fresh.id) break; // course terminée entre-temps
        ride = fresh;
      }
    } finally {
      _sendingWalkIns = false;
      _wantedWalkIns = null;
      _changed();
    }
  }

  /// Après un refus du serveur (expiration, annulation), l'écran est quand même remis à jour.
  Future<void> act(Booking b, String action, {String? reason}) async {
    try {
      await api.act(b.id, action, reason: reason);
    } finally {
      // Un échec de relecture ne doit pas masquer la réponse à l'action.
      await refresh().catchError((_) {});
    }
  }

  Future<void> _setRide(Ride? next) async {
    final changed = next?.id != ride?.id;
    ride = next;
    if (!changed) return;
    await _stopSending();
    if (next == null) {
      position = null;
      line = null;
      return;
    }
    if (line?.id != next.lineId) {
      try {
        line = await api.line(next.lineId);
      } on ApiException {
        line = null; // version de ligne retirée depuis : la course continue sans le tracé
      }
    }
    if (_disposed || ride?.id != next.id) return;
    _seq = next.lastSeq;
    await _startSending(next.id);
  }

  Future<void> _startSending(String rideId) async {
    final source = _source = _customSource?.call(line) ??
        defaultPositionSource(line, waiting: () => [for (final b in groups) if (b.state != 'on_board') b.pickup]);
    gpsProblem = null;
    try {
      await source.start();
    } catch (e) {
      gpsProblem = e is String ? e : 'unavailable';
      _changed();
      return;
    }
    if (_disposed || _source != source) return source.stop();
    _sender = Timer.periodic(sendEvery, (_) => _send(rideId));
    await _send(rideId);
  }

  Future<void> retryGps() async {
    final id = ride?.id;
    await _stopSending();
    if (id != null) await _startSending(id);
    _changed();
  }

  /// Seule la position la plus récente compte : une mesure non envoyée n'est pas mise en attente.
  Future<void> _send(String rideId) async {
    final fix = _source?.latest();
    if (fix == null || _sending) return;
    _sending = true;
    position = fix.at;
    _changed();
    try {
      final arrivals = await api.sendPosition(rideId, ++_seq, fix.at, fix.measuredAt);
      if (arrivals) await refresh();
    } on NetworkException {
      // La mesure suivante part dans 5 s.
    } on ApiException {
      // Course clôturée ailleurs : l'état sera relu à la prochaine synchronisation.
    } finally {
      _sending = false;
    }
  }

  Future<void> _stopSending() async {
    _sender?.cancel();
    _sender = null;
    final source = _source;
    _source = null;
    await source?.stop();
  }

  void _changed() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _realtime.dispose();
    _stopSending();
    super.dispose();
  }
}
