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
    final pantry = PantryBalance(h.stock);
    final rates = <String, double>{};
    for (final price in h.journal.prices.where((p) => p.grams > 0)) {
      final rate = price.cents / price.grams;
      if (rate < (rates[price.ingredient] ?? double.infinity))
        rates[price.ingredient] = rate;
    }
    final costs = <Recipe, double?>{};
    double? euros(Recipe r) =>
        costs.putIfAbsent(r, () => pantry.purchaseCost(r, people, rates));
    int urgent(Recipe r) => r.ingredients
        .where((i) => pantry.urgent.contains(_normalize(i.name)))
        .length;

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
    return _SectionPage(
      appBar: AppBar(title: const Text('Modos de cocina')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final s in labels)
                ChoiceChip(
                  label: Text(s),
                  selected: mode == s,
                  onSelected: (_) => setState(() => mode = s),
                ),
            ],
          ),
          const SizedBox(height: 16),
          if (mode == 'Batch cooking')
            FilledButton(
              onPressed: h.batchWeek,
              child: const Text('Preparar varias comidas de la semana'),
            )
          else ...[
            Card(
              margin: const EdgeInsets.only(bottom: 16),
              child: ListTile(
                title: Text(
                  '$people ${people == 1 ? "comensal" : "comensales"}',
                  textAlign: TextAlign.center,
                ),
                leading: IconButton(
                  icon: const Icon(Icons.remove),
                  onPressed: people > 1 ? () => setState(() => people--) : null,
                ),
                trailing: IconButton(
                  icon: const Icon(Icons.add),
                  onPressed: () => setState(() => people++),
                ),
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
                        'Para comprar: ${pantry.missing(r, people).entries.map((e) => "${e.key} (${_number(e.value)} g)").join(", ").ifEmptyForShopping}',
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
