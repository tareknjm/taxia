import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:taxi_core/taxi_core.dart';

import 'widgets.dart';

/// BF2 : lignes d'une ville. Une nouvelle version reste en brouillon jusqu'à sa publication,
/// qui remplace la version publiée de la même ligne dans le même sens.
class LinesPage extends StatefulWidget {
  const LinesPage({super.key, required this.api});
  final TaxiApi api;

  @override
  State<LinesPage> createState() => _LinesPageState();
}

class _LinesPageState extends State<LinesPage> {
  late Future<List<City>> _cities = widget.api.cities();
  City? _city;
  Future<List<AdminLine>>? _lines;
  String? _selected;

  void _loadLines() => setState(() {
    _lines = widget.api.adminLines(_city!.id);
  });

  void _choose(City city) {
    _city = city;
    _selected = null;
    _loadLines();
  }

  Future<void> _publish(AdminLine l) async {
    final ok = await confirmAction(
      context,
      title: context.t('Publier ${l.line.direction} (v${l.version}) ?', 'نشر ${l.line.direction} (ن${l.version})؟'),
      message: context.t(
        'Elle remplace la version publiée de cette ligne dans ce sens. Les courses déjà ouvertes gardent leur tracé.',
        'تحل محل النسخة المنشورة لهذا الخط في هذا الاتجاه. الرحلات المفتوحة تحتفظ بمسارها.',
      ),
      confirm: context.t('Publier', 'نشر'),
    );
    if (!ok || !mounted) return;
    if (await attempt(context, () => widget.api.publishLine(l.line.id)) && mounted) {
      done(context, context.t('Ligne publiée.', 'نُشر الخط.'));
      _loadLines();
    }
  }

  Future<void> _reverse(AdminLine l) async {
    final result = await showDialog<(String, String)>(
      context: context,
      builder: (_) => _ReverseDialog(line: l.line),
    );
    if (result == null || !mounted) return;
    AdminLine? created;
    if (await attempt(context, () async => created = await widget.api.reverseLine(l.line.id, result.$1, result.$2)) && mounted) {
      done(context, context.t('Sens inverse créé en brouillon.', 'أُنشئ الاتجاه المعاكس كمسودة.'));
      _selected = created?.line.id;
      _loadLines();
    }
  }

  Future<void> _create() async {
    final created = await Navigator.push<AdminLine>(
      context,
      MaterialPageRoute(
        builder: (_) => LineEditor(api: widget.api, city: _city!, background: _knownLines),
      ),
    );
    if (created == null || !mounted) return;
    done(context, context.t('Ligne enregistrée en brouillon.', 'حُفظ الخط كمسودة.'));
    _selected = created.line.id;
    _loadLines();
  }

  List<TaxiLine> _knownLines = const [];

  @override
  Widget build(BuildContext context) => FutureBuilder<List<City>>(
    future: _cities,
    builder: (context, snap) {
      if (snap.hasError) {
        return Center(
          child: StatusBanner(
            context.error(snap.error!),
            tone: BlasaTone.warning,
            actionLabel: context.t('Réessayer', 'إعادة المحاولة'),
            onAction: () => setState(() {
              _cities = widget.api.cities();
            }),
          ),
        );
      }
      final cities = snap.data;
      if (cities == null) return const Center(child: CircularProgressIndicator());
      if (cities.isEmpty) {
        return Center(
          child: EmptyState(icon: Icons.location_city_outlined, title: context.t('Aucune ville', 'لا توجد مدينة')),
        );
      }
      if (_city == null) {
        _city = cities.first;
        _lines = widget.api.adminLines(_city!.id);
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PageHeader(
            context.t('Lignes', 'الخطوط'),
            subtitle: context.t(
              'Chaque sens est une ligne. Une modification crée une nouvelle version en brouillon.',
              'كل اتجاه خط مستقل. أي تعديل ينشئ نسخة جديدة كمسودة.',
            ),
            actions: [
              if (cities.length > 1)
                DropdownButton<City>(
                  value: _city,
                  items: [for (final c in cities) DropdownMenuItem(value: c, child: Text(c.name))],
                  onChanged: (c) => c == null ? null : _choose(c),
                ),
              BlasaIconButton(icon: Icons.refresh_rounded, tooltip: context.t('Actualiser', 'تحديث'), onPressed: _loadLines),
              BlasaButton(context.t('Nouvelle ligne', 'خط جديد'), expand: false, icon: Icons.add_road_rounded, onPressed: _create),
            ],
          ),
          Divider(height: 1, color: context.colors.border),
          Expanded(
            child: AsyncView<List<AdminLine>>(
              future: _lines,
              onRetry: _loadLines,
              builder: (context, lines) {
                _knownLines = [
                  for (final l in lines)
                    if (l.published) l.line,
                ];
                final current = lines.where((l) => l.line.id == _selected).firstOrNull;
                return MasterDetail(
                  emptyDetail: context.t('Choisis une ligne pour la voir sur la carte.', 'اختر خطًا لعرضه على الخريطة.'),
                  list: lines.isEmpty
                      ? Center(
                          child: EmptyState(icon: Icons.route_outlined, title: context.t('Aucune ligne', 'لا توجد خطوط')),
                        )
                      : ListView(
                          padding: const EdgeInsets.all(BlasaSpace.l),
                          children: [
                            for (final l in lines)
                              SelectRow(
                                title: l.line.direction,
                                subtitle: l.line.label,
                                meta:
                                    'v${l.version} · ${(l.lengthM / 1000).toStringAsFixed(1)} km · '
                                    '${context.t('${l.line.stops.length} arrêts', '${l.line.stops.length} محطات')}',
                                chip: StateChip(
                                  l.published ? context.t('Publiée', 'منشور') : context.t('Brouillon', 'مسودة'),
                                  tone: l.published ? BlasaTone.success : BlasaTone.neutral,
                                ),
                                selected: l.line.id == _selected,
                                onTap: () => setState(() => _selected = l.line.id),
                              ),
                          ],
                        ),
                  detail: current == null ? null : _LineDetail(line: current, onPublish: _publish, onReverse: _reverse),
                );
              },
            ),
          ),
        ],
      );
    },
  );
}

class _LineDetail extends StatelessWidget {
  const _LineDetail({required this.line, required this.onPublish, required this.onReverse});
  final AdminLine line;
  final Future<void> Function(AdminLine) onPublish, onReverse;

  @override
  Widget build(BuildContext context) {
    final l = line.line;
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.all(BlasaSpace.l),
          child: Row(
            spacing: BlasaSpace.m,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l.direction, style: text.titleLarge),
                    if (l.directionAr != null) Text(l.directionAr!, style: text.bodyMedium, textDirection: TextDirection.rtl),
                  ],
                ),
              ),
              BlasaButton(
                context.t('Créer le sens inverse', 'إنشاء الاتجاه المعاكس'),
                kind: BlasaButtonKind.secondary,
                expand: false,
                icon: Icons.swap_vert_rounded,
                onPressed: () => onReverse(line),
              ),
              if (!line.published) BlasaButton(context.t('Publier', 'نشر'), expand: false, icon: Icons.publish_rounded, onPressed: () => onPublish(line)),
            ],
          ),
        ),
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: TaxiMap(key: ValueKey(l.id), lines: [l], markers: const []),
              ),
              SizedBox(
                width: 280,
                child: ListView(
                  padding: const EdgeInsets.all(BlasaSpace.l),
                  children: [
                    SectionLabel(context.t('Arrêts, dans le sens de circulation', 'المحطات حسب اتجاه السير')),
                    const SizedBox(height: BlasaSpace.s),
                    for (final (i, s) in l.stops.indexed)
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: CircleAvatar(radius: 14, child: Text('${i + 1}', style: text.labelMedium)),
                        title: Text(s.name),
                        subtitle: s.nameAr == null ? null : Text(s.nameAr!, textDirection: TextDirection.rtl),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ReverseDialog extends StatefulWidget {
  const _ReverseDialog({required this.line});
  final TaxiLine line;

  @override
  State<_ReverseDialog> createState() => _ReverseDialogState();
}

class _ReverseDialogState extends State<_ReverseDialog> {
  final _form = GlobalKey<FormState>();

  // Propose le sens retourné : « A → B » devient « B → A ».
  late final _fr = TextEditingController(text: _flip(widget.line.direction, '→'));
  late final _ar = TextEditingController(text: widget.line.directionAr == null ? '' : _flip(widget.line.directionAr!, '←'));

  static String _flip(String s, String arrow) {
    final parts = s.split(RegExp(r'\s*[→←]\s*'));
    return parts.length == 2 ? '${parts[1]} $arrow ${parts[0]}' : s;
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(context.t('Créer le sens inverse', 'إنشاء الاتجاه المعاكس')),
    content: SizedBox(
      width: 460,
      child: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: BlasaSpace.m,
          children: [
            Text(
              context.t(
                'Même tracé et mêmes arrêts, parcourus dans l’autre sens. La ligne est créée en brouillon.',
                'نفس المسار ونفس المحطات في الاتجاه الآخر. يُنشأ الخط كمسودة.',
              ),
            ),
            BlasaField(
              label: context.t('Sens (français)', 'الاتجاه (بالفرنسية)'),
              controller: _fr,
              validator: (v) => (v ?? '').trim().length < 3 ? context.t('Au moins 3 caractères.', 'على الأقل 3 أحرف.') : null,
            ),
            BlasaField(label: context.t('Sens (arabe, facultatif)', 'الاتجاه (بالعربية، اختياري)'), controller: _ar),
          ],
        ),
      ),
    ),
    actions: [
      BlasaButton(context.t('Annuler', 'إلغاء'), kind: BlasaButtonKind.ghost, expand: false, onPressed: () => Navigator.pop(context)),
      BlasaButton(
        context.t('Créer', 'إنشاء'),
        expand: false,
        onPressed: () {
          if (_form.currentState!.validate()) Navigator.pop(context, (_fr.text.trim(), _ar.text.trim()));
        },
      ),
    ],
  );
}

/// Tracé d'une nouvelle ligne : chaque clic sur la carte ajoute un point, dans le sens de circulation ;
/// les points choisis comme arrêts reçoivent un nom. Les arrêts sont sur le tracé, donc dans l'ordre.
class LineEditor extends StatefulWidget {
  const LineEditor({super.key, required this.api, required this.city, this.background = const []});
  final TaxiApi api;
  final City city;

  /// Lignes déjà publiées, en gris, pour se repérer.
  final List<TaxiLine> background;

  @override
  State<LineEditor> createState() => _LineEditorState();
}

class _LineEditorState extends State<LineEditor> {
  final _draft = LineDraft();
  final _form = GlobalKey<FormState>();
  final _label = TextEditingController(), _labelAr = TextEditingController();
  final _direction = TextEditingController(), _directionAr = TextEditingController();
  final _stopNames = <int, (TextEditingController, TextEditingController)>{};
  bool _saving = false;

  void _add(LatLng at) => setState(() => _draft.path.add(at));

  void _undo() => setState(() {
    if (_draft.path.isEmpty) return;
    _stopNames.remove(_draft.path.length - 1);
    _draft.path.removeLast();
  });

  void _toggleStop(int i) => setState(() {
    if (_stopNames.containsKey(i)) {
      _stopNames.remove(i);
    } else {
      _stopNames[i] = (TextEditingController(), TextEditingController());
    }
  });

  String? _problem(BuildContext context) {
    if (_draft.path.length < 2) return context.t('Trace au moins deux points sur la carte.', 'ارسم نقطتين على الأقل على الخريطة.');
    if (_stopNames.length < 2) return context.t('Choisis au moins deux arrêts parmi les points.', 'اختر محطتين على الأقل من بين النقاط.');
    return null;
  }

  Future<void> _save() async {
    final problem = _problem(context);
    if (problem != null) {
      done(context, problem);
      return;
    }
    if (!_form.currentState!.validate()) return;
    _draft.stops
      ..clear()
      ..addAll({for (final e in _stopNames.entries) e.key: (name: e.value.$1.text.trim(), nameAr: e.value.$2.text.trim())});
    setState(() => _saving = true);
    AdminLine? created;
    final ok = await attempt(
      context,
      () async => created = await widget.api.createLine(
        _draft.toJson(
          cityId: widget.city.id,
          label: _label.text.trim(),
          direction: _direction.text.trim(),
          labelAr: _labelAr.text.trim(),
          directionAr: _directionAr.text.trim(),
        ),
      ),
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) Navigator.pop(context, created);
  }

  String? _required(String? v, int min) =>
      (v ?? '').trim().length < min ? context.t('Au moins $min caractère${min > 1 ? 's' : ''}.', 'على الأقل $min أحرف.') : null;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final text = Theme.of(context).textTheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final path = _draft.path;
    return Scaffold(
      appBar: AppBar(title: Text(context.t('Nouvelle ligne · ${widget.city.name}', 'خط جديد · ${widget.city.name}'))),
      body: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: Stack(
              children: [
                FlutterMap(
                  options: MapOptions(
                    initialCenter: widget.background.isNotEmpty ? widget.background.first.path.first : const LatLng(33.985, -6.86),
                    initialZoom: 13,
                    onTap: (_, at) => _add(at),
                  ),
                  children: [
                    TileLayer(
                      urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'ma.blasa.app',
                      tileBuilder: (context, tile, _) => ColorFiltered(
                        colorFilter: blasaTileFilter(dark: dark),
                        child: tile,
                      ),
                      tileProvider: NetworkTileProvider(abortObsoleteRequests: false),
                    ),
                    PolylineLayer(
                      polylines: [
                        for (final l in widget.background) Polyline(points: l.path, color: c.muted.withValues(alpha: 0.5), strokeWidth: 5),
                        if (path.length > 1) Polyline(points: path, color: c.violet, strokeWidth: 6),
                      ],
                    ),
                    MarkerLayer(
                      markers: [
                        for (final (i, p) in path.indexed)
                          Marker(
                            point: p,
                            width: _stopNames.containsKey(i) ? 30 : 20,
                            height: _stopNames.containsKey(i) ? 30 : 20,
                            child: GestureDetector(
                              onTap: () => _toggleStop(i),
                              child: Container(
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: _stopNames.containsKey(i) ? c.accent : c.surface,
                                  border: Border.all(color: c.violet, width: 3),
                                ),
                                child: Text('${i + 1}', style: text.labelSmall?.copyWith(color: c.text, fontSize: 10)),
                              ),
                            ),
                          ),
                      ],
                    ),
                    SimpleAttributionLayer.singleLink(text: '© OpenStreetMap'),
                  ],
                ),
                PositionedDirectional(
                  top: BlasaSpace.l,
                  start: BlasaSpace.l,
                  end: BlasaSpace.l,
                  child: Align(
                    alignment: AlignmentDirectional.topStart,
                    child: StatusBanner(
                      context.t(
                        'Clique sur la carte pour tracer la ligne dans le sens de circulation. Clique sur un point pour en faire un arrêt.',
                        'انقر على الخريطة لرسم الخط في اتجاه السير. انقر على نقطة لجعلها محطة.',
                      ),
                      icon: Icons.touch_app_outlined,
                    ),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(
            width: 380,
            child: Form(
              key: _form,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.all(BlasaSpace.l),
                      children: [
                        BlasaField(
                          label: context.t('Nom de la ligne', 'اسم الخط'),
                          controller: _label,
                          hint: 'Agdal – Hay Riad',
                          validator: (v) => _required(v, 1),
                        ),
                        const SizedBox(height: BlasaSpace.m),
                        BlasaField(label: context.t('Sens', 'الاتجاه'), controller: _direction, hint: 'Agdal → Hay Riad', validator: (v) => _required(v, 3)),
                        const SizedBox(height: BlasaSpace.m),
                        BlasaField(label: context.t('Nom en arabe (facultatif)', 'الاسم بالعربية (اختياري)'), controller: _labelAr),
                        const SizedBox(height: BlasaSpace.m),
                        BlasaField(label: context.t('Sens en arabe (facultatif)', 'الاتجاه بالعربية (اختياري)'), controller: _directionAr),
                        const SizedBox(height: BlasaSpace.l),
                        Row(
                          children: [
                            Expanded(child: SectionLabel(context.t('Points du tracé (${path.length})', 'نقاط المسار (${path.length})'))),
                            BlasaIconButton(
                              icon: Icons.undo_rounded,
                              tooltip: context.t('Retirer le dernier point', 'إزالة آخر نقطة'),
                              onPressed: path.isEmpty ? null : _undo,
                            ),
                          ],
                        ),
                        if (path.isEmpty) Text(context.t('Aucun point pour l’instant.', 'لا نقاط بعد.'), style: text.bodyMedium?.copyWith(color: c.muted)),
                        for (final (i, p) in path.indexed)
                          Padding(
                            padding: const EdgeInsets.only(top: BlasaSpace.s),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              spacing: BlasaSpace.xs,
                              children: [
                                CheckboxListTile(
                                  dense: true,
                                  contentPadding: EdgeInsets.zero,
                                  controlAffinity: ListTileControlAffinity.leading,
                                  value: _stopNames.containsKey(i),
                                  onChanged: (_) => _toggleStop(i),
                                  title: Text(context.t('Point ${i + 1} · arrêt', 'نقطة ${i + 1} · محطة')),
                                  subtitle: Text('${p.latitude.toStringAsFixed(5)}, ${p.longitude.toStringAsFixed(5)}', style: text.bodySmall),
                                ),
                                if (_stopNames[i] case final names?) ...[
                                  BlasaField(label: context.t('Nom de l’arrêt', 'اسم المحطة'), controller: names.$1, validator: (v) => _required(v, 1)),
                                  BlasaField(label: context.t('Nom en arabe (facultatif)', 'الاسم بالعربية (اختياري)'), controller: names.$2),
                                ],
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: c.surface,
                      border: Border(top: BorderSide(color: c.border)),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(BlasaSpace.l),
                      child: BlasaButton(context.t('Enregistrer en brouillon', 'الحفظ كمسودة'), icon: Icons.save_outlined, onPressed: _saving ? null : _save),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
