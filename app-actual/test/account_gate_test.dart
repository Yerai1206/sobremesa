import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sobremesa/main.dart';
import 'package:sobremesa/data/profile_preferences.dart';

void main() {
  testWidgets('registro, inicio obligatorio y perfil por identidad', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final requests = <http.Request>[];
    final account = SobremesaAccount(
      Uri.parse('https://example.test'),
      'public',
      client: MockClient((req) async {
        requests.add(req);
        if (req.url.path.endsWith('/signup')) return http.Response('{}', 200);
        return http.Response(
          jsonEncode({
            'access_token': 'access',
            'refresh_token': 'refresh',
            'user': {
              'id': 'one',
              'user_metadata': {'display_name': 'Mar'},
            },
          }),
          200,
        );
      }),
    );
    await tester.pumpWidget(AccountGate(account: account));
    await tester.pumpAndSettle();
    expect(find.byType(SobremesaShell), findsNothing);
    await tester.tap(find.text('Crear una cuenta'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(0), 'Mar');
    await tester.enterText(
      find.byType(TextFormField).at(1),
      'mar@example.test',
    );
    await tester.enterText(find.byType(TextFormField).at(2), 'test-password');
    await tester.ensureVisible(find.text('Registrarme'));
    await tester.tap(find.text('Registrarme'));
    await tester.pumpAndSettle();
    expect(jsonDecode(requests.single.body)['data']['display_name'], 'Mar');
    expect(find.byType(SobremesaShell), findsNothing);
    await tester.enterText(find.byType(TextFormField).last, 'test-password');
    await tester.tap(find.text('Entrar'));
    await tester.pumpAndSettle();
    expect(find.byType(SobremesaShell), findsOneWidget);
    final one = await ProfilePreferences.getInstance();
    await one.setString('diario', 'primero');
    ProfilePreferences.userId = 'two';
    final two = await ProfilePreferences.getInstance();
    expect(two.getKeys(), isEmpty);
    expect(two.getString('diario'), isNull);
    await two.setString('diario', 'segundo');
    expect(one.getString('diario'), 'primero');
    await tester.pumpWidget(const SizedBox());
  });
}
