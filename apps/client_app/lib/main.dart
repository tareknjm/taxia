import 'package:flutter/material.dart';
import 'package:taxi_core/taxi_core.dart';

import 'home_screen.dart';

void main() => runApp(ClientApp(session: Session(TaxiApi(), role: 'client')));

class ClientApp extends StatelessWidget {
  const ClientApp({super.key, required this.session});
  final Session session;

  @override
  Widget build(BuildContext context) => TaxiApp(
        title: 'Blasa',
        home: AppGate(session: session, title: 'Blasa', home: (_) => HomeScreen(session: session)),
      );
}
