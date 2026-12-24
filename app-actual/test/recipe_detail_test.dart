import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sobremesa/main.dart';

void main() {
  testWidgets('servings scale ingredient quantities and energy without modifying saved recipe', (tester) async {
    final journal = FoodJournal();
    const recipe = Recipe(id: 'test', name: 'Receta de prueba', servings: 2, kind: MealKind.comida,
      ingredients: [Ingredient('Tomate', 200, 20)], steps: 'Corta el tomate. Mezcla los ingredientes.');
    journal.recipes = [recipe];
    await tester.pumpWidget(MaterialApp(home: RecipeDetailPage(journal: journal, recipeId: 'test', onPlan: (_) async => true)));
    final add = find.byTooltip('Añadir una ración');
    await tester.ensureVisible(add);
    await tester.tap(add);
    await tester.pumpAndSettle();
    expect(find.text('3 raciones'), findsOneWidget);
    expect(find.text('60 kcal en total · 20 kcal por ración'), findsOneWidget);
    final ingredient = find.text('300 g · 60 kcal en esta cantidad');
    await tester.ensureVisible(ingredient);
    expect(ingredient, findsOneWidget);
    expect(journal.findRecipe('test')!.ingredients.first.grams, 200);
    final preparation = find.text('Manos a la cocina');
    await tester.ensureVisible(preparation);
    await tester.pumpAndSettle();
    expect(find.text('0 de 4 pasos completados'), findsOneWidget);
    await tester.binding.setSurfaceSize(const Size(390, 844));
    await tester.pumpAndSettle();
    final ingredientsTab = find.widgetWithText(ChoiceChip, 'Ingredientes');
    await tester.tap(ingredientsTab);
    await tester.pumpAndSettle();
    expect(ingredient, findsOneWidget);
    expect(preparation, findsNothing);
    final stepsTab = find.widgetWithText(ChoiceChip, 'Preparación');
    await tester.ensureVisible(stepsTab);
    await tester.tap(stepsTab);
    await tester.pumpAndSettle();
    expect(preparation, findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.binding.setSurfaceSize(null);
    journal.dispose();
  });
  testWidgets('featured recipes expose their illustrative video', (tester) async {
    final journal = FoodJournal();
    await tester.pumpWidget(MaterialApp(home: RecipeDetailPage(journal: journal, recipeId: 'tostada-mediterranea', onPlan: (_) async => true)));
    expect(find.text('Ver vídeo ilustrativo · receta base'), findsOneWidget);
    expect(tester.takeException(), isNull);
    journal.dispose();
  });
}
