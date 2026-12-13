import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sobremesa/main.dart';

void main() {
  test('Reparte gramos enteros sin perder peso', () {
    expect(balanceGrams(1200, [.8, 1, 1.3, 1]), [234, 293, 380, 293]);
    for (final n in [3, 7, 111, 1183]) {
      expect(balanceGrams(n, [1, 1.3, .8]).reduce((a, b) => a + b), n);
    }
  });
  testWidgets(
    'SmartBalance ajusta asistentes y bloquea objetivos para menores',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(const SobremesaApp());
      await tester.pumpAndSettle();
      Future<void> tap(String text) async {
        final f = find.text(text).first;
        await tester.ensureVisible(f);
        await tester.pumpAndSettle();
        await tester.tap(f);
        await tester.pumpAndSettle();
      }

      await tap('Perfil');
      await tap('SmartBalance');
      await tap('Ejemplo');
      expect(find.text('234 g'), findsOneWidget);
      await tester.tap(find.byType(Checkbox).first);
      await tester.pumpAndSettle();
      expect(find.text('234 g'), findsNothing);
      await tap('Individual');
      await tap('Editar perfil');
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Edad en años'),
        '16',
      );
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<SwitchListTile>(find.byType(SwitchListTile).first)
            .onChanged,
        isNull,
      );
      await tap('Guardar perfil');
      final prefs = await SharedPreferences.getInstance();
      final saved = jsonDecode(prefs.getString('sobremesa.nutrition.v1')!);
      expect(saved['profiles']['self']['count'], false);
      expect(saved['target'], isNull);
      expect(find.textContaining('kcal'), findsNothing);
    },
  );
}
