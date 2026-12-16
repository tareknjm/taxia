import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';
import 'package:taxi_core/taxi_core.dart';

/// État de l'application client : saisie du trajet, puis suivi de la réservation.
class ClientController extends ChangeNotifier {
  ClientController(this.session) {
    _realtime = Realtime(onSync: _onSync, onNotification: _onNotification, onOnline: _onOnline, onTaxi: _onTaxi)
      ..connect(api.baseUrl, api.token!);
    loadCities();
  }

  final Session session;
  late final Realtime _realtime;
  bool _disposed = false;

  bool online = true;
  Object? loadError;
  List<City> cities = [];
  City? city;
  List<TaxiLine> lines = [];

  LatLng? pickup, dropoff;
  int partySize = 1;

  /// `null` tant qu'aucune recherche n'a été lancée pour ce trajet.
  List<TaxiOption>? options;

  /// Réservation affichée : en cours, ou terminée tant que le client n'a pas vu l'issue.
  Booking? booking;
  TaxiView? taxi;

  TaxiApi get api => session.api;
  bool get canSearch => city != null && pickup != null && dropoff != null;

  Future<void> loadCities() async {
    loadError = null;
    try {
      cities = await api.cities();
      if (cities.isNotEmpty) await chooseCity(city ?? cities.first);
    } catch (e) {
      loadError = e;
    }
    _changed();
  }

  Future<void> chooseCity(City chosen) async {
    final fresh = await api.lines(chosen.id);
    city = chosen;
    lines = fresh;
    clearTrip();
  }

  /// Premier appui : départ. Deuxième : arrivée. Ensuite, on corrige l'arrivée.
  void tapMap(LatLng at) {
    if (booking != null) return;
    if (pickup == null) {
      pickup = at;
    } else {
      dropoff = at;
    }
    options = null;
    _changed();
  }

  void setPickup(LatLng at) {
    pickup = at;
    options = null;
    _changed();
  }

  void setPartySize(int n) {
    partySize = n;
    options = null;
    _changed();
  }

  void clearTrip() {
    pickup = dropoff = null;
    options = null;
    _changed();
  }

  Future<void> search() async {
    options = await api.search(city!.id, pickup!, dropoff!, partySize);
    _changed();
  }

  Future<void> request(TaxiOption option) async {
    try {
      _show(await api.requestSeats(option.rideId, pickup!, dropoff!, partySize));
    } on ApiException catch (e) {
      // Le taxi vient de partir ou de se remplir : la liste affichée n'est plus à jour.
      if (e.code == 'ride_not_available') await search();
      rethrow;
    }
  }

  Future<void> cancel() async {
    final id = booking!.id;
    try {
      await api.act(id, 'cancel');
    } finally {
      await _reload(id);
    }
  }

  /// Ferme l'écran d'issue ; le trajet saisi est gardé si la demande n'a pas abouti.
  void dismissOutcome() {
    final completed = booking?.state == 'dropped';
    booking = null;
    taxi = null;
    options = null;
    if (completed) clearTrip();
    _changed();
  }

  void _show(Booking next) {
    final shown = booking;
    if (shown != null && shown.id == next.id && next.version < shown.version) return;
    booking = next;
    if (next.state != 'accepted' && next.state != 'approaching') taxi = null;
    _changed();
  }

  void _onOnline(bool value) {
    online = value;
    _changed();
  }

  Future<void> _onSync(Json state) async {
    if (state['booking'] != null) {
      _show(Booking.fromJson(Json.from(state['booking'] as Map)));
      taxi = state['taxi'] == null ? null : TaxiView.fromJson(Json.from(state['taxi'] as Map));
      _changed();
    } else if (booking?.active ?? false) {
      await _reload(booking!.id); // terminée pendant la coupure : on montre son issue
    }
  }

  Future<void> _onNotification(String event, Json payload) async {
    if (event.startsWith('account.')) {
      try {
        await session.refreshUser();
      } catch (_) {}
    } else if (payload['bookingId'] is String && event.startsWith('booking.')) {
      await _reload(payload['bookingId']);
    }
  }

  Future<void> _reload(String id) async {
    // Une autre réservation que celle affichée n'intéresse que l'historique.
    if (booking != null && booking!.id != id && booking!.active) return;
    try {
      final fresh = await api.booking(id);
      if (booking == null && !fresh.active) return; // issue déjà vue et fermée
      _show(fresh);
    } catch (_) {
      // Repris par le `sync` de la prochaine connexion.
    }
  }

  void _onTaxi(Json json) {
    final next = TaxiView.fromJson(json);
    if (booking?.id != next.bookingId || !next.supersedes(taxi)) return;
    taxi = next;
    _changed();
  }

  void _changed() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _realtime.dispose();
    super.dispose();
  }
}
