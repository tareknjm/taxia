import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'api.dart';
import 'models.dart';

/// Session conservée dans le stockage chiffré du téléphone.
class Session extends ChangeNotifier {
  Session(this.api, {this.role, this.storage = const FlutterSecureStorage()}) {
    api.onSessionExpired = logout;
  }

  static const _key = 'session_token';
  final TaxiApi api;

  /// Rôle imposé par l'application : `client` ou `driver`. `null` : application unique, le compte décide.
  final String? role;
  final FlutterSecureStorage storage;
  User? user;
  bool restoring = true;

  Future<void> restore() async {
    try {
      api.token = await storage.read(key: _key);
      if (api.token != null) user = await api.me();
    } on NetworkException {
      // Hors ligne au démarrage : le jeton reste en place, la connexion sera retentée.
      rethrow;
    } catch (_) {
      await logout();
    } finally {
      restoring = false;
      notifyListeners();
    }
  }

  Future<void> login(String email, String password) async => _open(await api.login(email, password));

  /// `as` : rôle du nouveau compte, requis quand l'application n'en impose pas.
  Future<void> register(String email, String password, String name, {String? as}) async =>
      _open(await api.register(email, password, name, role ?? as ?? 'client'));

  Future<void> _open((String, User) opened) async {
    final (token, account) = opened;
    if (role != null && account.role != role) throw ApiException(403, 'wrong_app_$role');
    api.token = token;
    user = account;
    await storage.write(key: _key, value: token);
    notifyListeners();
  }

  Future<void> refreshUser() async {
    user = await api.me();
    notifyListeners();
  }

  Future<void> logout() async {
    api.token = null;
    user = null;
    notifyListeners();
    await storage.delete(key: _key);
  }
}
