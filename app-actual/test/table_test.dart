import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sobremesa/main.dart';

void main() {
  test('invitation codes preserve accents and reject invalid input', () {
    const text = '¡Cena en casa de María!\n20:30';
    expect(readTableInvite(tableInvite(text)), text);
    expect(readTableInvite('MESA1-???'), isNull);
    expect(readTableInvite('otra cosa'), isNull);
  });
  test('stock checks portions, repeated ingredients and units', () {
    const r = Recipe(
      id: 'a',
      name: 'A',
      kind: MealKind.cena,
      servings: 2,
      steps: '',
      ingredients: [Ingredient('Arroz', 100, 0), Ingredient('Arroz', 50, 0)],
    );
    const stock = [PantryItem('arroz', amount: 0.15, unit: 'kg')];
    expect(enoughStock(r, stock, 2), isTrue);
    expect(enoughStock(r, stock, 3), isFalse);
    expect(
      enoughStock(r, [const PantryItem('Arroz', amount: 150)], 1),
      isFalse,
    );
  });
  testWidgets('table tools work without a household', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(420, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const SobremesaApp());
    await tester.pumpAndSettle();
    Future<void> tap(String s) async {
      final f = find.text(s);
      await tester.ensureVisible(f);
      await tester.tap(f);
      await tester.pumpAndSettle();
    }

    for (final entry in {
      '¡Comer ahora!': 'Comer sobras',
      'Nuestro hogar': 'Crear un hogar',
      'Comidas familiares': 'Programar una comida',
      'Modo sobremesa': 'Guardar favorita',
    }.entries) {
      await tap(entry.key);
      expect(find.text(entry.value), findsOneWidget);
      if (entry.key == 'Modo sobremesa') {
        await tap(entry.value);
        expect(find.text('Quitar de favoritas'), findsOneWidget);
        await tap('Sin móviles');
        await tap('Volver a la mesa');
      }
      await tester.pageBack();
      await tester.pumpAndSettle();
    }
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
