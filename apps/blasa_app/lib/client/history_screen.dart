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

  static BlasaTone _tone(String state) => switch (state) {
        'dropped' => BlasaTone.success,
        'refused' || 'expired' || 'cancelled' || 'no_show' => BlasaTone.warning,
        _ => BlasaTone.info,
      };

  Future<void> _review(Booking b) async {
    if (await showReviewDialog(context, widget.api, b.id)) await _load();
  }

  Future<void> _reportTrip(Booking b) async {
    final report = await showReportDialog(context, widget.api, b.id);
    if (report == null || !mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(context.t('Signalement ${report.reference} enregistré.', 'تم تسجيل البلاغ ${report.reference}.'))));
    await _load();
  }

  Widget _trip(Booking b) {
    final text = Theme.of(context).textTheme;
    final direction = b.directionFor(context.ar);
    final parts = direction.split(RegExp(r'\s*[→←]\s*'));
    return SurfaceCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [
        Row(spacing: 8, children: [
          Expanded(child: Text(_date(b.createdAt), style: text.bodyMedium?.copyWith(color: context.colors.muted))),
          StateChip(context.stateOf(b), tone: _tone(b.state)),
        ]),
        if (parts.length == 2)
          TripRoute(from: parts[0].trim(), to: parts[1].trim())
        else
          Text(direction, style: text.titleMedium),
        Text('${context.passengers(b.partySize)} · ${b.driverName} · ${b.reference}', style: text.bodySmall),
        Row(spacing: 8, children: [
          if (b.state == 'dropped' && !b.reviewed)
            Expanded(child: BlasaButton(context.t('Noter', 'قيّم'), kind: BlasaButtonKind.secondary, icon: Icons.star_outline_rounded, onPressed: () => _review(b))),
          Expanded(child: BlasaButton(context.t('Signaler', 'إبلاغ'), kind: BlasaButtonKind.ghost, icon: Icons.flag_outlined, onPressed: () => _reportTrip(b))),
        ]),
      ]),
    );
  }

  Widget _report(Report r) {
    final text = Theme.of(context).textTheme;
    final (label, tone) = switch (r.state) {
      'open' => (context.t('Reçu', 'تم الاستلام'), BlasaTone.info),
      'in_review' => (context.t('En traitement', 'قيد المعالجة'), BlasaTone.warning),
      _ => (context.t('Traité', 'تمت المعالجة'), BlasaTone.success),
    };
    return SurfaceCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 8, children: [
        Row(spacing: 8, children: [
          Expanded(child: Text(r.reference, style: text.bodyMedium?.copyWith(color: context.colors.muted))),
          StateChip(label, tone: tone),
        ]),
        Text(r.reason, style: text.titleMedium),
        Text('${context.t('Trajet', 'الرحلة')} ${r.bookingReference}', style: text.bodySmall),
        if (r.decision != null) Text(context.t('Décision : ${r.decision}', 'القرار: ${r.decision}'), style: text.bodyMedium),
      ]),
    );
  }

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
      return RefreshIndicator(
        onRefresh: _load,
        child: ListView(padding: const EdgeInsets.fromLTRB(blasaEdge, 12, blasaEdge, 24), children: [
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: children()),
        ]),
      );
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
                  Padding(
                    padding: empty,
                    child: EmptyState(
                      icon: Icons.route_rounded,
                      title: context.t('Pas encore de trajet', 'لا توجد رحلات بعد'),
                      message: context.t('Tes trajets apparaîtront ici.', 'ستظهر رحلاتك هنا.'),
                    ),
                  ),
                for (final b in _trips!) _trip(b),
                if (_next != null)
                  Padding(padding: empty, child: ActionButton(context.t('Voir plus', 'عرض المزيد'), kind: BlasaButtonKind.secondary, onPressed: _more)),
              ]),
          body(() => [
                if (_reports.isEmpty)
                  Padding(
                    padding: empty,
                    child: EmptyState(
                      icon: Icons.flag_outlined,
                      title: context.t('Aucun signalement', 'لا توجد بلاغات'),
                      message: context.t('Un souci sur un trajet ? Touche « Signaler » sur sa carte.', 'مشكلة في رحلة؟ المس « إبلاغ » على بطاقتها.'),
                    ),
                  ),
                for (final r in _reports) _report(r),
              ]),
        ]),
      ),
    );
  }
}
