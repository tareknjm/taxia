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
  String _date(DateTime d) => context.t('${_two(d.day)}/${_two(d.month)} à ${_two(d.hour)}h${_two(d.minute)}', '${_two(d.day)}/${_two(d.month)} ${_two(d.hour)}:${_two(d.minute)}');

  Widget _trip(Booking b) => ListTile(
        minVerticalPadding: 12,
        title: Text(b.direction, style: Theme.of(context).textTheme.titleMedium),
        subtitle: Text('${_date(b.createdAt)} · ${context.passengers(b.partySize)} · ${context.stateOf(b)}\n'
            '${b.reference} · ${b.driverName}'),
        isThreeLine: true,
        trailing: PopupMenuButton<String>(
          tooltip: context.t('Actions sur ce trajet', 'إجراءات الرحلة'),
          onSelected: (action) async {
            if (action == 'review') {
              if (await showReviewDialog(context, widget.api, b.id)) await _load();
              return;
            }
            final report = await showReportDialog(context, widget.api, b.id);
            if (report == null || !mounted) return;
            ScaffoldMessenger.of(context)
                .showSnackBar(SnackBar(content: Text(context.t('Signalement ${report.reference} enregistré.', 'تم تسجيل البلاغ ${report.reference}.'))));
            await _load();
          },
          itemBuilder: (_) => [
            if (b.state == 'dropped' && !b.reviewed) PopupMenuItem(value: 'review', child: Text(context.t('Noter le trajet', 'قيّم الرحلة'))),
            PopupMenuItem(value: 'report', child: Text(context.t('Signaler un problème', 'الإبلاغ عن مشكلة'))),
          ],
        ),
      );

  Widget _report(Report r) => ListTile(
        minVerticalPadding: 12,
        title: Text(r.reason, style: Theme.of(context).textTheme.titleMedium),
        subtitle: Text('${r.reference} · ${context.t('trajet', 'رحلة')} ${r.bookingReference}\n${switch (r.state) {
          'open' => context.t('Reçu, en attente de traitement', 'تم الاستلام، في انتظار المعالجة'),
          'in_review' => context.t('En cours de traitement', 'قيد المعالجة'),
          _ => context.t('Décision : ${r.decision}', 'القرار: ${r.decision}'),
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
              OutcomeView(icon: Icons.wifi_off_rounded, tone: BlasaTone.warning, title: context.t('Connexion perdue', 'فُقد الاتصال'), message: context.error(_error!)),
              BlasaButton(context.t('Réessayer', 'إعادة المحاولة'), onPressed: _load),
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
          title: Text(context.t('Mes trajets', 'رحلاتي')),
          bottom: TabBar(tabs: [Tab(text: context.t('Trajets', 'الرحلات')), Tab(text: context.t('Signalements', 'البلاغات'))]),
        ),
        body: TabBarView(children: [
          body(() => [
                if (_trips!.isEmpty)
                  Padding(padding: empty, child: Text(context.t('Tes trajets apparaîtront ici.', 'ستظهر رحلاتك هنا.'))),
                for (final b in _trips!) _trip(b),
                if (_next != null)
                  Padding(padding: empty, child: ActionButton(context.t('Voir plus', 'عرض المزيد'), kind: BlasaButtonKind.secondary, onPressed: _more)),
              ]),
          body(() => [
                if (_reports.isEmpty)
                  Padding(
                      padding: empty,
                      child: Text(context.t('Aucun signalement. Pour en faire un, ouvre le menu d’un trajet.', 'لا توجد بلاغات. لإنشاء بلاغ، افتح قائمة الرحلة.'))),
                for (final r in _reports) _report(r),
              ]),
        ]),
      ),
    );
  }
}
