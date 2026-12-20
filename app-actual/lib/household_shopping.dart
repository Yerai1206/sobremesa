part of 'main.dart';

double? _shoppingRate(
  FoodJournal journal,
  _MenuCalendarState menu,
  String name,
) {
  final key = _normalize(name);
  final own = journal.prices
      .where((p) => p.ingredient == key && p.grams > 0)
      .lastOrNull;
  return own == null
      ? menu.rates[key] ?? menu.groupRates[_suggestPantryGroup(name)]
      : own.cents * 10 / own.grams;
}

Map<String, dynamic> _shoppingSnapshot(
  String tab,
  FoodJournal journal,
  _PantryPageState pantry,
  _MenuCalendarState menu,
) {
  final grams = <String, double>{},
      stock = <String, double>{},
      names = <String, String>{};
  final dishes = <Map<String, dynamic>>[];
  for (final lot in pantry._items.where(
    (i) => (i.daysLeft ?? 0) >= 0 && ['kg', 'g'].contains(i.unit),
  )) {
    final key = _normalize(lot.name);
    stock[key] =
        (stock[key] ?? 0) + (lot.amount ?? 0) * (lot.unit == 'kg' ? 1000 : 1);
  }
  for (final date in menu.period) {
    final day = menu.days[_dayKey(date)];
    if (day == null || day.outside) continue;
    final people = menu.count(date, day);
    if (people <= 0) continue;
    for (final entry in day.dishes.entries) {
      final recipe = menu.recipes[entry.value];
      if (recipe == null) continue;
      for (final i in recipe.ingredients) {
        final k = _normalize(i.name);
        names[k] = i.name;
        grams[k] = (grams[k] ?? 0) + i.grams * people / recipe.servings;
      }
      final cost = menu.costs[recipe.id];
      final alternatives =
          menu.recipes.values
              .where(
                (r) =>
                    r.kind == recipe.kind &&
                    cost != null &&
                    (menu.costs[r.id] ?? double.infinity) < cost,
              )
              .toList()
            ..sort((a, b) => menu.costs[a.id]!.compareTo(menu.costs[b.id]!));
      final alt = alternatives.firstOrNull;
      dishes.add({
        'date': _dayKey(date),
        'slot': entry.key,
        'id': recipe.id,
        'name': recipe.name,
        'people': people,
        'cost': cost,
        'locked': day.locks.contains(entry.key),
        if (alt != null)
          'alternative': {
            'id': alt.id,
            'name': alt.name,
            'cost': menu.costs[alt.id],
          },
      });
    }
  }
  final prefs = journal._preferences!;
  return {
    'accountScope': prefs.scope,
    'tab': tab,
    'period': menu.periodTitle,
    'profile': journal.kitchenProfile,
    'household': journal.household,
    'name': journal.displayName,
    'dishes': dishes,
    'menuStart': _dayKey(menu.period.first),
    'menuEnd': _dayKey(menu.period.last),
    'ledger': pantry.ledger,
    'manualPrices': journal.prices.map((p) => p.toJson()).toList(),
    'preferredStores': [for (final id in journal.stores) _retailStores[id] ?? id],
    'manual': {
      for (final k in prefs.getKeys().where(
        (k) => k.startsWith('sobremesa.home.spent.'),
      ))
        k: prefs.getInt(k),
    },
    'ingredients': [
      for (final k in grams.keys)
        if (grams[k]! > (stock[k] ?? 0))
          {
            'name': names[k],
            'quantity': grams[k]! - (stock[k] ?? 0),
            'unit': 'g',
            'section': _suggestPantryGroup(names[k]!).label,
            'rate': _shoppingRate(journal, menu, names[k]!),
            if (journal.prices
                    .where((p) => p.ingredient == k && p.grams > 0)
                    .lastOrNull
                case final StorePrice price)
              'pack': price.grams,
          },
    ],
  };
}

Future<void> _shoppingWorkspace(
  BuildContext context,
  String tab,
  FoodJournal journal,
  _PantryPageState? pantry,
  _MenuCalendarState? menu,
) async {
  if (pantry == null ||
      menu == null ||
      !menu.ready ||
      pantry._preferences == null) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'La cocina se está cargando. Vuelve a abrir la lista en un momento.',
        ),
      ),
    );
    return;
  }
  Map snapshot() => _shoppingSnapshot(tab, journal, pantry, menu);
  Future<String> action(String json) async {
    try {
      final cmd = jsonDecode(json) as Map;
      switch (cmd['type']) {
        case 'budget':
          final amount = (cmd['limit'] as num).toDouble(),
              people = cmd['people'] as int;
          if (!amount.isFinite || amount < 0 || people < 1 || people > 99)
            throw const FormatException();
          await journal.finishKitchenProfile({
            ...journal.kitchenProfile,
            'amount': amount.toString(),
            'people': '$people',
            'period': cmd['monthly'] == true ? 'Mensual' : 'Semanal',
          });
        case 'generate':
          final now = DateTime.now();
          final daysLeft = journal.kitchenProfile['period'] == 'Mensual'
              ? DateTime(now.year, now.month + 1, 0).day - now.day + 1
              : 8 - now.weekday;
          final remaining = (cmd['remaining'] as num?)?.toDouble();
          menu.generate(
            menu.period,
            economical: true,
            dailyAllowance: cmd['endMode'] == true && remaining != null
                ? remaining / daysLeft
                : null,
          );
          menu.initialized = true;
          await menu.commit();
          if (menu.failed) throw StateError('No se pudo guardar el menú');
        case 'replace':
          final day = menu.days[cmd['date']];
          final r = menu.recipes[cmd['newId']];
          if (day == null ||
              r == null ||
              day.locks.contains(cmd['slot']) ||
              day.dishes[cmd['slot']] != cmd['oldId'] ||
              r.kind.name != cmd['slot'])
            throw const FormatException();
          day.dishes[cmd['slot']] = r.id;
          await menu.commit();
          if (menu.failed)
            throw StateError('No se pudo guardar la sustitución');
        case 'checkout':
          final id = cmd['id'] as String;
          if (pantry.ledger.any((e) => e['shoppingId'] == id)) break;
          final date = DateTime.parse(cmd['date']);
          final rows = <Map<String, dynamic>>[], lots = <PantryItem>[];
          var cents = 0;
          for (final row in cmd['rows'] as List) {
            final amount = (row['quantity'] as num).toDouble(),
                paid = row['cents'] as int;
            final name = (row['name'] as String).trim(),
                unit = row['unit'] as String;
            if (name.isEmpty || amount <= 0 || !amount.isFinite || paid < 0)
              throw const FormatException();
            cents += paid;
            rows.add({'name': name, 'amount': amount, 'cents': paid});
            if (row['food'] == true)
              lots.add(
                PantryItem(
                  name,
                  amount: amount,
                  unit: unit,
                  bought: date,
                  group: _suggestPantryGroup(name),
                  product: {'paidUnitCents': paid / amount, 'paidUnit': unit},
                ),
              );
          }
          if (rows.isEmpty) throw const FormatException();
          final success = await pantry._write(
            [...pantry._items, ...lots],
            event: {
              'type': 'ticket',
              'shoppingId': id,
              'date': _dayKey(date),
              'store': cmd['store'],
              'cents': cents,
              'rows': rows,
            },
          );
          if (!success) throw StateError('No se pudo guardar la compra');
        case 'refresh':
          break;
        default:
          throw const FormatException();
      }
      return jsonEncode({'snapshot': snapshot()});
    } catch (_) {
      return jsonEncode({
        'error': 'No se pudo guardar en la cocina. Conservamos la operación para que puedas reintentarlo.',
      });
    }
  }

  await showShoppingWorkspace(jsonEncode(snapshot()), action);
}
