import 'package:flutter/material.dart';
import 'package:taxi_core/taxi_core.dart';

import 'feedback.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key, required this.api});
  final TaxiApi api;

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  List<Booking>? _trips;
  List<Report> _reports = [];
  String? _next;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final (trips, next) = await widget.api.history();
      final reports = await widget.api.reports();
      if (!mounted) return;
      setState(() {
        _trips = trips;
        _next = next;
        _reports = reports;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _more() async {
    final (trips, next) = await widget.api.history(before: _next);
    if (!mounted) return;
    setState(() {
      _trips = [...?_trips, ...trips];
      _next = next;
    });
  }

  static String _two(int n) => n.toString().padLeft(2, '0');
  static String _date(DateTime d) => '${_two(d.day)}/${_two(d.month)} à ${_two(d.hour)}h${_two(d.minute)}';

  Widget _trip(Booking b) => ListTile(
        minVerticalPadding: 12,
        title: Text(b.direction, style: Theme.of(context).textTheme.titleMedium),
        subtitle: Text('${_date(b.createdAt)} · ${passengersText(b.partySize)} · ${bookingStateText(b)}\n'
            '${b.reference} · ${b.driverName}'),
        isThreeLine: true,
        trailing: PopupMenuButton<String>(
          tooltip: 'Actions sur ce trajet',
          onSelected: (action) async {
            if (action == 'review') {
              if (await showReviewDialog(context, widget.api, b.id)) await _load();
              return;
            }
            final report = await showReportDialog(context, widget.api, b.id);
            if (report == null || !mounted) return;
            ScaffoldMessenger.of(context)
                .showSnackBar(SnackBar(content: Text('Signalement ${report.reference} enregistré.')));
            await _load();
          },
          itemBuilder: (_) => [
            if (b.state == 'dropped' && !b.reviewed) const PopupMenuItem(value: 'review', child: Text('Noter le trajet')),
            const PopupMenuItem(value: 'report', child: Text('Signaler un problème')),
          ],
        ),
      );

  Widget _report(Report r) => ListTile(
        minVerticalPadding: 12,
        title: Text(r.reason, style: Theme.of(context).textTheme.titleMedium),
        subtitle: Text('${r.reference} · trajet ${r.bookingReference}\n${switch (r.state) {
          'open' => 'Reçu, en attente de traitement',
          'in_review' => 'En cours de traitement',
          _ => 'Décision : ${r.decision}',
        }}'),
        isThreeLine: true,
      );

  @override
  Widget build(BuildContext context) {
    Widget body(List<Widget> Function() children) {
      if (_error != null) {
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(blasaEdge),
            child: Column(mainAxisSize: MainAxisSize.min, spacing: 20, children: [
              OutcomeView(icon: Icons.wifi_off_rounded, tone: BlasaTone.warning, title: 'Connexion perdue', message: errorText(_error!)),
              BlasaButton('Réessayer', onPressed: _load),
            ]),
          ),
        );
      }
      if (_trips == null) return const Center(child: CircularProgressIndicator());
      return RefreshIndicator(onRefresh: _load, child: ListView(children: children()));
    }

    const empty = EdgeInsets.all(24);
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Mes trajets'),
          bottom: const TabBar(tabs: [Tab(text: 'Trajets'), Tab(text: 'Signalements')]),
        ),
        body: TabBarView(children: [
          body(() => [
                if (_trips!.isEmpty)
                  const Padding(padding: empty, child: Text('Tes trajets apparaîtront ici.')),
                for (final b in _trips!) _trip(b),
                if (_next != null)
                  Padding(padding: empty, child: ActionButton('Voir plus', kind: BlasaButtonKind.secondary, onPressed: _more)),
              ]),
          body(() => [
                if (_reports.isEmpty)
                  const Padding(
                      padding: empty,
                      child: Text('Aucun signalement. Pour en faire un, ouvre le menu d’un trajet.')),
                for (final r in _reports) _report(r),
              ]),
        ]),
      ),
    );
  }
}
