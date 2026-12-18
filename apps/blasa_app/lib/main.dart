import 'package:flutter/material.dart';
import 'package:taxi_core/taxi_core.dart';

import 'client/home_screen.dart';
import 'driver/driver_app.dart';

void main() => runApp(BlasaApp(session: Session(TaxiApi())));

/// Une seule application : le compte décide de l'espace. Passager → réserver ; chauffeur → conduire.
class BlasaApp extends StatelessWidget {
  const BlasaApp({super.key, required this.session});
  final Session session;

  @override
  Widget build(BuildContext context) => TaxiApp(
        title: 'Blasa',
        home: AppGate(
          session: session,
          title: 'Blasa',
          home: (_) => switch (session.user!.role) {
            'driver' => DriverHome(session: session),
            'client' => HomeScreen(session: session),
            _ => _BackOfficeOnly(session: session),
          },
        ),
      );
}

/// Les comptes d'administration et de support travaillent dans le back-office, pas sur mobile.
class _BackOfficeOnly extends StatelessWidget {
  const _BackOfficeOnly({required this.session});
  final Session session;

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(blasaEdge),
            child: Column(mainAxisSize: MainAxisSize.min, spacing: 20, children: [
              OutcomeView(
                icon: Icons.desktop_windows_outlined,
                tone: BlasaTone.warning,
                title: context.t('Compte d’administration', 'حساب إدارة'),
                message: context.t('Ce compte se gère depuis l’espace web d’administration.', 'يُدار هذا الحساب من فضاء الإدارة على الويب.'),
              ),
              ActionButton(context.t('Se déconnecter', 'تسجيل الخروج'), onPressed: session.logout),
            ]),
          ),
        ),
      );
}
