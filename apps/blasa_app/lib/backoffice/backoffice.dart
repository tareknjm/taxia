import 'package:flutter/material.dart';
import 'package:taxi_core/taxi_core.dart';

import 'dossiers_page.dart';
import 'lines_page.dart';
import 'reports_page.dart';
import 'stats_page.dart';

/// Back-office web : même application, même adresse, mais en pleine largeur et selon le rôle du compte.
/// Administration : dossiers, lignes, demande, prévision. Support : signalements.
class BackOffice extends StatefulWidget {
  const BackOffice({super.key, required this.session});
  final Session session;

  @override
  State<BackOffice> createState() => _BackOfficeState();
}

typedef _Destination = ({IconData icon, IconData selectedIcon, String fr, String ar, Widget Function() page});

class _BackOfficeState extends State<BackOffice> {
  var _index = 0;

  List<_Destination> get _destinations {
    final api = widget.session.api;
    final user = widget.session.user!;
    return switch (user.role) {
      'support' => [
        (icon: Icons.flag_outlined, selectedIcon: Icons.flag_rounded, fr: 'Signalements', ar: 'البلاغات', page: () => ReportsPage(api: api, me: user.id)),
      ],
      _ => [
        (icon: Icons.badge_outlined, selectedIcon: Icons.badge_rounded, fr: 'Dossiers', ar: 'الملفات', page: () => DossiersPage(api: api)),
        (icon: Icons.route_outlined, selectedIcon: Icons.route_rounded, fr: 'Lignes', ar: 'الخطوط', page: () => LinesPage(api: api)),
        (icon: Icons.bar_chart_outlined, selectedIcon: Icons.bar_chart_rounded, fr: 'Demande', ar: 'الطلب', page: () => StatsPage(api: api)),
        (icon: Icons.insights_outlined, selectedIcon: Icons.insights_rounded, fr: 'Prévision', ar: 'التوقع', page: () => ForecastPage(api: api)),
      ],
    };
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final text = Theme.of(context).textTheme;
    final user = widget.session.user!;
    final destinations = _destinations;
    final index = _index.clamp(0, destinations.length - 1);
    // Messages flottants et centrés, erreurs comprises : ils ne cachent ni le menu ni les barres d'actions.
    final theme = Theme.of(context);
    return Theme(
      data: theme.copyWith(snackBarTheme: theme.snackBarTheme.copyWith(behavior: SnackBarBehavior.floating, width: 420)),
      child: Scaffold(
        body: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            NavigationRail(
              selectedIndex: index,
              onDestinationSelected: (i) => setState(() => _index = i),
              labelType: NavigationRailLabelType.all,
              backgroundColor: c.surface,
              indicatorColor: c.accentSoft,
              leading: Padding(
                padding: const EdgeInsets.symmetric(vertical: BlasaSpace.l),
                child: Column(
                  spacing: BlasaSpace.xs,
                  children: [
                    const BlasaMark(height: 34),
                    Text('Blasa', style: text.titleMedium),
                    Text(user.role == 'support' ? context.t('Support', 'الدعم') : context.t('Admin', 'الإدارة'), style: text.bodySmall),
                  ],
                ),
              ),
              trailing: Expanded(
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: BlasaSpace.l),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      spacing: BlasaSpace.xs,
                      children: [
                        Tooltip(message: user.email, child: Avatar(user.name.isEmpty ? '?' : user.name[0].toUpperCase(), size: 40)),
                        BlasaIconButton(icon: Icons.logout_rounded, tooltip: context.t('Se déconnecter', 'تسجيل الخروج'), onPressed: widget.session.logout),
                      ],
                    ),
                  ),
                ),
              ),
              destinations: [
                for (final d in destinations)
                  NavigationRailDestination(icon: Icon(d.icon), selectedIcon: Icon(d.selectedIcon), label: Text(context.t(d.fr, d.ar))),
              ],
            ),
            VerticalDivider(width: 1, color: c.border),
            // Une page par rubrique ; la clé la recrée (et la recharge) quand on change de rubrique.
            Expanded(
              child: KeyedSubtree(key: ValueKey(index), child: destinations[index].page()),
            ),
          ],
        ),
      ),
    );
  }
}
