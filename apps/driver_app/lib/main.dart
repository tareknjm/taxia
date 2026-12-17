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
  Widget build(BuildContext context) => TaxiApp(
        title: 'Blasa Chauffeur',
        home: AppGate(
          session: session,
          title: 'Blasa Chauffeur',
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
        child: Padding(
          padding: const EdgeInsets.all(blasaEdge),
          child: Column(mainAxisSize: MainAxisSize.min, spacing: 20, children: [
            OutcomeView(icon: Icons.wifi_off_rounded, tone: BlasaTone.warning, title: context.t('Connexion perdue', 'فُقد الاتصال'), message: context.error(_driver.loadError!)),
            ActionButton(context.t('Réessayer', 'إعادة المحاولة'), onPressed: _driver.reload),
          ]),
        ),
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
                    tooltip: context.t('Se déconnecter', 'تسجيل الخروج'), icon: context.directional(Icons.logout), onPressed: widget.session.logout),
            ],
          ),
          body: Column(children: [
            if (!_driver.online) NoticeBar(context.t('Hors ligne. Tu restes en ligne, on se reconnecte…', 'لا يوجد اتصال. تبقى متصلًا ونعيد الاتصال…')),
            if (widget.session.user!.suspended) NoticeBar(context.error(ApiException(403, 'account_suspended')), tone: BlasaTone.danger, icon: Icons.block_rounded),
            Expanded(child: _screen()),
          ]),
        ),
      );
}
