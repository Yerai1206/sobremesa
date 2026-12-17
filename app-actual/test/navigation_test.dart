import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sobremesa/main.dart';

void main() {
  testWidgets('Las secciones principales admiten letra grande en cuatro tamaños', (tester) async {
    SharedPreferences.setMockInitialValues({'sobremesa.largeText': true});
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const SobremesaApp());
    for (final size in [const Size(320, 740), const Size(430, 932), const Size(820, 1024), const Size(1440, 900)]) {
      await tester.binding.setSurfaceSize(size);
      await tester.pumpAndSettle();
      for (final label in ['Menú', 'Nevera', 'Compra', 'Perfil', 'Inicio']) {
        await tester.tap(find.text(label).last);
        await tester.pumpAndSettle();
        if (label == 'Menú') {
          for (final tab in ['Planificar', 'Menú semanal', 'Recetas']) {
            final chip = find.widgetWithText(ChoiceChip, tab);
            await tester.ensureVisible(chip);
            await tester.tap(chip);
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 350));
            expect(tester.widget<ChoiceChip>(chip).selected, isTrue);
            if (tab == 'Menú semanal') expect(find.byTooltip('Periodo anterior'), findsOneWidget);
          }
        }
      }
    }
  });

  testWidgets('Conserva el desplazamiento al cambiar de sección y de anchura', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const SobremesaApp());
    await tester.pumpAndSettle();
    final list = find
        .descendant(
          of: find.byType(HomePage),
          matching: find.byType(Scrollable),
        )
        .first;
    await tester.drag(list, const Offset(0, -400));
    await tester.pumpAndSettle();
    final position = tester.state<ScrollableState>(list).position.pixels;
    expect(position, greaterThan(0));
    await tester.fling(find.byType(NavigationBar), const Offset(-160, 0), 650);
    await tester.pumpAndSettle();
    expect(find.widgetWithText(ChoiceChip, 'Recetas'), findsOneWidget);
    await tester.tap(find.text('Inicio'));
    await tester.pumpAndSettle();
    expect(tester.state<ScrollableState>(list).position.pixels, position);
    for (final width in [820.0, 1440.0]) {
      await tester.binding.setSurfaceSize(Size(width, 900));
      await tester.pumpAndSettle();
      expect(
        tester.widget<NavigationRail>(find.byType(NavigationRail)).extended,
        width >= 1280,
      );
      expect(tester.state<ScrollableState>(list).position.pixels, position);
    }
  });

  testWidgets('Busca recetas y abre el asistente desde su ficha', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(320, 740));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const SobremesaApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Buscar'));
    await tester.pumpAndSettle();
    final input = find.widgetWithText(
      TextField,
      'Apartado, receta o ingrediente',
    );
    await tester.enterText(input, 'xyzxyz');
    await tester.pumpAndSettle();
    expect(find.text('Sin resultados'), findsOneWidget);
    await tester.enterText(input, 'salmon');
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(of: find.byType(BottomSheet), matching: find.byType(ListTile)).first);
    await tester.pumpAndSettle();
    expect(find.byType(RecipeDetailPage), findsOneWidget);
    await tester.tap(find.text('Asistente Sobremesa'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Revisar mi nevera'));
    await tester.pumpAndSettle();
    expect(find.text('Tu despensa, siempre a mano'), findsOneWidget);
    await tester.tap(find.text('Perfil'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Letra grande'));
    await tester.pumpAndSettle();
    expect(
      MediaQuery.textScalerOf(tester.element(find.byType(ProfilePage)))
          .scale(16),
      greaterThan(20),
    );
    expect(
      (await SharedPreferences.getInstance()).getBool('sobremesa.largeText'),
      isTrue,
    );
  });
}
