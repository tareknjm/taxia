import 'package:flutter/material.dart';
import 'package:taxi_core/taxi_core.dart';

/// Renvoie `true` si l'avis a été enregistré.
Future<bool> showReviewDialog(BuildContext context, TaxiApi api, String bookingId) async =>
    await showDialog<bool>(context: context, builder: (_) => _ReviewDialog(api: api, bookingId: bookingId)) ?? false;

class _ReviewDialog extends StatefulWidget {
  const _ReviewDialog({required this.api, required this.bookingId});
  final TaxiApi api;
  final String bookingId;

  @override
  State<_ReviewDialog> createState() => _ReviewDialogState();
}

class _ReviewDialogState extends State<_ReviewDialog> {
  final _comment = TextEditingController();
  int _rating = 0;

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Ton avis'),
        content: Column(mainAxisSize: MainAxisSize.min, spacing: 12, children: [
          RatingStars(value: _rating, onChanged: (n) => setState(() => _rating = n), starLabel: (n) => '$n sur 5'),
          TextField(
              controller: _comment,
              maxLength: 500,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Un commentaire ? (facultatif)')),
        ]),
        actionsOverflowDirection: VerticalDirection.down,
        actions: [
          ActionButton('Envoyer la note',
              onPressed: _rating == 0
                  ? null
                  : () async {
                      await widget.api.review(widget.bookingId, _rating, _comment.text);
                      if (context.mounted) Navigator.pop(context, true);
                    }),
          BlasaButton('Fermer', kind: BlasaButtonKind.ghost, onPressed: () => Navigator.pop(context)),
        ],
      );
}

/// Renvoie le signalement créé, avec sa référence de suivi.
Future<Report?> showReportDialog(BuildContext context, TaxiApi api, String bookingId) =>
    showDialog<Report>(context: context, builder: (_) => _ReportDialog(api: api, bookingId: bookingId));

class _ReportDialog extends StatefulWidget {
  const _ReportDialog({required this.api, required this.bookingId});
  final TaxiApi api;
  final String bookingId;

  @override
  State<_ReportDialog> createState() => _ReportDialogState();
}

class _ReportDialogState extends State<_ReportDialog> {
  final _reason = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Signaler un problème'),
        content: TextField(
          controller: _reason,
          autofocus: true,
          maxLength: 1000,
          maxLines: 4,
          decoration: const InputDecoration(labelText: 'Que s’est-il passé ?'),
          onChanged: (_) => setState(() {}),
        ),
        actionsOverflowDirection: VerticalDirection.down,
        actions: [
          ActionButton('Envoyer',
              onPressed: _reason.text.trim().length < 5
                  ? null
                  : () async {
                      final report = await widget.api.report(widget.bookingId, _reason.text.trim());
                      if (context.mounted) Navigator.pop(context, report);
                    }),
          BlasaButton('Fermer', kind: BlasaButtonKind.ghost, onPressed: () => Navigator.pop(context)),
        ],
      );
}
