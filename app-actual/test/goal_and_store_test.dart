import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:sobremesa/main.dart';

void main() {
  testWidgets('discovers a plan on desktop and keeps it after reopening', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1440, 950);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const SobremesaApp());
    await tester.pumpAndSettle();
    Future<void> tap(String label) async {
      final item = find.text(label).last;
      await tester.ensureVisible(item);
      await tester.tap(item);
      await tester.pumpAndSettle();
    }

    await tap('Descubrir mi objetivo');
    await tap('Ganar músculo');
    await tap('Continuar');
    await tap('Ganar peso poco a poco');
    await tap('Continuar');
    await tap('Estimar con mi edad, altura, peso y actividad');
    await tap('Continuar');
    for (final entry in {
      'Edad (años)': '30',
      'Altura (cm)': '175',
      'Peso (kg)': '70',
    }.entries) {
      await tester.enterText(
        find.widgetWithText(TextFormField, entry.key),
        entry.value,
      );
    }
    await tap('Sexo de referencia para la estimación');
    await tap('Masculino');
    await tap('Calcular');
    expect(find.text('Volumen lento'), findsOneWidget);
    expect(find.text('≈ 2770 kcal al día'), findsOneWidget);
    await tap('Guardar mi plan');
    final journal = FoodJournal();
    await journal.load();
    expect(journal.eatingPlan, EatingPlan.slowBulk);
    expect(journal.target, 2770);
    journal.dispose();
  });
  test('keeps two supermarket labels after reload', () async {
    SharedPreferences.setMockInitialValues({});
    final journal = FoodJournal();
    await journal.load();
    await journal.setNutritionLabel(
      'Yogur | consum | natural',
      FoodNutrition.fromJson([60, 4, 0, 4, 2, 0.1]),
      liquid: false,
    );
    await journal.setNutritionLabel(
      'Yogur | mercadona | natural',
      FoodNutrition.fromJson([70, 5, 0, 6, 3, 0.2]),
      liquid: false,
    );
    final reopened = FoodJournal();
    await reopened.load();
    expect(
      reopened.nutritionFor('Yogur | consum | natural', liquid: false)?.kcal,
      60,
    );
    expect(
      reopened.nutritionFor('Yogur | mercadona | natural', liquid: false)?.kcal,
      70,
    );
    journal.dispose();
    reopened.dispose();
  });
}

