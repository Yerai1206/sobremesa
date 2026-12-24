import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sobremesa/main.dart';

void main() {
  testWidgets('Inicio conserva el orden y las tarjetas ocultas al reabrir', (
    tester,
  ) async {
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
    expect(
      tester.getTopLeft(find.text('Presupuesto restante')).dy,
      lessThan(tester.getTopLeft(find.text('Para cocinar hoy')).dy),
    );
  });
  testWidgets(
    'Inicio alinea la cabecera y mantiene la cuadrícula en escritorio',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.binding.setSurfaceSize(const Size(1600, 1100));
      await tester.pumpWidget(const SobremesaApp());
      await tester.pumpAndSettle();
      Rect card(String label) =>
          tester.getRect(find.widgetWithText(Card, label).first);
      final banner = card('Personalizar mi mesa');
      expect(banner.width, 1120);
      expect(
        tester.getRect(find.widgetWithText(OutlinedButton, 'Buscar')).left,
        banner.left,
      );
      expect(
        tester.getRect(find.byType(PopupMenuButton<ThemeMode>)).right,
        banner.right,
      );
      final budget = card('Presupuesto restante');
      final diners = card('Comensales de hoy');
      final ideas = card('¿Qué puedo cocinar?');
      final basket = card('Lista de compra');
      expect(budget.left, banner.left);
      expect(diners.right, banner.right);
      expect(diners.left - budget.right, 16);
      expect(ideas.top - budget.bottom, 16);
      expect(basket.top, ideas.top);
      expect({budget.size, diners.size, ideas.size, basket.size}, hasLength(1));
    },
  );
}
