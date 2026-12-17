import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sobremesa/main.dart';
import 'package:sobremesa/data/product_catalog.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    '10 000 lotes conservan las cantidades para una y cincuenta raciones',
    () {
      final stock = PantryBalance(
        List.generate(
          10000,
          (_) => const PantryItem('Arroz', amount: 0.001, unit: 'kg'),
        ),
      );
      const recipe = Recipe(
        id: 'arroz',
        name: 'Arroz',
        kind: MealKind.comida,
        servings: 1,
        ingredients: [Ingredient('Arroz', 210, 120)],
        steps: '',
      );
      expect(stock.missing(recipe, 1), isEmpty);
      expect(stock.missing(recipe, 50), {'arroz': 500});
      expect(stock.purchaseCost(recipe, 50, {'arroz': 0.2}), 1);
      expect(stock.purchaseCost(recipe, 50, {}), isNull);
    },
  );
  test('el catálogo comparte la consulta lenta y conserva la ficha durante un corte', () async {
    int calls = 0;
    final reply = Completer<http.Response>();
    final url = Uri.https('example.test', '/producto');
    final catalog = ProductCatalog((_) {
      calls++;
      return calls == 1
          ? reply.future
          : Future.error(StateError('sin conexión'));
    });
    final first = catalog.read(url), second = catalog.read(url);
    reply.complete(http.Response('{"nombre":"Arroz"}', 200));
    expect(await first, await second);
    expect((await catalog.read(url))['nombre'], 'Arroz');
    expect(calls, 1);
  });
  test('una consulta que agota el plazo se puede reintentar', () async {
    int calls = 0;
    final url = Uri.https('example.test', '/producto');
    final catalog = ProductCatalog(
      (_) async => ++calls == 1
          ? Completer<http.Response>().future
          : http.Response('{}', 200),
      timeout: const Duration(milliseconds: 10),
    );
    await expectLater(catalog.read(url), throwsA(isA<TimeoutException>()));
    expect(await catalog.read(url), isEmpty);
  });
  test('un diario dañado se recupera desde la revisión anterior', () async {
    SharedPreferences.setMockInitialValues({});
    final j = FoodJournal();
    await j.load();
    await j.rename('Luna');
    await j.rename('Mar');
    final p = await SharedPreferences.getInstance();
    await p.setString('sobremesa.nutrition.v1', '{');
    final reopened = FoodJournal();
    await reopened.load();
    expect(reopened.readFailed, isTrue);
    expect(await reopened.restorePreviousJournal(), isTrue);
    expect(reopened.displayName, 'Luna');
    reopened.dispose();
    j.dispose();
  });
}
