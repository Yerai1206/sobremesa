import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sobremesa/main.dart';

void main() {
  testWidgets(
    'assistant remembers diners and minutes and allows cancelling a purchase',
    (t) async {
      SharedPreferences.setMockInitialValues({});
      await t.pumpWidget(const SobremesaApp());
      await t.pumpAndSettle();
      final button = find.text('Asistente Sobremesa');
      await t.ensureVisible(button);
      await t.tap(button);
      await t.pumpAndSettle();
      await t.tap(find.text('Conversar con Sobremesa'));
      await t.pumpAndSettle();
      Future<void> send(String text) async {
        await t.enterText(find.byType(TextField), text);
        await t.tap(find.byTooltip('Enviar'));
        await t.pumpAndSettle();
      }

      await send('Somos 3 y tenemos 90 minutos');
      expect(find.textContaining('3 raciones ·'), findsOneWidget);
      await send('Otra receta');
      expect(find.textContaining('3 raciones ·'), findsWidgets);
      await send('Añade arroz a la lista de compra');
      expect(find.text('Confirmar cambio'), findsOneWidget);
      await t.tap(find.text('Cancelar'));
      await t.pumpAndSettle();
      expect(find.text('Acción cancelada.'), findsOneWidget);
      final j = FoodJournal();
      await j.load();
      expect(j.retailBasket, isEmpty);
      j.dispose();
      await t.pumpWidget(const SizedBox.shrink());
    },
  );
}
