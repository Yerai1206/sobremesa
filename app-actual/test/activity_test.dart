import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sobremesa/main.dart';

void main() {
  testWidgets(
    'monthly report counts receipt and meal expense once and remembers disabled goals',
    (t) async {
      final day = DateTime.now().toIso8601String().substring(0, 10);
      SharedPreferences.setMockInitialValues({
        'sobremesa.table.v1': jsonEncode({
          'history': [
            {
              'day': day,
              'name': 'Arroz',
              'n': 2,
              'mode': 'Cocinar en casa',
              'spent': 400,
            },
          ],
        }),
        'sobremesa.pantry.v1': jsonEncode({
          'items': [],
          'ledger': [
            {
              'type': 'ticket',
              'date': day,
              'store': 'Mercado',
              'cents': 700,
              'rows': [],
            },
            {
              'type': 'cookedCost',
              'date': day,
              'name': 'Patata',
              'cents': 200,
              'amount': '200 g',
            },
          ],
        }),
      });
      await t.binding.setSurfaceSize(const Size(900, 1600));
      addTearDown(() => t.binding.setSurfaceSize(null));
      await t.pumpWidget(const SobremesaApp());
      await t.pumpAndSettle();
      Future<void> tap(String s) async {
        final f = find.text(s);
        await t.ensureVisible(f);
        await t.tap(f);
        await t.pumpAndSettle();
      }

      await tap('Mi actividad');
      await tap('Estadísticas e informes');
      expect(find.textContaining('11,00'), findsWidgets);
      await t.pageBack();
      await t.pumpAndSettle();
      await tap('Hábitos y resumen anual');
      await tap('Activar logros y retos');
      expect(find.text('Pequeño chef'), findsNothing);
      expect(
        (await SharedPreferences.getInstance()).getBool(
          'sobremesa.habits.enabled',
        ),
        false,
      );
      await t.pumpWidget(const SizedBox.shrink());
    },
  );
}
