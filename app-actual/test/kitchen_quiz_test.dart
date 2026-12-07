import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sobremesa/main.dart';

void main() {
  testWidgets('Retoma el borrador y genera un menú editable para el hogar', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    Future<void> tap(String label) async {
      final matches = find.text(label);
      final list = find.byType(ListView).last;
      if (matches.evaluate().isEmpty) {
        await tester.scrollUntilVisible(
          matches,
          360,
          scrollable: find
              .descendant(of: list, matching: find.byType(Scrollable))
              .first,
        );
      }
      final item = matches.last;
      await Scrollable.ensureVisible(tester.element(item), alignment: .5);
      await tester.pumpAndSettle();
      await tester.tap(item);
      await tester.pumpAndSettle();
    }

    await tester.pumpWidget(const SobremesaApp());
    await tester.pumpAndSettle();
    await tap('Personalizar mi mesa');
    await tester.enterText(find.byKey(const ValueKey('name')), 'Mar');
    await tap('Continuar');
    await tester.enterText(find.byKey(const ValueKey('people')), '3');
    await tap('Continuar');
    await tap('Comer mejor');
    await tap('Ahorrar');
    await tester.tap(find.byType(CloseButton));
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SobremesaApp());
    await tester.pumpAndSettle();
    await tap('Personalizar mi mesa');
    expect(find.text('¿Qué te gustaría conseguir?'), findsOneWidget);
    await tap('Continuar');
    await tap('Vegana');
    await tap('Continuar');
    await tap('Soja');
    await tap('Continuar');
    await tester.enterText(find.byKey(const ValueKey('like')), 'Garbanzos');
    await tap('Continuar');
    for (var i = 0; i < 8; i++) {
      await tap('Omitir por ahora');
    }
    expect(find.text('Así queda tu mesa'), findsOneWidget);
    await tap('Guardar y generar menú');
    await tap('Martes');
    expect(find.text('Comida'), findsOneWidget);
    await tap('Abrir mi menú');
    expect(find.byTooltip('Periodo anterior'), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    final data = jsonDecode(prefs.getString('sobremesa.nutrition.v1')!);
    final profile = data['kitchenProfile'] as Map;
    expect(data['displayName'], 'Mar');
    expect(profile['goals'], 'Comer mejor · Ahorrar');
    final ids = (profile['menu'] as String).split(' · ');
    expect(ids.length, 10);
    for (final id in ids) {
      final recipe = Recipe.examples.firstWhere((r) => r.id == id);
      expect(
        recipe.ingredients.any((i) => i.name == 'Tofu' || i.name == 'Huevos'),
        isFalse,
      );
    }
    expect(prefs.containsKey('sobremesa.kitchenDraft.v1'), isFalse);
    await tap('Perfil');
    await tap('Mi cuestionario de cocina');
    expect(find.text('Así queda tu mesa'), findsOneWidget);
  });
}
