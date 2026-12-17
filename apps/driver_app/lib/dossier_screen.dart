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
        validator: (v) => (v ?? '').trim().length < min ? context.t('$min caractères au minimum', '$min أحرف على الأقل') : null,
      );

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final dossier = widget.driver.dossier;
    if (dossier?.state == 'submitted') {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(blasaEdge + 4),
          child: Column(mainAxisSize: MainAxisSize.min, spacing: 24, children: [
            OutcomeView(
                icon: Icons.hourglass_top_rounded,
                title: context.t('On vérifie tes documents', 'نراجع وثائقك'),
                message: context.t('Tu pourras rouler dès qu’un administrateur aura approuvé ton dossier.', 'ستتمكن من العمل فور موافقة المسؤول على ملفك.')),
            ActionButton(context.t('Vérifier la décision', 'تحقق من القرار'), onPressed: widget.driver.reloadDossier),
          ]),
        ),
      );
    }
    return Form(
      key: _form,
      child: ListView(padding: const EdgeInsets.all(blasaEdge), children: [
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 16, children: [
          Text(context.t('Ton dossier', 'ملفك'), style: text.displayMedium),
          if (dossier?.state == 'rejected')
            StatusBanner(context.t('Dossier refusé : ${dossier!.reason}. Corrige-le, puis renvoie-le.', 'رُفض الملف: ${dossier.reason}. صحّحه ثم أعد إرساله.'), tone: BlasaTone.danger, icon: Icons.error_outline_rounded),
          _field(_license, context.t('Numéro d’agrément', 'رقم الرخصة')),
          _field(_plate, context.t('Immatriculation', 'رقم اللوحة')),
          _field(_model, context.t('Modèle du véhicule', 'طراز السيارة'), min: 2),
          SeatPicker(label: context.t('Places passagers', 'مقاعد الركاب'), value: _seats, onChanged: (v) => setState(() => _seats = v)),
          SectionLabel(context.t('Pièces', 'الوثائق')),
          Text(context.t('Indique la référence de chaque pièce. L’envoi de photos arrivera plus tard.', 'أدخل مرجع كل وثيقة. إرسال الصور سيأتي لاحقًا.'), style: text.bodyMedium),
          for (final type in dossierDocuments.keys)
            TextField(controller: _documents[type], decoration: InputDecoration(labelText: context.ar ? dossierDocumentsAr[type] : dossierDocuments[type])),
          ActionButton(context.t('Envoyer le dossier', 'إرسال الملف'), onPressed: _submit),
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
        SegmentChoice(
          labels: [for (var n = 1; n <= max; n++) '$n'],
          selected: value - 1,
          onChanged: (i) => onChanged(i + 1),
        ),
      ]);
}

/// Ligne à choisir : la sélection est un fond foncé, jamais le safran.
class ChoiceRow extends StatelessWidget {
  const ChoiceRow({super.key, required this.title, required this.subtitle, required this.selected, required this.onTap});
  final String title, subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final text = Theme.of(context).textTheme;
    final fg = selected ? c.background : c.text;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? c.text : c.surface,
        borderRadius: BorderRadius.circular(BlasaRadii.xl),
        child: InkWell(
          borderRadius: BorderRadius.circular(BlasaRadii.xl),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 64),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(spacing: 12, children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(title, style: text.titleMedium?.copyWith(color: fg)),
                    Text(subtitle, style: text.bodySmall?.copyWith(color: selected ? fg.withValues(alpha: 0.75) : c.muted)),
                  ]),
                ),
                Icon(selected ? Icons.check_circle_rounded : Icons.circle_outlined, color: fg),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
