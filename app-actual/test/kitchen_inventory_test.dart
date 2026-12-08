import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sobremesa/main.dart';

void main() {
  test('Un consumo parcial conserva las fechas, el mínimo y la ubicación', () {
    final original = PantryItem(
      'Arroz',
      location: 'Armario',
      amount: 1.2,
      unit: 'kg',
      minimum: 0.5,
      opened: DateTime(2026, 1, 1),
      bestBefore: true,
      expiry: DateTime(2027),
    );
    final lot = PantryItem.fromJson(
      jsonDecode(jsonEncode(original.withAmount(0.8))),
    );
    expect(lot.location, 'Armario');
    expect(lot.bestBefore, true);
    expect(lot.opened, original.opened);
    expect(lot.minimum, 0.5);
    expect(lot.amount, 0.8);
  });
  testWidgets('Confirmar el ticket guarda lotes y gasto una sola vez', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'sobremesa.pantry.v1': '[]'});
    await tester.pumpWidget(const SobremesaApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nevera'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Leer ticket'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Introducir a mano'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Supermercado'),
      'Tienda',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Líneas del ticket'),
      '2 x Arroz 3,00\nDescuento -0,20\nTOTAL 2,80',
    );
    await tester.pumpAndSettle();
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('sobremesa.pantry.v1'), '[]');
    expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton,'Confirmar compra')).onPressed,isNotNull);
    await tester.tap(find.text('Confirmar compra'));
    await tester.pumpAndSettle();
    final data = jsonDecode(prefs.getString('sobremesa.pantry.v1')!);
    expect(data['items'].single['name'], 'Arroz');
    expect(data['items'].single['amount'], 2);
    expect(data['ledger'].single['cents'], 280);
  });
}
