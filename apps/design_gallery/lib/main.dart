import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:taxi_ui/taxi_ui.dart';

void main() => runApp(const Gallery());

/// Catalogue du design system : chaque composant, en clair ou sombre, en français ou en arabe.
class Gallery extends StatefulWidget {
  const Gallery({super.key});

  @override
  State<Gallery> createState() => _GalleryState();
}

class _GalleryState extends State<Gallery> {
  bool dark = false, arabic = false;

  @override
  Widget build(BuildContext context) {
    final locale = Locale(arabic ? 'ar' : 'fr');
    return MaterialApp(
      title: 'Blasa · catalogue',
      debugShowCheckedModeBanner: false,
      locale: locale,
      supportedLocales: const [Locale('fr'), Locale('ar')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: blasaTheme(brightness: dark ? Brightness.dark : Brightness.light, locale: locale),
      home: Catalogue(
        dark: dark,
        arabic: arabic,
        onDark: (v) => setState(() => dark = v),
        onArabic: (v) => setState(() => arabic = v),
      ),
    );
  }
}

class _T {
  const _T(this.fr, this.ar);
  final String fr, ar;
  String of(bool arabic) => arabic ? ar : fr;
}

const _t = {
  'title': _T('Catalogue Blasa', 'دليل بلاصة'),
  'brand': _T('Marque', 'الهوية'),
  'colors': _T('Couleurs', 'الألوان'),
  'type': _T('Typographie', 'الخطوط'),
  'buttons': _T('Boutons', 'الأزرار'),
  'fields': _T('Champs', 'الحقول'),
  'party': _T('Passagers et note', 'الركاب والتقييم'),
  'cards': _T('Cartes et trajet', 'البطاقات والمسار'),
  'states': _T('États', 'الحالات'),
  'request': _T('Demande entrante', 'طلب وارد'),
  'sheet': _T('Panneau du bas', 'اللوحة السفلية'),
  'display': _T('Un grand taxi pour tous', 'طاكسي كبير للجميع'),
  'headline': _T('Où allez-vous ?', 'إلى أين تذهب؟'),
  'body': _T('Choisissez votre départ et votre arrivée, puis votre place.', 'اختر نقطة الانطلاق والوصول، ثم مقعدك.'),
  'small': _T('Le règlement se fait en espèces, à bord.', 'الدفع نقدًا داخل السيارة.'),
  'primary': _T('Demander ma place', 'اطلب مقعدي'),
  'secondary': _T('Voir mes trajets', 'رحلاتي'),
  'ghost': _T('Annuler', 'إلغاء'),
  'danger': _T('Annuler la réservation', 'إلغاء الحجز'),
  'busy': _T('Envoi… (touchez)', 'إرسال… (المس)'),
  'disabled': _T('Indisponible', 'غير متاح'),
  'email': _T('Adresse e-mail', 'البريد الإلكتروني'),
  'emailHint': _T('nom@exemple.com', 'name@example.com'),
  'emailError': _T('Cette adresse n’est pas valide.', 'هذا العنوان غير صالح.'),
  'helper': _T('Nous ne l’utilisons que pour votre compte.', 'نستخدمه لحسابك فقط.'),
  'passengers': _T('passagers', 'ركاب'),
  'less': _T('Un passager de moins', 'راكب أقل'),
  'more': _T('Un passager de plus', 'راكب أكثر'),
  'from': _T('Agdal', 'أكدال'),
  'to': _T('Hay Riad', 'حي الرياض'),
  'eta': _T('Arrive dans 5 min', 'يصل خلال 5 دقائق'),
  'vehicle': _T('Dacia Lodgy', 'داسيا لودجي'),
  'driver': _T('Hassan', 'حسان'),
  'new': _T('Nouveau', 'جديد'),
  'direct': _T('Trajet direct', 'رحلة مباشرة'),
  'seats': _T('4 places libres', '4 مقاعد شاغرة'),
  'offline': _T('Hors ligne. Reconnexion en cours…', 'لا يوجد اتصال. جارٍ إعادة الاتصال…'),
  'retry': _T('Réessayer', 'إعادة المحاولة'),
  'stale': _T('Position ancienne : le taxi ne répond plus.', 'موقع قديم: التاكسي لا يستجيب.'),
  'ok': _T('Votre place est réservée.', 'تم حجز مقعدك.'),
  'info': _T('Le taxi arrive dans 4 minutes.', 'سيصل التاكسي خلال 4 دقائق.'),
  'emptyTitle': _T('Aucun taxi pour l’instant', 'لا يوجد تاكسي حاليًا'),
  'emptyBody': _T('Réessayez dans quelques minutes.', 'حاول مجددًا بعد دقائق.'),
  'seconds': _T('Il reste 20 secondes', 'بقيت 20 ثانية'),
  'refuse': _T('Refuser', 'رفض'),
  'accept': _T('Accepter', 'قبول'),
  'group': _T('2 passagers', 'راكبان'),
  'star': _T('sur 5', 'من 5'),
  'rate': _T('Noter le trajet', 'قيّم الرحلة'),
  'confirm': _T('Confirmer', 'تأكيد'),
};

class Catalogue extends StatefulWidget {
  const Catalogue({super.key, required this.dark, required this.arabic, required this.onDark, required this.onArabic});
  final bool dark, arabic;
  final ValueChanged<bool> onDark, onArabic;

  @override
  State<Catalogue> createState() => _CatalogueState();
}

class _CatalogueState extends State<Catalogue> {
  int party = 2, rating = 4, seconds = 20;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => setState(() => seconds = seconds <= 1 ? 30 : seconds - 1));
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  String t(String key) => _t[key]!.of(widget.arabic);

  Widget section(String key, List<Widget> children) => Padding(
        padding: const EdgeInsets.only(top: BlasaSpace.xxl),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: BlasaSpace.m, children: [
          Text(t(key), style: Theme.of(context).textTheme.titleLarge),
          ...children,
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(
        title: Row(spacing: BlasaSpace.m, children: [BlasaMark(height: 28), Text(t('title'))]),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(BlasaSpace.l, 0, BlasaSpace.l, BlasaSpace.huge),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Padding(
                  padding: const EdgeInsets.only(top: BlasaSpace.s),
                  child: Row(spacing: BlasaSpace.m, children: [
                    SegmentedButton<bool>(
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment(value: false, icon: Icon(Icons.light_mode_outlined), tooltip: 'Clair'),
                        ButtonSegment(value: true, icon: Icon(Icons.dark_mode_outlined), tooltip: 'Sombre'),
                      ],
                      selected: {widget.dark},
                      onSelectionChanged: (v) => widget.onDark(v.first),
                    ),
                    SegmentedButton<bool>(
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment(value: false, label: Text('FR')),
                        ButtonSegment(value: true, label: Text('عربي')),
                      ],
                      selected: {widget.arabic},
                      onSelectionChanged: (v) => widget.onArabic(v.first),
                    ),
                  ]),
                ),
                section('brand', [
                  Row(spacing: BlasaSpace.xl, children: [
                    BlasaMark(height: 72),
                    BlasaMark(height: 40, color: c.text, dotColor: c.text),
                    BlasaMark(height: 24),
                  ]),
                ]),
                section('colors', [
                  Wrap(spacing: BlasaSpace.s, runSpacing: BlasaSpace.s, children: [
                    for (final (name, color) in [
                      ('accent', c.accent), ('brand', c.brand), ('texte', c.text), ('fond', c.background),
                      ('surface', c.surface), ('relevé', c.raised), ('succès', c.success), ('alerte', c.warning),
                      ('danger', c.danger), ('info', c.info),
                    ])
                      Column(mainAxisSize: MainAxisSize.min, children: [
                        Container(
                          width: 56,
                          height: 56,
                          decoration: BoxDecoration(
                              color: color, borderRadius: BorderRadius.circular(BlasaRadii.m), border: Border.all(color: c.border)),
                        ),
                        Text(name, style: text.bodySmall),
                      ]),
                  ]),
                ]),
                section('type', [
                  Text(t('display'), style: text.displayMedium),
                  Text(t('headline'), style: text.headlineSmall),
                  Text(t('headline'), style: text.titleLarge),
                  Text(t('headline'), style: text.titleMedium),
                  Text(t('body'), style: text.bodyLarge),
                  Text(t('body'), style: text.bodyMedium),
                  Text(t('small'), style: text.bodySmall),
                ]),
                section('buttons', [
                  BlasaButton(t('primary'), icon: Icons.event_seat_rounded, onPressed: () async {}),
                  BlasaButton(t('secondary'), kind: BlasaButtonKind.secondary, onPressed: () async {}),
                  BlasaButton(t('ghost'), kind: BlasaButtonKind.ghost, onPressed: () async {}),
                  BlasaButton(t('danger'), kind: BlasaButtonKind.danger, onPressed: () async {}),
                  BlasaButton(t('busy'), onPressed: () => Future<void>.delayed(const Duration(seconds: 2))),
                  BlasaButton(t('disabled')),
                  BlasaButton(t('confirm'), compact: true, expand: false, onPressed: () async {}),
                ]),
                section('fields', [
                  BlasaField(label: t('email'), hint: t('emailHint'), helper: t('helper'), prefixIcon: Icons.mail_outline),
                  BlasaField(label: t('email'), hint: t('emailHint'), error: t('emailError')),
                ]),
                section('party', [
                  Center(
                    child: SeatStepper(
                      value: party,
                      onChanged: (v) => setState(() => party = v),
                      label: widget.arabic ? (party == 2 ? 'راكبان' : party <= 10 ? '$party ركاب' : '$party راكبًا') : '$party ${party > 1 ? 'passagers' : 'passager'}',
                      decrementLabel: t('less'),
                      incrementLabel: t('more'),
                    ),
                  ),
                  RatingStars(value: rating, onChanged: (v) => setState(() => rating = v), starLabel: (n) => '$n ${t('star')}'),
                ]),
                section('cards', [
                  TaxiOptionCard(
                    etaText: t('eta'),
                    driverName: t('driver'),
                    vehicle: t('vehicle'),
                    rating: 4.5,
                    ratingCount: 12,
                    newLabel: t('new'),
                    kindText: t('direct'),
                    seatsText: t('seats'),
                    requestLabel: t('primary'),
                    onRequest: () async {},
                  ),
                  TaxiOptionCard(
                    etaText: t('eta'),
                    driverName: t('driver'),
                    vehicle: t('vehicle'),
                    rating: null,
                    ratingCount: 0,
                    newLabel: t('new'),
                    kindText: t('direct'),
                    seatsText: t('seats'),
                    requestLabel: t('primary'),
                    onRequest: () async {},
                  ),
                  SurfaceCard(child: TripRoute(from: t('from'), to: t('to'))),
                  const Align(alignment: AlignmentDirectional.centerStart, child: PlateTag('12345-A-1')),
                ]),
                section('states', [
                  StatusBanner(t('offline'), tone: BlasaTone.warning, icon: Icons.cloud_off_rounded, actionLabel: t('retry'), onAction: () {}),
                  StatusBanner(t('stale'), tone: BlasaTone.danger),
                  StatusBanner(t('ok'), tone: BlasaTone.success),
                  StatusBanner(t('info')),
                  Wrap(spacing: BlasaSpace.s, runSpacing: BlasaSpace.s, children: [
                    StateChip(t('direct'), tone: BlasaTone.success),
                    StateChip(t('seats')),
                    StateChip(t('offline'), tone: BlasaTone.warning),
                  ]),
                  const Row(spacing: BlasaSpace.m, children: [
                    Skeleton(width: 56, height: 56, radius: BlasaRadii.m),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: BlasaSpace.s, children: [
                      Skeleton(width: 180, height: 18),
                      Skeleton(width: 120),
                    ])),
                  ]),
                  SurfaceCard(
                    child: EmptyState(
                        icon: Icons.local_taxi_rounded, title: t('emptyTitle'), message: t('emptyBody'), actionLabel: t('retry'), onAction: () async {}),
                  ),
                ]),
                section('request', [
                  Container(
                    padding: const EdgeInsets.all(BlasaSpace.l),
                    decoration: BoxDecoration(color: c.accent, borderRadius: BorderRadius.circular(BlasaRadii.xl)),
                    child: Column(spacing: BlasaSpace.m, children: [
                      Row(spacing: BlasaSpace.l, children: [
                        CountdownRing(
                          secondsLeft: seconds,
                          totalSeconds: 30,
                          semanticLabel: t('seconds'),
                          color: c.onAccent,
                          trackColor: c.onAccent.withValues(alpha: 0.2),
                        ),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(t('group'), style: text.headlineSmall?.copyWith(color: c.onAccent)),
                            Text(t('driver'), style: text.bodyLarge?.copyWith(color: c.onAccent)),
                          ]),
                        ),
                      ]),
                      Row(spacing: BlasaSpace.m, children: [
                        Expanded(flex: 3, child: BlasaButton(t('refuse'), kind: BlasaButtonKind.danger, onPressed: () async {})),
                        Expanded(flex: 4, child: BlasaButton(t('accept'), kind: BlasaButtonKind.secondary, onPressed: () async {})),
                      ]),
                    ]),
                  ),
                ]),
                section('sheet', [
                  BlasaSheet(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: BlasaSpace.m, children: [
                      Text(t('headline'), style: text.titleLarge),
                      TripRoute(from: t('from'), to: t('to')),
                      BlasaButton(t('primary'), onPressed: () async {}),
                    ]),
                  ),
                ]),
              ]),
            ),
          ),
        ],
      ),
    );
  }
}
