import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../api/api_client.dart';
import '../api/models.dart';

enum SessionStatus { starting, signedOut, signedIn, unreachable }

/// Who is signed in, the chosen language, and a copy of the card for use offline.
class Session extends ChangeNotifier {
  Session(this.api) {
    api.onSessionEnded = () => _end();
  }

  final ApiClient api;
  SessionStatus status = SessionStatus.starting;
  Me? me;
  MyPlayer? player;

  /// True when the account is a licensed arbiter's own sign-in.
  bool arbiter = false;
  String language = 'en'; // the website and the portal also start in English

  /// True when what is shown came from the device, not from the server.
  bool offline = false;

  TokenStore get _store => api.store;

  Future<void> start(String deviceLanguage) async {
    language = await _store.read('language') ?? (deviceLanguage == 'bn' ? 'bn' : 'en');
    await restore();
  }

  Future<void> restore() async {
    status = SessionStatus.starting;
    notifyListeners();
    try {
      if (await api.refresh()) {
        await _load();
      } else {
        status = SessionStatus.signedOut;
      }
    } catch (_) {
      // No usable answer (none, or a captive portal page) is not the same as signed
      // out: show what the device remembers.
      final saved = await _store.read('account');
      if (saved == null) {
        status = SessionStatus.unreachable;
      } else {
        final json = jsonDecode(saved) as Json;
        me = Me.fromJson(json['me'] as Json);
        player = json['player'] == null ? null : MyPlayer.fromJson(json['player'] as Json);
        arbiter = json['arbiter'] as bool? ?? false;
        offline = true;
        status = SessionStatus.signedIn;
      }
    }
    notifyListeners();
  }

  /// Returns a challenge when a second step is needed; otherwise the user is signed in.
  Future<String?> login(String email, String password) async {
    final result =
        await api.send(
              'POST',
              '/api/v1/auth/login',
              body: {'email': email, 'password': password},
              auth: false,
            )
            as Json;
    if (result['challenge'] case final String challenge) return challenge;
    await _accept(result);
    return null;
  }

  Future<void> completeMfa(String challenge, {String? code, String? recoveryCode}) async {
    final result =
        await api.send(
              'POST',
              '/api/v1/auth/mfa',
              body: {'challenge': challenge, 'code': code, 'recoveryCode': recoveryCode},
              auth: false,
            )
            as Json;
    await _accept(result);
  }

  Future<void> _accept(Json tokens) async {
    await api.accept(tokens);
    await _load();
    notifyListeners();
  }

  Future<void> reload() async {
    await _load();
    notifyListeners();
  }

  Future<void> _load() async {
    final meJson = await api.get('/api/v1/auth/me') as Json;
    // No content when the account is not linked to a player record.
    final playerJson = await api.get('/api/v1/me/player') as Json?;
    final areas = await api.get('/api/v1/me/areas') as Json;
    me = Me.fromJson(meJson);
    arbiter = areas['arbiter'] as bool? ?? false;
    player = playerJson == null ? null : MyPlayer.fromJson(playerJson);
    offline = false;
    status = SessionStatus.signedIn;
    await _store.write('account', jsonEncode({'me': meJson, 'player': playerJson, 'arbiter': arbiter}));
  }

  /// Membership of the signed-in player, falling back to the saved copy without a connection.
  Future<(Memberships, bool offline)> memberships() async {
    try {
      final json = await api.get('/api/v1/me/memberships') as Json;
      await _store.write('memberships', jsonEncode(json));
      return (Memberships.fromJson(json), false);
    } on ApiException catch (e) {
      final saved = e.offline ? await _store.read('memberships') : null;
      if (saved == null) rethrow;
      return (Memberships.fromJson(jsonDecode(saved) as Json), true);
    }
  }

  /// The website address, so the card's QR opens the public check like the portal's does.
  Future<String?> websiteUrl() async {
    try {
      final site = await api.get('/api/v1/public/site') as Json;
      final url = (site['websiteUrl'] as String?)?.replaceAll(RegExp(r'/$'), '');
      await _store.write('website', url);
      return url;
    } on ApiException {
      return _store.read('website');
    }
  }

  Future<void> setLanguage(String value) async {
    language = value;
    notifyListeners();
    await _store.write('language', value);
  }

  Future<void> logout() async {
    await api.logout();
    await _end();
  }

  /// Nothing about the person stays on the device.
  Future<void> _end() async {
    me = null;
    player = null;
    arbiter = false;
    offline = false;
    status = SessionStatus.signedOut;
    for (final key in const ['account', 'memberships']) {
      await _store.write(key, null);
    }
    notifyListeners();
  }
}
