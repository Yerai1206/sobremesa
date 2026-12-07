import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sobremesa/main.dart';

void main() {
  testWidgets('Compra incorpora un producto del CSV con su precio histórico', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(1000, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const SobremesaApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Compra').last);
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    final field = find.widgetWithText(TextField, 'Buscar producto');
    await tester.ensureVisible(field);
    await tester.enterText(field, 'Chocolate líquido a la taza Hacendado');
    await tester.pumpAndSettle();
    final card = find.byKey(const ValueKey('mercadona-10005'));
    await tester.ensureVisible(card);
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(of:card,matching:find.text('Añadir')));
    await tester.pumpAndSettle();
    final prefs = await SharedPreferences.getInstance();
    final data = jsonDecode(prefs.getString('sobremesa.nutrition.v1')!);
    expect(data['retailBasket']['mercadona-10005'], 1);
    expect(
      data['retailOffers']['mercadona/mercadona-10005']['date'],
      '2025-11-06',
    );
    expect(data['retailOffers']['mercadona/mercadona-10005']['cents'], 235);
    expect(Recipe.examples.where((r) => r.id.startsWith('rg-')).length, 17);
  });
}
