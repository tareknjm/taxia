import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:taxi_core/taxi_core.dart';

import 'booking_panel.dart';
import 'client_controller.dart';
import 'history_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.session});
  final Session session;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final _client = ClientController(widget.session);

  @override
  void dispose() {
    _client.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: _client,
        builder: (context, _) {
          final booking = _client.booking;
          final pickup = booking?.pickup ?? _client.pickup;
          final dropoff = booking?.dropoff ?? _client.dropoff;
          final stale = booking != null && (_client.taxi?.stale() ?? false);
          return Scaffold(
            appBar: AppBar(
              title: Text(_client.city?.name ?? 'Blasa'),
              actions: [
                if (_client.cities.length > 1 && booking == null)
                  PopupMenuButton<City>(
                    tooltip: 'Changer de ville',
                    icon: const Icon(Icons.location_city_outlined),
                    onSelected: (c) => attempt(context, () => _client.chooseCity(c)),
                    itemBuilder: (_) => [for (final c in _client.cities) PopupMenuItem(value: c, child: Text(c.name))],
                  ),
                IconButton(
                  tooltip: 'Mes trajets',
                  icon: const Icon(Icons.history_rounded),
                  onPressed: () => Navigator.push(
                      context, MaterialPageRoute<void>(builder: (_) => HistoryScreen(api: _client.api))),
                ),
                IconButton(
                    tooltip: 'Se déconnecter', icon: const Icon(Icons.logout_rounded), onPressed: widget.session.logout),
              ],
            ),
            body: Column(children: [
              if (!_client.online) const NoticeBar('Hors ligne. Ta place et ton prix restent les mêmes.'),
              if (widget.session.user!.suspended)
                NoticeBar(errorText(ApiException(403, 'account_suspended')), tone: BlasaTone.danger, icon: Icons.block_rounded),
              if (_client.loadError != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(blasaEdge, 8, blasaEdge, 0),
                  child: StatusBanner(errorText(_client.loadError!),
                      tone: BlasaTone.warning, icon: Icons.cloud_off_rounded, actionLabel: 'Réessayer', onAction: _client.loadCities),
                ),
              Expanded(
                child: TaxiMap(
                  stale: stale,
                  lines: _client.lines,
                  onTap: booking == null ? _client.tapMap : null,
                  markers: [
                    if (booking == null)
                      for (final o in _client.options ?? const <TaxiOption>[])
                        mapPin(o.position, TaxiPin.taxi, 'Taxi de ${o.driverName}'),
                    if (pickup != null) mapPin(pickup, TaxiPin.me, 'Départ'),
                    if (dropoff != null) mapPin(dropoff, TaxiPin.dropoff, 'Arrivée'),
                    if (_client.taxi?.at != null) mapPin(_client.taxi!.at!, TaxiPin.taxi, 'Ton taxi'),
                  ],
                ),
              ),
              ConstrainedBox(
                constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.55),
                child: booking != null ? BookingPanel(client: _client) : TripPanel(client: _client),
              ),
            ]),
          );
        },
      );
}

class TripPanel extends StatelessWidget {
  const TripPanel({super.key, required this.client});
  final ClientController client;

  Future<void> _useMyPosition() async {
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();
    if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
      throw _NoPosition();
    }
    final p = await Geolocator.getCurrentPosition();
    client.setPickup(LatLng(p.latitude, p.longitude));
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final options = client.options;
    final prompt = client.pickup == null
        ? 'Touche la carte à ton point de départ'
        : client.dropoff == null
            ? 'Touche la carte à ta destination'
            : 'Combien de passagers ?';
    return BlasaSheet(
      child: ListView(shrinkWrap: true, children: [
        Text(prompt, style: text.titleLarge),
        const SizedBox(height: 12),
        if (client.pickup == null)
          BlasaButton('Partir de ma position', kind: BlasaButtonKind.secondary, icon: Icons.my_location_rounded, onPressed: () async {
            try {
              await _useMyPosition();
            } catch (_) {
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Position indisponible. Touche la carte à ton point de départ.')));
            }
          }),
        if (client.canSearch) ...[
          Center(
            child: SeatStepper(
              value: client.partySize,
              max: 6,
              onChanged: client.setPartySize,
              label: passengersText(client.partySize),
              decrementLabel: 'Un passager de moins',
              incrementLabel: 'Un passager de plus',
            ),
          ),
          const SizedBox(height: 12),
          ActionButton(options == null ? 'Chercher un taxi' : 'Actualiser', onPressed: client.search),
        ],
        if (client.pickup != null)
          BlasaButton('Recommencer le trajet', kind: BlasaButtonKind.ghost, onPressed: client.clearTrip),
        if (options != null && options.isEmpty)
          EmptyState(
            icon: Icons.local_taxi_outlined,
            title: 'Aucun taxi pour l’instant',
            message: 'Vérifie que tes points sont proches de la ligne et dans son sens, ou réessaie dans quelques minutes.',
          ),
        for (final o in options ?? const <TaxiOption>[])
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: OptionTile(option: o, onRequest: () => client.request(o)),
          ),
      ]),
    );
  }
}

class _NoPosition implements Exception {}

class OptionTile extends StatelessWidget {
  const OptionTile({super.key, required this.option, required this.onRequest});
  final TaxiOption option;
  final Future<void> Function() onRequest;

  @override
  Widget build(BuildContext context) {
    final o = option;
    return TaxiOptionCard(
      etaText: 'Arrive dans ${durationText(o.etaSec)}',
      driverName: o.driverName,
      vehicle: o.vehicleModel,
      rating: o.rating,
      ratingCount: o.ratingCount,
      newLabel: 'Nouveau',
      direct: o.direct,
      kindText: o.direct ? 'Trajet direct' : 'Détour de ${durationText(o.detourSec)}',
      seatsText: seatsText(o.freeSeats),
      requestLabel: 'Demander',
      onRequest: () => attempt(context, onRequest),
    );
  }
}
