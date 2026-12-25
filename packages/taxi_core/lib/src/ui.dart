import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:http/http.dart' as http;
import 'package:http/retry.dart';
import 'package:latlong2/latlong.dart';
import 'package:taxi_ui/taxi_ui.dart';

import 'l10n.dart';
import 'messages.dart';
import 'models.dart';
import 'session.dart';

/// Thème des deux applications : clair ou sombre, selon [brightness].
ThemeData taxiTheme({Brightness brightness = Brightness.light, Locale locale = const Locale('fr')}) =>
    blasaTheme(brightness: brightness, locale: locale);

const _forcedLang = String.fromEnvironment('BLASA_LANG');

/// Application Blasa : français et arabe, clair et sombre selon le téléphone.
class TaxiApp extends StatelessWidget {
  const TaxiApp({super.key, required this.title, required this.home, this.locale, this.fullWidth, this.fullWidthListenable});
  final String title;
  final Widget home;

  /// Vrai quand l'écran est conçu pour un ordinateur (back-office) : pas de cadre téléphone.
  /// Relu à chaque notification de [fullWidthListenable] (la session, quand le compte change).
  final bool Function()? fullWidth;
  final Listenable? fullWidthListenable;

  /// Force une langue (tests, démonstration) ; sinon celle du téléphone.
  /// En démonstration : `flutter build web --dart-define=BLASA_LANG=ar`.
  final Locale? locale;

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: title,
        debugShowCheckedModeBanner: false,
        locale: locale ?? (_forcedLang.isEmpty ? null : Locale(_forcedLang)),
        supportedLocales: const [Locale('fr'), Locale('ar')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: taxiTheme(),
        darkTheme: taxiTheme(brightness: Brightness.dark),
        // Les polices dépendent de la langue : le thème est refait une fois la langue connue.
        builder: (context, child) {
          final themed = Theme(
            data: taxiTheme(brightness: Theme.of(context).brightness, locale: Localizations.localeOf(context)),
            child: child!,
          );
          Widget framed(BuildContext _) => fullWidth?.call() ?? false ? themed : PhoneFrame(child: themed);
          final listenable = fullWidthListenable;
          return listenable == null ? framed(context) : ListenableBuilder(listenable: listenable, builder: (context, _) => framed(context));
        },
        home: home,
      );
}

/// Matrice de couleur : la luminance de chaque pixel est redessinée entre [dark] et [light], puis mélangée
/// à l'original à hauteur de [mix] (le reste garde un peu de vert pour les parcs et de bleu pour l'eau).
/// Opère sur 0–255, comme `ColorFilter.matrix`.
List<double> tintMatrix({required Color dark, required Color light, bool invert = false, double mix = 0.7}) {
  const lr = 0.2126, lg = 0.7152, lb = 0.0722;
  final from = [dark.r * 255, dark.g * 255, dark.b * 255];
  final to = [light.r * 255, light.g * 255, light.b * 255];
  final rows = <double>[];
  for (var ch = 0; ch < 3; ch++) {
    // sortie = from + (to - from) * L, où L est la luminance (inversée pour le mode sombre)
    final k = (to[ch] - from[ch]) / 255;
    final lumaWeights = [lr, lg, lb];
    final w = [
      for (var i = 0; i < 3; i++)
        (1 - mix) * (i == ch ? 1.0 : 0.0) + mix * k * (invert ? -lumaWeights[i] : lumaWeights[i]),
    ];
    final offset = mix * (from[ch] + (invert ? (to[ch] - from[ch]) : 0));
    rows.addAll([...w, 0, offset]);
  }
  rows.addAll([0, 0, 0, 1, 0]);
  return rows;
}

/// Filtre des tuiles de la carte aux couleurs de la charte.
ColorFilter blasaTileFilter({required bool dark}) => ColorFilter.matrix(dark
    // Sombre : fond nuit, traits et libellés en gris-violet clair.
    ? tintMatrix(dark: BlasaPalette.nuit, light: const Color(0xFF8B8FB5), invert: true, mix: 0.95)
    // Clair : fond sable, traits encre.
    : tintMatrix(dark: BlasaPalette.encre, light: BlasaPalette.sable, mix: 0.7));

/// Sur un écran large (ordinateur, tablette), l'application garde la taille d'un téléphone,
/// centrée : c'est le format pour lequel tous les écrans sont dessinés.
class PhoneFrame extends StatelessWidget {
  const PhoneFrame({super.key, required this.child});
  final Widget child;

  static const width = 412.0, maxHeight = 900.0;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        if (box.maxWidth < 600) return child;
        final dark = Theme.of(context).brightness == Brightness.dark;
        final height = box.maxHeight > maxHeight + 48 ? maxHeight : box.maxHeight;
        final framed = height < box.maxHeight;
        final media = MediaQuery.of(context);
        return ColoredBox(
          color: dark ? const Color(0xFF05060C) : const Color(0xFFE7DFCF),
          child: Center(
            child: Container(
              width: width,
              height: height,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(framed ? 36 : 0),
                border: framed ? Border.all(color: dark ? const Color(0xFF2A2C3A) : BlasaPalette.encre, width: 6) : null,
                boxShadow: const [BoxShadow(blurRadius: 40, color: Color(0x40000000), offset: Offset(0, 16))],
              ),
              child: MediaQuery(
                data: media.copyWith(size: Size(width, height), padding: EdgeInsets.zero, viewPadding: EdgeInsets.zero),
                child: child,
              ),
            ),
          ),
        );
      });
}

/// Exécute une action et affiche l'erreur éventuelle ; renvoie `true` si elle a réussi.
Future<bool> attempt(BuildContext context, Future<void> Function() action) async {
  final messenger = ScaffoldMessenger.of(context);
  final ar = context.ar;
  try {
    await action();
    return true;
  } catch (e) {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(errorText(e, ar: ar))));
    return false;
  }
}

/// Bouton Blasa qui se bloque pendant l'action et affiche l'erreur éventuelle.
class ActionButton extends StatelessWidget {
  const ActionButton(this.label,
      {super.key, required this.onPressed, this.kind = BlasaButtonKind.primary, this.height, this.icon});

  final String label;
  final Future<void> Function()? onPressed;
  final BlasaButtonKind kind;
  final double? height;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => BlasaButton(
        label,
        kind: kind,
        height: height,
        icon: icon,
        onPressed: onPressed == null ? null : () => attempt(context, onPressed!),
      );
}

/// Reconstruit son contenu chaque seconde : décomptes et âge des positions.
class EverySecond extends StatefulWidget {
  const EverySecond({super.key, required this.builder});
  final WidgetBuilder builder;

  @override
  State<EverySecond> createState() => _EverySecondState();
}

class _EverySecondState extends State<EverySecond> {
  late final Timer _timer = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));

  @override
  void initState() {
    super.initState();
    _timer;
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context);
}

/// Bandeau d'information en haut d'écran (hors ligne, compte suspendu).
class NoticeBar extends StatelessWidget {
  const NoticeBar(this.text, {super.key, this.tone = BlasaTone.warning, this.icon = Icons.cloud_off_rounded});
  final String text;
  final BlasaTone tone;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(blasaEdge, 8, blasaEdge, 0),
        child: DarkBanner(text, icon: icon, tone: tone),
      );
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, required this.session, required this.title});
  final Session session;
  final String title;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController(), _password = TextEditingController(), _name = TextEditingController();
  bool _creating = false;
  String _role = 'client';

  @override
  void dispose() {
    for (final c in [_email, _password, _name]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    final email = _email.text.trim();
    await (_creating
        ? widget.session.register(email, _password.text, _name.text.trim(), as: _role)
        : widget.session.login(email, _password.text));
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(blasaEdge + 4),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Form(
                key: _form,
                child: AutofillGroup(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 16, children: [
                    const Align(alignment: AlignmentDirectional.centerStart, child: BlasaMark(height: 56)),
                    Text(widget.title, style: text.displayMedium),
                    Text(_creating ? context.t('Crée ton compte en 30 secondes.', 'أنشئ حسابك في 30 ثانية.') : context.t('Content de te revoir.', 'سعيد برؤيتك من جديد.'),
                        style: text.bodyLarge?.copyWith(color: context.colors.muted)),
                    if (_creating && widget.session.role == null)
                      SegmentedButton<String>(
                        showSelectedIcon: false,
                        segments: [
                          ButtonSegment(value: 'client', icon: const Icon(Icons.luggage_outlined), label: Text(context.t('Je voyage', 'أسافر'))),
                          ButtonSegment(value: 'driver', icon: const Icon(Icons.local_taxi_outlined), label: Text(context.t('Je conduis', 'أقود'))),
                        ],
                        selected: {_role},
                        onSelectionChanged: (s) => setState(() => _role = s.first),
                      ),
                    if (_creating)
                      BlasaField(
                        controller: _name,
                        label: context.t('Ton prénom', 'اسمك'),
                        prefixIcon: Icons.person_outline_rounded,
                        autofillHints: const [AutofillHints.givenName],
                        validator: (v) => (v ?? '').trim().length < 2 ? context.t('Indique ton prénom', 'أدخل اسمك') : null,
                      ),
                    BlasaField(
                      controller: _email,
                      label: context.t('E-mail', 'البريد الإلكتروني'),
                      hint: 'nom@exemple.com',
                      prefixIcon: Icons.mail_outline_rounded,
                      keyboardType: TextInputType.emailAddress,
                      autofillHints: const [AutofillHints.email],
                      validator: (v) => (v ?? '').contains('@') ? null : context.t('Adresse incomplète', 'عنوان غير مكتمل'),
                    ),
                    BlasaField(
                      controller: _password,
                      label: context.t('Mot de passe', 'كلمة المرور'),
                      prefixIcon: Icons.lock_outline_rounded,
                      obscureText: true,
                      autofillHints: [_creating ? AutofillHints.newPassword : AutofillHints.password],
                      helper: _creating ? context.t('8 caractères au minimum', '8 أحرف على الأقل') : null,
                      validator: (v) => _creating && (v ?? '').length < 8 ? context.t('8 caractères au minimum', '8 أحرف على الأقل') : null,
                    ),
                    ActionButton(_creating ? context.t('Créer mon compte', 'إنشاء حسابي') : context.t('Se connecter', 'تسجيل الدخول'), onPressed: _submit),
                    BlasaButton(_creating ? context.t('J’ai déjà un compte', 'لدي حساب') : context.t('Créer un compte', 'إنشاء حساب'),
                        kind: BlasaButtonKind.ghost, onPressed: () => setState(() => _creating = !_creating)),
                  ]),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Ce que représente une pastille de carte.
enum TaxiPin { me, pickup, dropoff, taxi }

/// Pastille de carte aux couleurs de la charte : taxi safran, ma position en violet, arrivée en épingle violette.
Marker mapPin(LatLng at, TaxiPin kind, String label) {
  const ink = BlasaPalette.encre;
  final (double size, Widget child) = switch (kind) {
    TaxiPin.me => (
        24.0,
        Container(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: BlasaPalette.violet,
            border: Border.all(color: Colors.white, width: 3),
            boxShadow: const [BoxShadow(blurRadius: 8, color: Color(0x665B2EFF))],
          ),
        ),
      ),
    TaxiPin.pickup => (
        20.0,
        Container(decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white, border: Border.all(color: ink, width: 4))),
      ),
    TaxiPin.dropoff => (
        30.0,
        Container(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: BlasaPalette.violet,
            border: Border.all(color: Colors.white, width: 3),
            boxShadow: const [BoxShadow(blurRadius: 6, color: Color(0x330D0E18))],
          ),
          child: Center(child: Container(width: 9, height: 9, decoration: const BoxDecoration(shape: BoxShape.circle, color: BlasaPalette.safran))),
        ),
      ),
    TaxiPin.taxi => (
        34.0,
        Container(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: BlasaPalette.safran,
            border: Border.all(color: ink, width: 2.5),
            boxShadow: const [BoxShadow(blurRadius: 8, color: Color(0x330D0E18), offset: Offset(0, 3))],
          ),
          child: const Icon(Icons.local_taxi_outlined, size: 19, color: ink),
        ),
      ),
  };
  return Marker(point: at, width: size, height: size, child: Semantics(label: label, child: child));
}

/// Client HTTP des tuiles, commun à toutes les cartes et jamais fermé.
final http.Client _tileClient = RetryClient(http.Client());

/// Téléchargement des tuiles, à utiliser pour toute carte.
/// Une carte est recréée quand les lignes arrivent, et la nouvelle attend les tuiles déjà demandées par l'ancienne.
/// Si l'ancienne annule ses requêtes ou ferme son client HTTP en disparaissant, la nouvelle reste vide.
TileProvider blasaTileProvider() => NetworkTileProvider(httpClient: _tileClient, abortObsoleteRequests: false);

class TaxiMap extends StatelessWidget {
  const TaxiMap({super.key, required this.lines, required this.markers, this.onTap, this.controller, this.stale = false, this.fitPadding = const EdgeInsets.all(48)});

  final List<TaxiLine> lines;
  final List<Marker> markers;
  final void Function(LatLng)? onTap;
  final MapController? controller;

  /// Position du taxi trop ancienne : toute la carte passe en gris à 55 %.
  final bool stale;

  /// Marges du cadrage sur les lignes : plus grande en bas quand un panneau recouvre la carte.
  final EdgeInsets fitPadding;

  @override
  Widget build(BuildContext context) {
    final points = [for (final l in lines) ...l.path];
    final c = context.colors;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final map = FlutterMap(
      // Nouvelle ville ou nouvelle ligne : la carte se recadre dessus.
      key: ValueKey(lines.map((l) => l.id).join()),
      mapController: controller,
      options: MapOptions(
        backgroundColor: dark ? const Color(0xFF121423) : const Color(0xFFECE2CF),
        initialCenter: const LatLng(33.985, -6.86),
        initialZoom: 12.5,
        initialCameraFit: points.length < 2
            ? null
            : CameraFit.bounds(bounds: LatLngBounds.fromPoints(points), padding: fitPadding),
        onTap: onTap == null ? null : (_, at) => onTap!(at),
      ),
      children: [
        TileLayer(
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: 'ma.taxia.app',
          // Style Blasa : les tuiles OpenStreetMap sont ramenées aux couleurs de la charte (sable, encre, nuit).
          tileBuilder: (context, tile, _) => ColorFiltered(colorFilter: blasaTileFilter(dark: dark), child: tile),
          tileProvider: blasaTileProvider(),
          // Une tuile en erreur (réseau coupé) est redemandée quand elle revient à l'écran.
          evictErrorTileStrategy: EvictErrorTileStrategy.notVisibleRespectMargin,
        ),
        PolylineLayer(polylines: [
          for (final l in lines) Polyline(points: l.path, color: c.text, strokeWidth: 9, strokeCap: StrokeCap.round, strokeJoin: StrokeJoin.round),
        ]),
        CircleLayer(circles: [
          for (final l in lines)
            for (final s in l.stops) CircleMarker(point: s.at, radius: 5, color: Colors.white, borderColor: c.text, borderStrokeWidth: 3),
        ]),
        MarkerLayer(markers: markers),
        SimpleAttributionLayer.singleLink(text: '© OpenStreetMap'),
      ],
    );
    return stale ? Opacity(opacity: 0.55, child: ColorFiltered(colorFilter: const ColorFilter.mode(Colors.grey, BlendMode.saturation), child: map)) : map;
  }
}
