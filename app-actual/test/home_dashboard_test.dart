import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sobremesa/main.dart';

void main() {
  testWidgets('Inicio conserva el orden y las tarjetas ocultas al reabrir', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    Future<void> tap(Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }
    await tester.pumpWidget(const SobremesaApp());
    await tester.pumpAndSettle();
    await tap(find.text('Personalizar inicio'));
    await tap(find.byTooltip('Subir Presupuesto restante'));
    await tap(find.bySemanticsLabel('Mostrar Lista de compra'));
    await tap(find.text('Guardar'));
    await tester.pumpWidget(const SizedBox.shrink());
    SharedPreferences.resetStatic();
    await tester.pumpWidget(const SobremesaApp());
    await tester.pumpAndSettle();
    expect(find.text('Lista de compra'), findsNothing);
    expect(tester.getTopLeft(find.text('Presupuesto restante')).dy, lessThan(tester.getTopLeft(find.text('Para cocinar hoy')).dy));
  });
}
