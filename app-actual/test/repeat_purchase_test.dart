import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sobremesa/main.dart';

void main() {
  testWidgets('rebuys a consumed purchase as a fresh lot in one tap', (
    tester,
  ) async {
    final original = PantryItem(
      'Limones',
      store: 'consum',
      amount: 4,
      group: PantryGroup.produce,
      bought: DateTime(2025),
      expiry: DateTime(2025, 1, 5),
    );
    SharedPreferences.setMockInitialValues({
      'sobremesa.pantry.v1': jsonEncode({
        'items': [],
        'history': [original],
      }),
    });
    await tester.pumpWidget(const SobremesaApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Almacén'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.widgetWithText(ActionChip, 'Limones · Consum · 4 ud'),
    );
    await tester.pumpAndSettle();
    final prefs = await SharedPreferences.getInstance();
    final data = jsonDecode(prefs.getString('sobremesa.pantry.v1')!);
    final item = PantryItem.fromJson(data['items'].single);
    expect(item.stock, '4 ud');
    expect(item.store, 'consum');
    expect(DateUtils.isSameDay(item.bought, DateTime.now()), isTrue);
    expect(item.expiry, isNull);
    expect(data['history'], hasLength(1));
  });
}
