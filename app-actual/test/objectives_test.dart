import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sobremesa/main.dart';

void main() {
  testWidgets('objective selector preserves the existing page and handles unknown times', (tester) async {
    final journal = FoodJournal();
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: EatNowPage(
      journal: journal, pantry: const [], openRecipe: (_) {},
    ))));
    expect(find.text('SmartBalance te recomienda'), findsOneWidget);
    expect(find.text('Solo con lo que tengo'), findsOneWidget);
    for (final option in ['Más ligero', 'Cocinar rápido', 'Aprovechar despensa', 'Para mí']) {
      final chip = find.widgetWithText(ChoiceChip, option);
      await tester.ensureVisible(chip);
      await tester.pumpAndSettle();
      await tester.tap(chip);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(tester.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, option)).selected, isTrue);
    }
    await tester.binding.setSurfaceSize(const Size(390, 844));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.binding.setSurfaceSize(null);
    journal.dispose();
  });
  testWidgets('desktop objectives share a row and search immediately reveals results', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1440, 1000));
    final journal = FoodJournal();
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: EatNowPage(journal: journal, pantry: const [], openRecipe: (_) {}))));
    final first = tester.getTopLeft(find.widgetWithText(ChoiceChip, 'Para mí'));
    final last = tester.getTopLeft(find.widgetWithText(ChoiceChip, 'Cocinar rápido'));
    expect(first.dy, last.dy);
    expect(last.dx - first.dx, greaterThan(700));
    expect(tester.getTopLeft(find.byType(TextField)).dy, lessThan(first.dy));
    await tester.enterText(find.byType(TextField), 'tostada');
    await tester.pumpAndSettle();
    expect(find.text('Resultados de búsqueda'), findsOneWidget);
    expect(find.text('HOY ME APETECE'), findsNothing);
    expect(find.text('Tostada mediterránea de jamón y tomate'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.binding.setSurfaceSize(null);
    journal.dispose();
  });
}
