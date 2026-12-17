import 'package:flutter/material.dart';

/// Un écran de maquette. [next] liste les événements que le prototype simule
/// (la réponse du chauffeur, une coupure de réseau…).
class ProtoScreen {
  const ProtoScreen(this.id, this.group, this.title, this.build, {this.next = const []});

  final String id;
  final (String fr, String ar) group;
  final (String fr, String ar) title;
  final WidgetBuilder build;
  final List<(String fr, String ar, String to)> next;
}

/// Navigation et langue du prototype, vues par tous les écrans.
class Proto extends InheritedWidget {
  const Proto({
    super.key,
    required this.arabic,
    required this.go,
    required this.back,
    required this.setArabic,
    required this.dark,
    required this.setDark,
    required super.child,
  });

  final bool arabic, dark;
  final void Function(String id) go;
  final VoidCallback back;
  final ValueChanged<bool> setArabic, setDark;

  static Proto of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<Proto>()!;

  @override
  bool updateShouldNotify(Proto old) => arabic != old.arabic || dark != old.dark;
}

extension ProtoContext on BuildContext {
  bool get arabic => Proto.of(this).arabic;

  /// Le texte dans la langue courante : `context.t('Bonjour', 'مرحبا')`.
  String t(String fr, String ar) => arabic ? ar : fr;

  void go(String id) => Proto.of(this).go(id);
  void back() => Proto.of(this).back();
}

/// « 2 passagers », « راكبان » : l'accord change selon la langue.
String pax(BuildContext c, int n) => c.arabic
    ? (n == 1 ? 'راكب واحد' : n == 2 ? 'راكبان' : '$n ركاب')
    : '$n passager${n > 1 ? 's' : ''}';

String seatsFree(BuildContext c, int n) => c.arabic
    ? (n == 1 ? 'مقعد واحد شاغر' : n == 2 ? 'مقعدان شاغران' : '$n مقاعد شاغرة')
    : '$n place${n > 1 ? 's' : ''} libre${n > 1 ? 's' : ''}';

/// Montant en dirhams : « 16 DH » / « 16 د.م. ».
String dh(BuildContext c, int n) => c.arabic ? '$n د.م.' : '$n MAD';
