part of 'main.dart';

double? _remainingEuros(FoodJournal journal) {
  final profile = journal.kitchenProfile, prefs = journal._preferences;
  final total = _decimal(profile['amount'] ?? '');
  if (total == null || prefs == null) return null;
  final now = DateTime.now(), monthly = profile['period'] == 'Mensual';
  final start = monthly
      ? DateTime(now.year, now.month)
      : DateTime(now.year, now.month, now.day - now.weekday + 1);
  final key =
      'sobremesa.home.spent.${monthly ? 'month' : 'week'}.${_dayKey(start)}';
  return total -
      ((prefs.getInt(key) ?? 0) + _receiptSpend(prefs, start, now)) / 100;
}

Map<String, double> _shoppingNeeds(
  Recipe r,
  List<PantryItem> stock,
  int people,
) {
  final amounts = <String, double>{};
  for (final i in r.ingredients) {
    final key = _normalize(i.name);
    amounts[key] = (amounts[key] ?? 0) + i.grams * people / r.servings;
  }
  for (final i in stock) {
    final key = _normalize(i.name);
    if (amounts.containsKey(key) && (i.daysLeft ?? 0) >= 0) {
      amounts[key] =
          amounts[key]! -
          (i.amount ?? 0) *
              (i.unit == 'kg'
                  ? 1000
                  : i.unit == 'g'
                  ? 1
                  : 0);
    }
  }
  return amounts..removeWhere((_, v) => v <= 0);
}

class _CookingModes extends StatefulWidget {
  const _CookingModes(this.home, this.cost);
  final HomePage home;
  final double? Function(Recipe) cost;
  @override
  State<_CookingModes> createState() => _CookingModesState();
}

class _CookingModesState extends State<_CookingModes> {
  static const labels = [
    'Fin de mes',
    'Pereza',
    'Batch cooking',
    'Aprovechamiento',
    'Invitados',
    'Descubrimiento',
    'Saludable',
    'Alto en proteínas',
    'Principiantes',
    'Sin horno',
    'Ruleta',
  ];
  String mode = labels.first;
  int people = 1;
  double? limit;
  List<Recipe> draw = [];
  double protein(Recipe r) => r.ingredients.fold(
    0.0,
    (sum, i) =>
        sum +
        (widget.home.journal.nutritionFor(i.name, liquid: false)?.protein ??
                0) *
            i.grams /
            100,
  );
  @override
  Widget build(BuildContext context) {
    final h = widget.home, budget = limit ?? _remainingEuros(h.journal);
    final data = jsonDecode(
      h.journal._preferences?.getString(_TableState.key) ?? '{}',
    ) as Map;
    int urgent(Recipe r) => r.ingredients
        .where(
          (i) => h.stock.any(
            (s) =>
                _normalize(s.name) == _normalize(i.name) &&
                (s.daysToReview ?? 99) <= 3 &&
                (s.daysLeft ?? 0) >= 0,
          ),
        )
        .length;
    double? euros(Recipe r) {
      if (enoughStock(r, h.stock, people)) return 0;
      final needs = _shoppingNeeds(r, h.stock, people);
      double total = 0;
      for (final item in needs.entries) {
        final rates =
            h.journal.prices
                .where((p) => p.ingredient == item.key && p.grams > 0)
                .map((p) => p.cents / p.grams)
                .toList()
              ..sort();
        if (rates.isEmpty) return null;
        total += item.value * rates.first / 100;
      }
      return total;
    }

    final results = h.boardRecipes.where((r) {
      final words = _normalize('${r.name} ${r.steps}'),
          tags = _normalize(r.tags.join(' '));
      return switch (mode) {
        'Fin de mes' =>
          euros(r) != null && (budget == null || euros(r)! <= budget),
        'Pereza' =>
          (r.minutes ?? 100) <= 25 &&
              r.ingredients.length <= 6 &&
              RegExp('sarten|olla|cazo|horno|batidora')
                      .allMatches(words)
                      .map((m) => m[0])
                      .toSet()
                      .length <=
                  2,
        'Aprovechamiento' => urgent(r) > 0,
        'Descubrimiento' => !h.journal.entries.any((e) => e.name == r.name),
        'Saludable' => RegExp(
          'verdura|legumbre|integral|ensalada',
        ).hasMatch('$words $tags'),
        'Alto en proteínas' => r.kcal > 0 && protein(r) * 4 / r.kcal >= 0.2,
        'Principiantes' =>
          _normalize(r.difficulty ?? '').contains('facil') ||
              (r.ingredients.length <= 5 && (r.minutes ?? 100) <= 30),
        'Sin horno' => !RegExp(
          'horno|hornea|gratin|asar|asado',
        ).hasMatch(words),
        _ => true,
      };
    }).toList();
    if (mode == 'Fin de mes')
      results.sort((a, b) => euros(a)!.compareTo(euros(b)!));
    if (mode == 'Aprovechamiento')
      results.sort((a, b) => urgent(b).compareTo(urgent(a)));
    if (mode == 'Descubrimiento')
      results.sort(
        (a, b) => b.tags
            .where((t) => RegExp('temporada|internacional').hasMatch(t))
            .length
            .compareTo(
              a.tags
                  .where((t) => RegExp('temporada|internacional').hasMatch(t))
                  .length,
            ),
      );
    final shown = mode == 'Ruleta' ? draw : results.take(30);
    return Scaffold(
      appBar: AppBar(title: const Text('Modos de cocina')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Wrap(
            spacing: 6,
            children: [
              for (final s in labels)
                ChoiceChip(
                  label: Text(s),
                  selected: mode == s,
                  onSelected: (_) => setState(() => mode = s),
                ),
            ],
          ),
          if (mode == 'Batch cooking')
            FilledButton(
              onPressed: h.batchWeek,
              child: const Text('Preparar varias comidas de la semana'),
            )
          else ...[
            ListTile(
              title: Text('$people comensales'),
              leading: IconButton(
                icon: const Icon(Icons.remove),
                onPressed: people > 1 ? () => setState(() => people--) : null,
              ),
              trailing: IconButton(
                icon: const Icon(Icons.add),
                onPressed: () => setState(() => people++),
              ),
            ),
            if (mode == 'Fin de mes')
              TextField(
                decoration: InputDecoration(
                  labelText: budget == null
                      ? 'Presupuesto disponible (€)'
                      : 'Disponible · ${_number(budget)} €',
                ),
                keyboardType: TextInputType.number,
                onChanged: (v) => setState(() => limit = _decimal(v)),
              ),
            if (mode == 'Aprovechamiento')
              for (final l in data['left'] ?? [])
                ListTile(
                  leading: const Icon(Icons.kitchen),
                  title: Text(l['name']),
                  subtitle: Text("${l['n']} raciones guardadas · ${l['day']}"),
                ),
            if (mode == 'Ruleta')
              FilledButton(
                onPressed: results.isEmpty
                    ? null
                    : () => setState(
                        () => draw = (results..shuffle()).take(1).toList(),
                      ),
                child: const Text('Girar la ruleta'),
              ),
            if (results.isEmpty)
              const Text(
                'Sin recetas que cumplan estas condiciones con los datos disponibles.',
              ),
            for (final r in shown)
              Card(
                child: ExpansionTile(
                  title: Text(r.name),
                  subtitle: Text(
                    '${r.minutes ?? "—"} min · ${euros(r) == null ? "Compra sin precio completo" : "Compra estimada: ${_number(euros(r)!)} €"}',
                  ),
                  children: [
                    Text(
                      r.ingredients
                          .map(
                            (i) =>
                                '${i.name} · ${_number(i.grams * people / r.servings)} g',
                          )
                          .join('\n'),
                    ),
                    if (mode == 'Invitados')
                      Text(
                        'Para comprar: ${_shoppingNeeds(r, h.stock, people).entries.map((e) => "${e.key} (${_number(e.value)} g)").join(", ").ifEmptyForShopping}',
                      ),
                    TextButton(
                      onPressed: () => h.openBoardRecipe(r),
                      child: const Text('Ver receta'),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}

extension on String {
  String get ifEmptyForShopping => isEmpty ? 'Todo disponible' : this;
}
