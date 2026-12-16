import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import 'messages.dart';
import 'models.dart';
import 'session.dart';

/// Bleu et jaune de la signalisation routière, lisibles en plein soleil.
abstract final class TaxiColors {
  static const blue = Color(0xFF0B4A8F);
  static const yellow = Color(0xFFFFC72C);
  static const green = Color(0xFF12723F);
  static const red = Color(0xFFB3261E);
  static const ink = Color(0xFF15202B);
  static const muted = Color(0xFF55616D);
}

ThemeData taxiTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: TaxiColors.blue,
    primary: TaxiColors.blue,
    error: TaxiColors.red,
    surface: Colors.white,
  );
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(10));
  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: Colors.white,
    appBarTheme: const AppBarTheme(backgroundColor: TaxiColors.blue, foregroundColor: Colors.white),
    filledButtonTheme:
        FilledButtonThemeData(style: FilledButton.styleFrom(minimumSize: const Size(64, 52), shape: shape)),
    outlinedButtonTheme:
        OutlinedButtonThemeData(style: OutlinedButton.styleFrom(minimumSize: const Size(64, 52), shape: shape)),
    inputDecorationTheme: InputDecorationTheme(border: OutlineInputBorder(borderRadius: BorderRadius.circular(10))),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
  );
}

/// Exécute une action et affiche l'erreur éventuelle ; renvoie `true` si elle a réussi.
Future<bool> attempt(BuildContext context, Future<void> Function() action) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    await action();
    return true;
  } catch (e) {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(errorText(e))));
    return false;
  }
}

/// Bouton qui se bloque pendant l'action, pour éviter les doubles appuis.
class ActionButton extends StatefulWidget {
  const ActionButton(this.label, {super.key, required this.onPressed, this.color, this.outlined = false, this.height});

  final String label;
  final Future<void> Function()? onPressed;
  final Color? color;
  final bool outlined;
  final double? height;

  @override
  State<ActionButton> createState() => _ActionButtonState();
}

class _ActionButtonState extends State<ActionButton> {
  bool _busy = false;

  Future<void> _run() async {
    setState(() => _busy = true);
    await attempt(context, widget.onPressed!);
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final onPressed = widget.onPressed == null || _busy ? null : _run;
    final size = widget.height == null ? null : Size.fromHeight(widget.height!);
    final text = widget.height == null ? null : const TextStyle(fontSize: 22, fontWeight: FontWeight.w700);
    final child = Text(widget.label, textAlign: TextAlign.center);
    return widget.outlined
        ? OutlinedButton(
            onPressed: onPressed,
            style: OutlinedButton.styleFrom(foregroundColor: widget.color, minimumSize: size, textStyle: text),
            child: child)
        : FilledButton(
            onPressed: onPressed,
            style: FilledButton.styleFrom(backgroundColor: widget.color, minimumSize: size, textStyle: text),
            child: child);
  }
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
  const NoticeBar(this.text, {super.key, this.color = TaxiColors.ink});
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        color: color,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Text(text, style: const TextStyle(color: Colors.white)),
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
        ? widget.session.register(email, _password.text, _name.text.trim())
        : widget.session.login(email, _password.text));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Form(
                  key: _form,
                  child: AutofillGroup(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 16, children: [
                      Text(widget.title,
                          style: Theme.of(context)
                              .textTheme
                              .headlineMedium
                              ?.copyWith(fontWeight: FontWeight.w800, color: TaxiColors.blue)),
                      if (_creating)
                        TextFormField(
                          controller: _name,
                          decoration: const InputDecoration(labelText: 'Nom affiché'),
                          validator: (v) => (v ?? '').trim().length < 2 ? 'Indiquez votre nom' : null,
                        ),
                      TextFormField(
                        controller: _email,
                        keyboardType: TextInputType.emailAddress,
                        autofillHints: const [AutofillHints.email],
                        decoration: const InputDecoration(labelText: 'Adresse e-mail'),
                        validator: (v) => (v ?? '').contains('@') ? null : 'Adresse incomplète',
                      ),
                      TextFormField(
                        controller: _password,
                        obscureText: true,
                        autofillHints: [_creating ? AutofillHints.newPassword : AutofillHints.password],
                        decoration: const InputDecoration(labelText: 'Mot de passe'),
                        validator: (v) => _creating && (v ?? '').length < 8 ? '8 caractères au minimum' : null,
                      ),
                      ActionButton(_creating ? 'Créer mon compte' : 'Se connecter', onPressed: _submit),
                      TextButton(
                        onPressed: () => setState(() => _creating = !_creating),
                        child: Text(_creating ? 'J’ai déjà un compte' : 'Créer un compte'),
                      ),
                    ]),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
}

/// Pastille de carte : point de départ, d'arrivée ou taxi.
Marker mapPin(LatLng at, IconData icon, Color color, String label) => Marker(
      point: at,
      width: 40,
      height: 40,
      child: Semantics(
        label: label,
        child: Container(
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 3),
            boxShadow: const [BoxShadow(blurRadius: 4, color: Colors.black38)],
          ),
          child: Icon(icon, size: 20, color: color == TaxiColors.yellow ? TaxiColors.ink : Colors.white),
        ),
      ),
    );

class TaxiMap extends StatelessWidget {
  const TaxiMap({super.key, required this.lines, required this.markers, this.onTap, this.controller});

  final List<TaxiLine> lines;
  final List<Marker> markers;
  final void Function(LatLng)? onTap;
  final MapController? controller;

  @override
  Widget build(BuildContext context) {
    final points = [for (final l in lines) ...l.path];
    return FlutterMap(
      // Nouvelle ville ou nouvelle ligne : la carte se recadre dessus.
      key: ValueKey(lines.map((l) => l.id).join()),
      mapController: controller,
      options: MapOptions(
        initialCenter: const LatLng(33.985, -6.86),
        initialZoom: 12.5,
        initialCameraFit: points.length < 2
            ? null
            : CameraFit.bounds(bounds: LatLngBounds.fromPoints(points), padding: const EdgeInsets.all(48)),
        onTap: onTap == null ? null : (_, at) => onTap!(at),
      ),
      children: [
        TileLayer(
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: 'ma.taxia.app',
        ),
        PolylineLayer(polylines: [
          for (final l in lines)
            Polyline(points: l.path, color: TaxiColors.blue, strokeWidth: 5, borderColor: Colors.white, borderStrokeWidth: 2),
        ]),
        CircleLayer(circles: [
          for (final l in lines)
            for (final s in l.stops)
              CircleMarker(
                  point: s.at, radius: 5, color: Colors.white, borderColor: TaxiColors.blue, borderStrokeWidth: 3),
        ]),
        MarkerLayer(markers: markers),
        SimpleAttributionLayer.singleLink(text: '© OpenStreetMap'),
      ],
    );
  }
}
