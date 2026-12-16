import 'package:flutter/material.dart';
import 'package:taxi_core/taxi_core.dart';

import 'dossier_screen.dart';
import 'driver_controller.dart';
import 'open_ride_screen.dart';
import 'ride_screen.dart';

void main() => runApp(DriverApp(session: Session(TaxiApi(), role: 'driver')));

class DriverApp extends StatelessWidget {
  const DriverApp({super.key, required this.session});
  final Session session;

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Grand Taxi Chauffeur',
        debugShowCheckedModeBanner: false,
        theme: taxiTheme(),
        home: AppGate(
          session: session,
          title: 'Grand Taxi Chauffeur',
          home: (_) => DriverHome(session: session),
        ),
      );
}

class DriverHome extends StatefulWidget {
  const DriverHome({super.key, required this.session});
  final Session session;

  @override
  State<DriverHome> createState() => _DriverHomeState();
}

class _DriverHomeState extends State<DriverHome> {
  late final _driver = DriverController(widget.session);

  @override
  void dispose() {
    _driver.dispose();
    super.dispose();
  }

  Widget _screen() {
    if (_driver.loading) return const Center(child: CircularProgressIndicator());
    if (_driver.loadError != null) {
      return Center(
        child: Column(mainAxisSize: MainAxisSize.min, spacing: 16, children: [
          Text(errorText(_driver.loadError!), textAlign: TextAlign.center),
          FilledButton(onPressed: _driver.reload, child: const Text('Réessayer')),
        ]),
      );
    }
    if (_driver.ride != null) return RideScreen(driver: _driver);
    if (_driver.dossier?.state == 'approved') return OpenRideScreen(driver: _driver);
    return DossierScreen(driver: _driver);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: _driver,
        builder: (context, _) => Scaffold(
          appBar: AppBar(
            title: Text(_driver.ride?.direction ?? widget.session.user!.name),
            actions: [
              // Se déconnecter pendant une course couperait le suivi des clients.
              if (_driver.ride == null)
                IconButton(
                    tooltip: 'Se déconnecter', icon: const Icon(Icons.logout), onPressed: widget.session.logout),
            ],
          ),
          body: Column(children: [
            if (!_driver.online) const NoticeBar('Hors ligne. Reconnexion en cours…'),
            if (widget.session.user!.suspended) NoticeBar(errorText(ApiException(403, 'account_suspended')), color: TaxiColors.red),
            Expanded(child: _screen()),
          ]),
        ),
      );
}
