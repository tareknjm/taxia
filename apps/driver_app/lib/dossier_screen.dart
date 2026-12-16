import 'package:flutter/material.dart';
import 'package:taxi_core/taxi_core.dart';

import 'driver_controller.dart';

class DossierScreen extends StatefulWidget {
  const DossierScreen({super.key, required this.driver});
  final DriverController driver;

  @override
  State<DossierScreen> createState() => _DossierScreenState();
}

class _DossierScreenState extends State<DossierScreen> {
  final _form = GlobalKey<FormState>();
  late final Dossier? _saved = widget.driver.dossier;
  late final _license = TextEditingController(text: _saved?.licenseNumber);
  late final _plate = TextEditingController(text: _saved?.plate);
  late final _model = TextEditingController(text: _saved?.model);
  late final _documents = {
    for (final type in dossierDocuments.keys) type: TextEditingController(text: _saved?.documents[type]),
  };
  late int _seats = _saved?.maxSeats ?? 6;

  @override
  void dispose() {
    for (final c in [_license, _plate, _model, ..._documents.values]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    await widget.driver.saveDossier({
      'licenseNumber': _license.text,
      'vehicle': {'plate': _plate.text, 'model': _model.text, 'maxSeats': _seats},
      'documents': [
        for (final MapEntry(key: type, value: field) in _documents.entries)
          if (field.text.trim().isNotEmpty) {'type': type, 'ref': field.text.trim()},
      ],
    });
  }

  Widget _field(TextEditingController c, String label, {int min = 3}) => TextFormField(
        controller: c,
        decoration: InputDecoration(labelText: label),
        validator: (v) => (v ?? '').trim().length < min ? '$min caractères au minimum' : null,
      );

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final dossier = widget.driver.dossier;
    if (dossier?.state == 'submitted') {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, spacing: 16, children: [
            Text('Dossier en cours d’examen', style: text.headlineSmall, textAlign: TextAlign.center),
            const Text('Vous pourrez partir dès qu’un administrateur l’aura approuvé.', textAlign: TextAlign.center),
            ActionButton('Vérifier la décision', onPressed: widget.driver.reloadDossier),
          ]),
        ),
      );
    }
    return Form(
      key: _form,
      child: ListView(padding: const EdgeInsets.all(24), children: [
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 16, children: [
          Text('Votre dossier', style: text.headlineSmall),
          if (dossier?.state == 'rejected')
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                  border: Border.all(color: TaxiColors.red, width: 2), borderRadius: BorderRadius.circular(10)),
              child: Text('Dossier refusé : ${dossier!.reason}\nCorrigez-le, puis envoyez-le de nouveau.'),
            ),
          _field(_license, 'Numéro d’agrément'),
          _field(_plate, 'Immatriculation'),
          _field(_model, 'Modèle du véhicule', min: 2),
          SeatPicker(label: 'Places passagers', value: _seats, onChanged: (v) => setState(() => _seats = v)),
          Text('Pièces', style: text.titleMedium),
          const Text('Indiquez la référence de chaque pièce. L’envoi de photos arrivera plus tard.'),
          for (final MapEntry(key: type, value: label) in dossierDocuments.entries)
            TextField(controller: _documents[type], decoration: InputDecoration(labelText: label)),
          ActionButton('Envoyer le dossier', onPressed: _submit),
        ]),
      ]),
    );
  }
}

/// Choix de 1 à [max] en un seul geste, avec de grandes cibles.
class SeatPicker extends StatelessWidget {
  const SeatPicker({super.key, required this.label, required this.value, required this.onChanged, this.max = 6});
  final String label;
  final int value, max;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 8, children: [
        Text(label, style: Theme.of(context).textTheme.titleMedium),
        Row(spacing: 8, children: [
          for (var n = 1; n <= max; n++)
            Expanded(
              child: Semantics(
                selected: n == value,
                child: FilledButton(
                  onPressed: () => onChanged(n),
                  style: FilledButton.styleFrom(
                    padding: EdgeInsets.zero,
                    minimumSize: const Size(40, 56),
                    textStyle: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
                    backgroundColor: n == value ? TaxiColors.blue : const Color(0xFFE7EDF4),
                    foregroundColor: n == value ? Colors.white : TaxiColors.ink,
                  ),
                  child: Text('$n'),
                ),
              ),
            ),
        ]),
      ]);
}
