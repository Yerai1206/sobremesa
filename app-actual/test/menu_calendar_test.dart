import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sobremesa/main.dart';

void main() {
  testWidgets(
    'Conserva el bloqueo, la semana favorita y los días fuera al regenerar el mes',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      await tester.binding.setSurfaceSize(const Size(1280, 1100));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      Future<void> tap(Finder item) async {
        await tester.ensureVisible(item);
        await tester.pumpAndSettle();
        await tester.tap(item);
        await tester.pumpAndSettle();
      }

      await tester.pumpWidget(const SobremesaApp());
      await tester.pumpAndSettle();
      await tap(find.text('Menú').last);
      await tap(find.widgetWithText(ChoiceChip, 'Menú semanal'));
      final prefs = await SharedPreferences.getInstance();
      Map data() => jsonDecode(prefs.getString('sobremesa.menu.calendar.v1')!);
      expect((data()['days'] as Map).length, 7);
      await tap(find.byTooltip('Opciones de Desayuno'));
      await tap(find.text('Bloquear receta'));
      final key = (data()['days'] as Map).entries
          .singleWhere((e) => (e.value['locks'] as List).isNotEmpty)
          .key;
      final breakfast = data()['days'][key]['dishes']['desayuno'];
      await tap(find.text('Regenerar menú'));
      expect(data()['days'][key]['dishes']['desayuno'], breakfast);
      await tap(find.byTooltip('Guardar semana favorita'));
      expect((data()['favorites'] as Map).length, 1);
      await tap(find.text('Comemos fuera'));
      await tap(find.text('Mes'));
      await tap(find.text('Regenerar menú'));
      final date = DateTime.parse(key);
      expect(
        (data()['days'] as Map).length,
        greaterThanOrEqualTo(DateTime(date.year, date.month + 1, 0).day),
      );
      expect(data()['days'][key]['outside'], true);
      expect(data()['days'][key]['dishes']['desayuno'], breakfast);
    },
  );
}
