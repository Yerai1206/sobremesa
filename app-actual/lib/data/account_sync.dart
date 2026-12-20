import 'dart:convert';
import 'dart:math' as math;
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

String createLocalUuid() {
  final random = math.Random.secure(),
      b = List.generate(16, (_) => random.nextInt(256));
  b[6] = (b[6] & 15) | 64;
  b[8] = (b[8] & 63) | 128;
  final s = b.map((v) => v.toRadixString(16).padLeft(2, '0')).join();
  return '${s.substring(0, 8)}-${s.substring(8, 12)}-${s.substring(12, 16)}-${s.substring(16, 20)}-${s.substring(20)}';
}

class SyncConflict implements Exception {
  const SyncConflict(this.section, this.local, this.remote, this.revision);
  final String section;
  final Object? local, remote;
  final int revision;
}

/// Account transport for the future sign-in screen. Tokens live in memory.
class SobremesaAccount {
  SobremesaAccount(this.endpoint, this.publishableKey, {http.Client? client})
    : client = client ?? http.Client() {
    if (endpoint.scheme != 'https' ||
        endpoint.host.isEmpty ||
        endpoint.userInfo.isNotEmpty ||
        endpoint.hasQuery ||
        endpoint.hasFragment ||
        publishableKey.isEmpty || _privilegedKey(publishableKey))
      throw ArgumentError('Configura el proyecto HTTPS y la clave pública.');
  }
  final Uri endpoint;
  static bool _privilegedKey(String key){
    if(key.startsWith('sb_secret_'))return true;
    final parts=key.split('.');
    if(parts.length!=3)return false;
    try {final claims=jsonDecode(utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))));
      return claims is Map && claims['role']=='service_role';
    } on FormatException {return false;}
  }
  final String publishableKey;
  final http.Client client;
  String? _access, _refresh, _user;
  String? get userId => _user;
  String profileName = '';
  bool get signedIn => _access != null;
  Future<dynamic> _request(
    String path,
    Map body, {
    String method = 'POST',
    bool authenticated = false,
  }) async {
    if (authenticated && !signedIn) throw StateError('Inicia sesión');
    final req = http.Request(method, endpoint.resolve(path))
      ..headers.addAll({
        'apikey': publishableKey,
        'Content-Type': 'application/json',
        if (authenticated) 'Authorization': 'Bearer $_access',
      })
      ..body = jsonEncode(body);
    final response = await client.send(req).then(http.Response.fromStream)
        .timeout(const Duration(seconds:20));
    if (response.statusCode < 200 || response.statusCode >= 300)
      throw StateError(
        'El servicio rechazó la operación (${response.statusCode}).',
      );
    return response.body.isEmpty ? null : jsonDecode(response.body);
  }

  void _session(dynamic data) {
    _access = data['access_token'] as String;
    _refresh = data['refresh_token'] as String;
    _user = data['user']['id'] as String;
    profileName = data['user']['user_metadata']?['display_name'] as String? ?? '';
  }

  Future<void> register(String email, String password, {String name = ''}) async {
    await _request('/auth/v1/signup', {'email': email, 'password': password, 'data': {'display_name': name}});
  }

  Future<void> signIn(String email, String password) async => _session(
    await _request('/auth/v1/token?grant_type=password', {
      'email': email,
      'password': password,
    }),
  );
  Future<void> refresh() async => _session(
    await _request('/auth/v1/token?grant_type=refresh_token', {
      'refresh_token': _refresh,
    }),
  );
  Future<void> requestRecovery(String email) async {
    await _request('/auth/v1/recover', {'email': email});
  }

  Future<void> verifyEmail(
    String email,
    String token, {
    bool recovery = false,
  }) async => _session(
    await _request('/auth/v1/verify', {
      'email': email,
      'token': token,
      'type': recovery ? 'recovery' : 'email',
    }),
  );
  Future<void> changePassword(String password) async {
    await _request(
      '/auth/v1/user',
      {'password': password},
      method: 'PUT',
      authenticated: true,
    );
  }

  Future<dynamic> home(String action, {String? id, String value = ''}) =>
      _request('/rest/v1/rpc/sobremesa_home', {
        'action': action,
        'home': id,
        'value': value,
      }, authenticated: true);
  Future<dynamic> _sessions(String action, [String? id]) => _request(
    '/rest/v1/rpc/sobremesa_session',
    {'action': action, 'target': id},
    authenticated: true,
  );
  Future<List> sessions() async => List.from(await _sessions('list'));
  Future<void> revokeSession(String id) async {
    await _sessions('revoke', id);
  }

  void forget() {
    _access = null;
    _refresh = null;
    _user = null;
  }

  Future<void> signOut() async {
    await _request('/auth/v1/logout?scope=local', {}, authenticated: true);
    forget();
  }

  Future<void> deleteAccount() async {
    await _sessions('delete');
    forget();
  }

  Future<Map> document(
    String section, {
    String? household,
    int? expected,
    Object? value,
  }) async {
    final result = await _request('/rest/v1/rpc/sobremesa_document', {
      'section_name': section,
      'home': household,
      'expected': expected,
      'payload': value,
    }, authenticated: true);
    if (result['conflict'] == true)
      throw SyncConflict(section, value, result['value'], result['revision']);
    return Map.from(result);
  }

  // The caller chooses a side after inspecting both copies of a conflict.
  // A second concurrent edit still requires another comparison.
  Future<Map> resolve(
    SyncConflict conflict,
    Object? chosen, {
    String? household,
  }) => document(
    conflict.section,
    household: household,
    expected: conflict.revision,
    value: chosen,
  );
  Future<void> synchronizePreference(
    SharedPreferences prefs,
    String key,
  ) async {
    if (!key.startsWith('sobremesa.') ||
        key.startsWith('sobremesa.sync.') ||
        key.startsWith('sobremesa.auth.') ||
        key.startsWith('sobremesa.backup.') ||
        key == 'sobremesa.guest.id' ||
        key.startsWith('sobremesa.notices.') ||
        key == 'sobremesa.openings.v1')
      throw ArgumentError('Dato local del dispositivo');
    final marker = 'sobremesa.sync.$_user.$key';
    final base = jsonDecode(
      prefs.getString(marker) ?? '{"revision":0,"value":null}',
    ) as Map;
    final local = prefs.get(key), remote = await document(key);
    final localChanged = jsonEncode(base['value']) != jsonEncode(local);
    final different = jsonEncode(local) != jsonEncode(remote['value']);
    if (localChanged && different && remote['revision'] != base['revision'])
      throw SyncConflict(key, local, remote['value'], remote['revision']);
    final result = localChanged && different
        ? await document(key, expected: remote['revision'], value: local)
        : remote;
    if (!localChanged && different) {
      if (jsonEncode(prefs.get(key)) != jsonEncode(local))
        throw SyncConflict(
          key,
          prefs.get(key),
          result['value'],
          result['revision'],
        );
      await _writePreference(prefs, key, result['value']);
    }
    if (!await prefs.setString(marker, jsonEncode(result)))
      throw StateError('No se pudo guardar la revisión');
  }

  Future<void> migrateGuest(SharedPreferences prefs) async {
    final keys =
        prefs
            .getKeys()
            .where(
              (k) =>
                  k.startsWith('sobremesa.') &&
                  ![
                    'sobremesa.sync.',
                    'sobremesa.auth.',
                    'sobremesa.backup.',
                    'sobremesa.notices.',
                  ].any(k.startsWith) &&
                  k != 'sobremesa.guest.id' &&
                  k != 'sobremesa.openings.v1',
            )
            .toList()
          ..sort();
    for (final key in keys) {
      await synchronizePreference(prefs, key);
    }
  }

  Future<void> synchronizePersonalData(SharedPreferences prefs) async {
    final remote = await _request(
      '/rest/v1/rpc/sobremesa_sections',
      {},
      authenticated: true,
    ) as List;
    for (final key in remote.cast<String>()) {
      await synchronizePreference(prefs, key);
    }
    await migrateGuest(prefs);
  }

  Future<void> resolvePreference(
    SharedPreferences prefs,
    SyncConflict conflict,
    Object? choice,
  ) async {
    final result = await resolve(conflict, choice);
    await _writePreference(prefs, conflict.section, result['value']);
    await prefs.setString(
      'sobremesa.sync.$_user.${conflict.section}',
      jsonEncode(result),
    );
  }

  Future<void> _writePreference(
    SharedPreferences p,
    String k,
    Object? v,
  ) async {
    final ok = await switch (v) {
      null => p.remove(k),
      String s => p.setString(k, s),
      bool b => p.setBool(k, b),
      int i => p.setInt(k, i),
      double d => p.setDouble(k, d),
      List l => p.setStringList(k, l.cast<String>()),
      _ => throw const FormatException('Tipo de dato no compatible'),
    };
    if (!ok) throw StateError('No se pudo guardar $k');
  }

  void dispose() {
    forget();
    client.close();
  }
}
