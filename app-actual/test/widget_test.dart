import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:sobremesa/main.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('shows the home and all five primary destinations', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const SobremesaApp());
    await tester.pumpAndSettle();

    expect(find.text('¿Qué cocinamos hoy?'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Para cocinar hoy'), 150,
      scrollable: find.descendant(of: find.byType(HomePage), matching: find.byType(Scrollable)).first);
    expect(find.text('Para cocinar hoy'), findsOneWidget);

    await tester.tap(find.text('Nevera'));
    await tester.pumpAndSettle();
    expect(find.text('Tu despensa, siempre a mano'), findsOneWidget);

    await tester.tap(find.text('Menú'));
    await tester.pumpAndSettle();
    expect(find.text('SmartBalance te recomienda'), findsOneWidget);

    await tester.tap(find.text('Menú'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, 'Planificar'));
    await tester.pumpAndSettle();
    expect(find.text('Organiza la semana sin complicarte'), findsOneWidget);

    await tester.tap(find.text('Perfil'));
    await tester.pumpAndSettle();
    expect(find.text('Mi perfil'), findsOneWidget);
  });

  testWidgets('adds and removes an item from the pantry', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const SobremesaApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nevera'));
    await tester.pumpAndSettle();

    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Alimento'),
      'Tomates cherry',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Notas (opcional)'),
      '1 bandeja',
    );
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Añadir'),
      ),
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Tomates cherry'),
      160,
      scrollable: find
          .descendant(
            of: find.byKey(const ValueKey('pantry-list')),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pumpAndSettle();
    expect(find.text('Tomates cherry'), findsOneWidget);
    expect(find.text('1 bandeja'), findsOneWidget);

    final spinachTile = find.ancestor(
      of: find.text('Espinacas frescas'),
      matching: find.byType(ListTile),
    );
    expect(spinachTile, findsOneWidget);

    final deleteButton = find.descendant(
      of: spinachTile,
      matching: find.byTooltip('Eliminar'),
    );
    await tester.ensureVisible(deleteButton);
    await tester.pumpAndSettle();
    await tester.tap(deleteButton);
    await tester.pumpAndSettle();
    expect(find.text('Espinacas frescas'), findsNothing);
  });

  testWidgets('adds a meal to the planner', (WidgetTester tester) async {
    await tester.pumpWidget(const SobremesaApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Menú'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, 'Planificar'));
    await tester.pumpAndSettle();

    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    final recipeField = find.text('Receta del menú · Receta libre');
    await tester.tap(recipeField);
    await tester.pumpAndSettle();
    final search = find.widgetWithText(TextField, 'Buscar receta');
    await tester.enterText(search, 'zzzzzzz');
    await tester.pumpAndSettle();
    expect(find.text('No se encontraron recetas'), findsOneWidget);
    await tester.enterText(search, 'receta libre');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Receta libre'));
    await tester.pumpAndSettle();
    expect(recipeField, findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'Ensalada familiar');
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Guardar'),
      ),
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(find.text('Ensalada familiar'), 250,
      scrollable: find.descendant(of: find.byType(PlannerPage), matching: find.byType(Scrollable)).first);
    expect(find.text('Ensalada familiar'), findsOneWidget);
    expect(find.text('Hora por definir'), findsOneWidget);
  });

  testWidgets(
    'creates and edits a recipe, then records its energy after reopening',
    (tester) async {
      await tester.pumpWidget(const SobremesaApp());
      await tester.pumpAndSettle();

      await tester.tap(find.text('Menú'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Nueva receta'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Nueva receta'));
      await tester.pumpAndSettle();

      Future<void> enter(String label, String value) async {
        final field = find.widgetWithText(TextFormField, label);
        await tester.ensureVisible(field);
        await tester.pumpAndSettle();
        await tester.enterText(field, value);
        await tester.pump();
      }

      await enter('Nombre de la receta', 'Avena de prueba');
      await enter('Ingrediente', 'Avena');
      await enter('Cantidad (g)', '200');
      await enter('kcal por 100 g', '400');
      expect(
        find.text('800 kcal en total · 200 kcal por ración'),
        findsOneWidget,
      );
      await tester.tap(find.text('Guardar receta'));
      await tester.pumpAndSettle();

      Future<void> openSavedRecipe() async {
        await tester.ensureVisible(find.text('Mis recetas'));
        await tester.tap(find.text('Mis recetas'));
        await tester.pumpAndSettle();
        final recipe = find.text('Avena de prueba').last;
        await tester.ensureVisible(recipe);
        await tester.pumpAndSettle();
        await tester.tap(recipe);
        await tester.pumpAndSettle();
      }

      await openSavedRecipe();
      await tester.tap(find.byTooltip('Editar receta'));
      await tester.pumpAndSettle();
      await enter('Cantidad (g)', '100,5');
      expect(
        find.text('402 kcal en total · 101 kcal por ración'),
        findsOneWidget,
      );
      await tester.tap(find.text('Guardar receta'));
      await tester.pumpAndSettle();

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      SharedPreferences.resetStatic();
      await tester.pumpWidget(const SobremesaApp());
      await tester.pumpAndSettle();
      await tester.tap(find.text('Menú'));
      await tester.pumpAndSettle();
      await openSavedRecipe();
      expect(
        find.text('Comida · 4 raciones · 101 kcal por ración'),
        findsOneWidget,
      );

      final preparationTab = find.widgetWithText(ChoiceChip, 'Preparación');
      if (preparationTab.evaluate().isNotEmpty) {
        await tester.ensureVisible(preparationTab);
        await tester.tap(preparationTab);
        await tester.pumpAndSettle();
      }
      await tester.scrollUntilVisible(find.text('Comparar supermercados'), 240,
        scrollable: find.descendant(of: find.byType(RecipeDetailPage), matching: find.byType(Scrollable)).first);

      await tester.pumpAndSettle();
      await tester.tap(find.text('Comparar supermercados'));
      await tester.pumpAndSettle();

      Future<void> addPrice(String store, String weight, String price) async {
        await tester.tap(find.text('Añadir precio'));
        await tester.pumpAndSettle();
        await enter('Supermercado o sucursal', store);
        await enter('Peso del envase (g)', weight);
        await enter('Precio del envase (€)', price);
        await tester.tap(find.text('Guardar precio'));
        await tester.pumpAndSettle();
      }

      await addPrice('Tienda A', '100', '1,50');
      await addPrice('Tienda B', '200', '2,50');
      expect(find.text('3,00 € · total'), findsOneWidget);
      expect(find.text('2,50 € · total'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('Tienda B')).dy,
        lessThan(tester.getTopLeft(find.text('Tienda A')).dy),
      );
      await tester.pageBack();
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(find.text('Registrar comida consumida'), 240,
        scrollable: find.descendant(of: find.byType(RecipeDetailPage), matching: find.byType(Scrollable)).first);

      await tester.pumpAndSettle();
      await tester.tap(find.text('Registrar comida consumida'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Registrar hoy'));
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Inicio'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Calorías de hoy'),
        240,
        scrollable: find.descendant(
          of: find.byType(HomePage),
          matching: find.byType(Scrollable),
        ).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Calorías de hoy'));
      await tester.pumpAndSettle();
      expect(find.text('101 kcal consumidas'), findsOneWidget);
    },
  );

  testWidgets(
    'updates recommendations after changing the energy target and ingredient filters',
    (tester) async {
      await tester.pumpWidget(const SobremesaApp());
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('Calorías de hoy'),
        240,
        scrollable: find.descendant(
          of: find.byType(HomePage),
          matching: find.byType(Scrollable),
        ).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Calorías de hoy'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Fijar objetivo'));
      await tester.pumpAndSettle();
      // Keep every recipe above the test target, including fruit snacks.
      await tester.enterText(find.byType(TextField), '1');
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();
      expect(find.text('Objetivo diario · 1 kcal'), findsOneWidget);

      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Menú'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Supera las calorías que te quedan'),
        findsWidgets,
      );

      final filter = find.text('Filtrar ingredientes');
      await tester.ensureVisible(filter);
      await tester.pumpAndSettle();
      await tester.tap(filter);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(TextField),
        ),
        Recipe.examples
            .expand((r) => r.ingredients)
            .map((i) => i.name)
            .toSet()
            .join(', '),
      );
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();
      expect(
        find.text('Ninguna receta coincide con tus ingredientes excluidos.'),
        findsOneWidget,
      );
      expect(
        find.textContaining('Supera las calorías que te quedan'),
        findsNothing,
      );
    },
  );

  testWidgets('compares the same grocery basket with published prices', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const SobremesaApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Compra'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'Supermercados'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'leche entera');
    await tester.pumpAndSettle();
    final product = find.text('Leche entera');
    await tester.ensureVisible(product);
    await tester.pumpAndSettle();
    await tester.tap(product);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cesta (1)'));
    await tester.pumpAndSettle();
    final selected = find.widgetWithText(ListTile, 'Leche entera');
    await tester.ensureVisible(selected);
    await tester.pumpAndSettle();
    await tester.tap(selected);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      ),
      '2',
    );
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    expect(find.text('2 L'), findsOneWidget);
    expect(find.text('bonÀrea'), findsOneWidget);
    expect(find.text('1,92 € · cesta completa'), findsOneWidget);
    expect(find.text('1,98 € · cesta completa'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    SharedPreferences.resetStatic();
    await tester.binding.setSurfaceSize(const Size(1280, 850));
    await tester.pumpWidget(const SobremesaApp());
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('top-destinations')), findsOneWidget);
    await tester.tap(find.text('Comparar supermercados'));
    await tester.pumpAndSettle();
    expect(find.text('Tu cesta'), findsOneWidget);
    expect(find.text('2 L'), findsOneWidget);
  });

  testWidgets('weighs a product with tare and compares its supermarket label', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const SobremesaApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Comparar supermercados'));
    await tester.pumpAndSettle();

    Future<void> tapVisible(Finder target) async {
      await Scrollable.ensureVisible(tester.element(target), alignment: .5);
      await tester.pumpAndSettle();
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    Future<void> fill(String label, String value) async {
      final field = find.widgetWithText(TextFormField, label);
      await tester.ensureVisible(field);
      await tester.pumpAndSettle();
      await tester.enterText(field, value);
      await tester.pumpAndSettle();
    }

    await tester.enterText(find.byType(TextField), 'aguacate');
    await tester.pumpAndSettle();
    await tapVisible(find.text('Aguacate'));
    await tapVisible(find.text('Cesta (1)'));
    await tapVisible(find.byTooltip('Editar cantidad de Aguacate'));
    await tapVisible(find.text('kg'));
    await tapVisible(find.text('g').last);
    await tapVisible(find.text('Descontar el recipiente (tara)'));
    await fill('Peso con recipiente (g)', '350');
    await fill('Peso del recipiente (g)', '50');
    expect(find.text('Cantidad neta · 300 g'), findsOneWidget);
    await tapVisible(find.text('Guardar'));

    await tapVisible(find.byTooltip('Opciones de Aguacate'));
    await tapVisible(find.text('Precios y macros por tienda'));
    await fill('Marca o variedad', 'Aguacate de prueba');
    await fill('Cantidad del envase (g)', '500');
    await fill('Precio del envase (€)', '2,50');
    await fill('Energía (kcal)', '100');
    await fill('Proteína (g)', '2');
    await fill('Hidratos (g)', '3');
    await fill('Grasa (g)', '8');
    await tapVisible(find.text('Guardar ficha de tienda'));
    expect(find.text('1,50 € · cesta completa'), findsOneWidget);
    await tapVisible(find.byTooltip('Opciones de Aguacate'));
    await tapVisible(find.text('Precios y macros por tienda'));
    expect(
      find.textContaining('300 kcal · P 6 g · HC 9 g · G 24 g'),
      findsOneWidget,
    );
    expect(find.textContaining('2,50 € por envase'), findsOneWidget);
  });

  testWidgets('adds eggs by the dozen and keeps a custom food in the basket', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const SobremesaApp());
    await tester.pumpAndSettle();

    Future<void> tapVisible(Finder target) async {
      await Scrollable.ensureVisible(tester.element(target), alignment: .5);
      await tester.pumpAndSettle();
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    await tapVisible(find.text('Comparar supermercados'));
    await tester.enterText(find.byType(TextField), 'huevos');
    await tester.pumpAndSettle();
    await tapVisible(find.text('Huevos'));
    await tapVisible(find.text('Cesta (1)'));
    expect(find.text('Media docena · 6 huevos'), findsOneWidget);
    await tapVisible(find.widgetWithText(ListTile, 'Huevos'));
    await tapVisible(find.text('1 docena (12)'));
    await tapVisible(find.text('Guardar'));
    expect(find.text('1 docena · 12 huevos'), findsOneWidget);
    await tapVisible(find.text('Productos'));
    await tapVisible(find.text('Nuevo alimento'));
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Nombre del alimento'),
      'Puré de castaña',
    );
    await tapVisible(find.text('Guardar alimento'));
    expect(find.widgetWithText(ListTile, 'Puré de castaña'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    SharedPreferences.resetStatic();
    await tester.pumpWidget(const SobremesaApp());
    await tester.pumpAndSettle();
    await tapVisible(find.text('Comparar supermercados'));
    await tapVisible(find.text('Cesta (2)'));
    expect(find.text('1 docena · 12 huevos'), findsOneWidget);
    expect(find.widgetWithText(ListTile, 'Puré de castaña'), findsOneWidget);
  });

  testWidgets(
    'edits a scheduled meal and exposes calendar and invitation actions',
    (tester) async {
      final start = DateTime.now().add(const Duration(hours: 3));
      SharedPreferences.setMockInitialValues({
        'sobremesa.meals.v1': jsonEncode([
          {
            'id': 'planned-test',
            'title': 'Cena con amigos',
            'start': start.toIso8601String(),
            'description': 'Pasta casera',
            'guests': 'Lucía',
            'detail': '20:00',
            'reminder': '30',
          },
        ]),
      });
      await tester.pumpWidget(const SobremesaApp());
      await tester.pumpAndSettle();
      await tester.tap(find.text('Menú'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ChoiceChip, 'Planificar'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Pasta casera'), 200,
        scrollable: find.descendant(of: find.byType(PlannerPage), matching: find.byType(Scrollable)).first,
      );
      expect(find.text('Pasta casera'), findsOneWidget);
      await tester.tap(find.widgetWithText(ListTile, 'Pasta casera'));
      await tester.pumpAndSettle();
      final description = find.widgetWithText(
        TextFormField,
        'Descripción o menú',
      );
      await tester.ensureVisible(description);
      await tester.enterText(description, 'Menú de temporada');
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();
      expect(find.text('Menú de temporada'), findsOneWidget);
      await Scrollable.ensureVisible(tester.element(find.byTooltip('Opciones de la comida')), alignment: .5);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Opciones de la comida'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Invitar y añadir al calendario'));
      await tester.pumpAndSettle();
      expect(find.text('Copiar enlace de invitación'), findsOneWidget);
      expect(find.text('Invitados · Lucía'), findsOneWidget);
    },
  );

  testWidgets(
    'keeps partially consumed stock after reopening',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        'sobremesa.pantry.v1': jsonEncode([
          {'name': 'Manzana', 'amount': 500, 'unit': 'g', 'group': 'produce'},
          {'name': 'Pasta guardada', 'detail': '2 paquetes'},
        ]),
      });
      Future<void> open() async {
        await tester.pumpWidget(const SobremesaApp());
        await tester.pumpAndSettle();
      }

      await open();
      await tester.tap(find.text('Nevera'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('2 paquetes'),
        160,
        scrollable: find
            .descendant(
              of: find.byKey(const ValueKey('pantry-list')),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(find.text('2 paquetes'), findsOneWidget);
      await tester.ensureVisible(find.text('Fruta y verdura'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Fruta y verdura'));
      await tester.pumpAndSettle();
      expect(find.text('Pasta guardada'), findsNothing);
      await tester.ensureVisible(find.byTooltip('Consumir'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Consumir'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Cantidad consumida (g)'),
        '150',
      );
      await tester.tap(find.text('Registrar'));
      await tester.pumpAndSettle();
      expect(find.text('350 g'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      SharedPreferences.resetStatic();
      await open();
      await tester.tap(find.text('Nevera'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('350 g'),
        160,
        scrollable: find
            .descendant(
              of: find.byKey(const ValueKey('pantry-list')),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(find.text('350 g'), findsOneWidget);
    },
  );

  testWidgets(
    'classifies a new purchase and evaluates a reference food for the chosen plan',
    (tester) async {
      SharedPreferences.setMockInitialValues({'sobremesa.pantry.v1': '[]'});
      await tester.pumpWidget(const SobremesaApp());
      await tester.pumpAndSettle();
      await tester.tap(find.text('Perfil'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Mis objetivos'), 200,
        scrollable: find.descendant(of: find.byType(ProfilePage), matching: find.byType(Scrollable)).first,
      );
      await tester.tap(find.text('Mis objetivos'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mantenimiento'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Definición').last);
      await tester.pumpAndSettle();
      expect(find.text('Definición'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Nevera'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(FloatingActionButton));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Alimento'),
        'Pechuga de pollo',
      );
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Carne y aves'),
        ),
        findsOneWidget,
      );
      expect(find.textContaining('Recordatorio de revisión'), findsOneWidget);
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Añadir'),
        ),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.textContaining('Compra ·'),
        150,
        scrollable: find
            .descendant(
              of: find.byKey(const ValueKey('pantry-list')),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(find.textContaining('Compra ·'), findsOneWidget);
      expect(find.textContaining('· estimado'), findsOneWidget);
      final grade = find.text('Nutrición A+');
      await tester.ensureVisible(grade);
      await tester.pumpAndSettle();
      await tester.tap(grade);
      await tester.pumpAndSettle();
      expect(find.text('Definición'), findsOneWidget);
      expect(
        find.text('Buena relación de proteína por caloría para tu plan.'),
        findsOneWidget,
      );
    },
  );
}
