import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sobremesa/main.dart';

void main() {
  test('el cliente rechaza claves secretas antes de enviar peticiones', () {
    final endpoint=Uri.https('example.test');
    final privileged=base64Url.encode(utf8.encode('{"role":"service_role"}'));
    for(final key in ['sb_secret_prueba','header.$privileged.signature']){
      expect(()=>SobremesaAccount(endpoint,key),throwsArgumentError);
    }
  });
  TestWidgetsFlutterBinding.ensureInitialized();
  test('la identidad de invitado y el hogar persisten al renombrar', () async {
    SharedPreferences.setMockInitialValues({});
    final a = FoodJournal();
    await a.load();
    await a.setHousehold('Mi casa');
    final id = a.householdId;
    expect(id, isNotEmpty);
    await a.setHousehold('Casa nueva');
    final b = FoodJournal();
    await b.load();
    expect(b.householdId, id);
    expect(b.guestId, a.guestId);
    await b.setHousehold('');
    await b.setHousehold('Otro hogar');
    expect(b.householdId, isNot(id));
    a.dispose();
    b.dispose();
  });
  test(
    'dos revisiones divergentes conservan ambas copias hasta resolver',
    () async {
      SharedPreferences.setMockInitialValues({});
      final p = await SharedPreferences.getInstance();
      const k = 'sobremesa.meals.v1';
      dynamic value;
      int revision = 0;
      final api = SobremesaAccount(
        Uri.parse('https://example.test'),
        'public',
        client: MockClient((request) async {
          if (request.url.path == '/auth/v1/token')
            return http.Response(
              jsonEncode({
                'access_token': 'access',
                'refresh_token': 'refresh',
                'user': {'id': 'uno'},
              }),
              200,
            );
          final data = jsonDecode(request.body);
          final conflict =
              data['expected'] != null && data['expected'] != revision;
          if (data['expected'] != null && !conflict) {
            value = data['payload'];
            revision++;
          }
          return http.Response(
            jsonEncode({
              'revision': revision,
              'value': value,
              'conflict': conflict,
            }),
            200,
          );
        }),
      );
      await api.signIn('a@example.test', 'test');
      await p.setString(k, 'local');
      await api.migrateGuest(p);
      expect(value, 'local');
      value = 'desde otro dispositivo';
      revision++;
      await p.setString(k, 'desde aquí');
      try {
        await api.synchronizePreference(p, k);
        fail('Se esperaba un conflicto');
      } on SyncConflict catch (e) {
        expect(e.local, 'desde aquí');
        expect(e.remote, value);
        await api.resolvePreference(p, e, e.remote);
      }
      expect(p.getString(k), 'desde otro dispositivo');
      api.dispose();
    },
  );
}
