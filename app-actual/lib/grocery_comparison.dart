part of 'main.dart';

class StorePrice {
  const StorePrice(
    this.store,
    this.ingredient,
    this.grams,
    this.cents,
    this.date,
  );

  final String store, ingredient;
  final double grams;
  final int cents;
  final String date;

  Map<String, Object> toJson() => {
    'store': store,
    'ingredient': ingredient,
    'grams': grams,
    'cents': cents,
    'date': date,
  };

  factory StorePrice.fromJson(Map<String, dynamic> json) => StorePrice(
    json['store'] as String,
    json['ingredient'] as String,
    (json['grams'] as num).toDouble(),
    json['cents'] as int,
    json['date'] as String,
  );
}

String _euros(num cents) =>
    '${(cents / 100).toStringAsFixed(2).replaceAll('.', ',')} €${_secondaryPrice(cents)}';

class GroceryComparisonPage extends StatelessWidget {
  const GroceryComparisonPage({
    super.key,
    required this.recipe,
    required this.journal,
  });
  final Recipe recipe;
  final FoodJournal journal;

  Future<void> _edit(
    BuildContext context,
    Map<String, Ingredient> ingredients, [
    StorePrice? existing,
  ]) async {
    final form = GlobalKey<FormState>();
    var store = existing?.store ?? '';
    var ingredient = existing?.ingredient ?? ingredients.keys.first;
    late double grams;
    late int cents;
    final price = await showDialog<StorePrice>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(existing == null ? 'Añadir precio' : 'Editar precio'),
        scrollable: true,
        content: Form(
          key: form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                initialValue: store,
                readOnly: existing != null,
                decoration: const InputDecoration(
                  labelText: 'Supermercado o sucursal',
                ),
                validator: (text) => _normalize(text ?? '').isEmpty
                    ? 'Introduce el nombre'
                    : null,
                onSaved: (text) => store = text!.trim(),
              ),
              DropdownButtonFormField<String>(
                menuMaxHeight: 360,
                borderRadius: const BorderRadius.all(Radius.circular(16)),
                isExpanded: true,
                initialValue: ingredient,
                decoration: const InputDecoration(labelText: 'Ingrediente'),
                items: [
                  for (final item in ingredients.entries)
                    DropdownMenuItem(
                      value: item.key,
                      child: Text(
                        item.value.name,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: existing == null
                    ? (value) => ingredient = value!
                    : null,
              ),
              TextFormField(
                initialValue: existing?.grams.toString().replaceAll('.', ','),
                decoration: const InputDecoration(
                  labelText: 'Peso del envase (g)',
                ),
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                validator: (text) =>
                    _validDecimal(text, min: 0.01, max: 100000),
                onSaved: (text) => grams = _decimal(text!)!,
              ),
              TextFormField(
                initialValue: existing == null
                    ? null
                    : (existing.cents / 100)
                          .toStringAsFixed(2)
                          .replaceAll('.', ','),
                decoration: const InputDecoration(
                  labelText: 'Precio del envase (€)',
                ),
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                validator: (text) {
                  if (!RegExp(r'^\d+(?:[,.]\d{1,2})?$')
                      .hasMatch(text?.trim() ?? '')) {
                    return 'Introduce un precio con hasta dos decimales';
                  }
                  return _validDecimal(text, min: 0, max: 10000);
                },
                onSaved: (text) => cents = (_decimal(text!)! * 100).round(),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              if (!form.currentState!.validate()) return;
              form.currentState!.save();
              Navigator.pop(
                context,
                StorePrice(
                  store,
                  ingredient,
                  grams,
                  cents,
                  _dayKey(DateTime.now()),
                ),
              );
            },
            child: const Text('Guardar precio'),
          ),
        ],
      ),
    );
    if (price != null && context.mounted) {
      await _saveFoodData(context, () => journal.setPrice(price));
    }
  }

  @override
  Widget build(BuildContext context) {
    final ingredients = <String, Ingredient>{};
    for (final item in recipe.ingredients) {
      final key = _normalize(item.name);
      final previous = ingredients[key];
      ingredients[key] = Ingredient(
        item.name,
        item.grams + (previous?.grams ?? 0),
        0,
      );
    }
    return ListenableBuilder(
      listenable: journal,
      builder: (context, _) {
        final pricesByStore = <String, Map<String, StorePrice>>{};
        for (final price in journal.prices) {
          if (ingredients.containsKey(price.ingredient)) {
            pricesByStore.putIfAbsent(
              _normalize(price.store),
              () => {},
            )[price.ingredient] = price;
          }
        }
        final baskets =
            [
              for (final prices in pricesByStore.values)
                _GroceryBasket(ingredients, prices),
            ]..sort((a, b) {
              if (a.complete != b.complete) return a.complete ? -1 : 1;
              if (a.complete) return a.total.compareTo(b.total);
              return a.store.compareTo(b.store);
            });
        return _SectionPage(
          maxWidth: 760,
          appBar: AppBar(title: const Text('Comparar supermercados')),
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: ListView(
                padding: const EdgeInsets.all(24),
                children: [
                  Text(
                    recipe.name,
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const Text(
                    'Precios introducidos a mano. El total corresponde a envases completos.',
                  ),
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: FilledButton.icon(
                      onPressed: () => _edit(context, ingredients),
                      icon: const Icon(Icons.add),
                      label: const Text('Añadir precio'),
                    ),
                  ),
                  if (baskets.isEmpty)
                    const Padding(
                      padding: EdgeInsets.only(top: 16),
                      child: Text(
                        'Añade precios de los ingredientes en cada supermercado para comparar la compra.',
                      ),
                    ),
                  for (final basket in baskets)
                    Card(
                      margin: const EdgeInsets.only(top: 12),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              basket.store,
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                            Text(
                              basket.complete
                                  ? '${_euros(basket.total)} · total'
                                  : '${_euros(basket.total)} · parcial, ${basket.missing.length} sin precio',
                            ),
                            if (basket.missing.isNotEmpty)
                              Text('Faltan: ${basket.missing.join(', ')}'),
                            for (final price in basket.prices.values)
                              ListTile(
                                contentPadding: EdgeInsets.zero,
                                title: Text(
                                  ingredients[price.ingredient]!.name,
                                ),
                                subtitle: Text(
                                  '${basket.packs(price)} env. de ${_number(price.grams)} g a ${_euros(price.cents)}\n'
                                  '${_euros(price.cents * 1000 / price.grams)}/kg · ${price.date}',
                                ),
                                isThreeLine: true,
                                trailing: PopupMenuButton<bool>(
                                  tooltip: 'Opciones de precio',
                                  onSelected: (edit) {
                                    if (edit) {
                                      _edit(context, ingredients, price);
                                    } else {
                                      _saveFoodData(
                                        context,
                                        () => journal.removePrice(price),
                                      );
                                    }
                                  },
                                  itemBuilder: (context) => const [
                                    PopupMenuItem(
                                      value: true,
                                      child: Text('Editar'),
                                    ),
                                    PopupMenuItem(
                                      value: false,
                                      child: Text('Quitar'),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _GroceryBasket {
  const _GroceryBasket(this.ingredients, this.prices);
  final Map<String, Ingredient> ingredients;
  final Map<String, StorePrice> prices;

  String get store => prices.values.first.store;
  bool get complete => ingredients.length == prices.length;
  List<String> get missing => [
    for (final item in ingredients.entries)
      if (!prices.containsKey(item.key)) item.value.name,
  ];

  int packs(StorePrice price) {
    final ratio = ingredients[price.ingredient]!.grams / price.grams;
    // Ignore floating point error at exact multiples of a package.
    return (ratio - 1e-9).ceil().clamp(1, 1 << 53);
  }

  int get total =>
      prices.values.fold(0, (sum, price) => sum + packs(price) * price.cents);
}
