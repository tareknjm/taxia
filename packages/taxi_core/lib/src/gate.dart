import 'package:flutter/material.dart';

import 'l10n.dart';
import 'session.dart';
import 'ui.dart';

/// Choisit l'écran selon la session : reprise, hors ligne, connexion ou application.
class AppGate extends StatefulWidget {
  const AppGate({super.key, required this.session, required this.title, required this.home});
  final Session session;
  final String title;
  final WidgetBuilder home;

  @override
  State<AppGate> createState() => _AppGateState();
}

class _AppGateState extends State<AppGate> {
  Object? _error;

  @override
  void initState() {
    super.initState();
    _restore();
  }

  Future<void> _restore() async {
    setState(() => _error = null);
    try {
      await widget.session.restore();
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: widget.session,
        builder: (context, _) {
          final session = widget.session;
          if (session.user != null) return KeyedSubtree(key: ValueKey(session.user!.id), child: widget.home(context));
          if (_error != null && session.api.token != null) {
            return Scaffold(
              body: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(mainAxisSize: MainAxisSize.min, spacing: 16, children: [
                    Text(context.error(_error!), textAlign: TextAlign.center),
                    ActionButton(context.t('Réessayer', 'إعادة المحاولة'), onPressed: _restore),
                  ]),
                ),
              ),
            );
          }
          if (session.restoring) return const Scaffold(body: Center(child: CircularProgressIndicator()));
          return LoginScreen(session: session, title: widget.title);
        },
      );
}
