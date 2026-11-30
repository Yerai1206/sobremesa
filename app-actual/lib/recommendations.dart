part of 'main.dart';

class _Suggestion {
  _Suggestion(this.recipe, List<String> pantry)
    : missing = [
        for (final item in recipe.ingredients)
          if (!pantry.any(
            (name) =>
                _matchesName(name, item.name) || _matchesName(item.name, name),
          ))
            item.name,
      ];

  final Recipe recipe;
  final List<String> missing;

  bool fits(double? remaining) =>
      remaining == null || recipe.kcalPerServing <= remaining;

  double get coverage => 1 - missing.length / recipe.ingredients.length;
}

List<_Suggestion> _suggestions(
  FoodJournal journal,
  List<String> pantry,
  DateTime now, {
  List<String> useSoon = const [],
}) {
  final kind = MealKind.forHour(now.hour);
  final target = journal.target;
  final remaining = target == null ? null : target - journal.consumedOn(now);
  final results = [
    for (final recipe in journal.recipes)
      if (!recipe.ingredients.any(
        (item) => journal.excluded.any((term) => _matchesName(item.name, term)),
      ))
        _Suggestion(recipe, pantry),
  ];
  results.sort((a, b) {
    final fits = (b.fits(remaining) ? 1 : 0).compareTo(
      a.fits(remaining) ? 1 : 0,
    );
    if (fits != 0) return fits;
    int priority(_Suggestion s) => s.recipe.ingredients
        .where(
          (i) => useSoon.any(
            (n) => _matchesName(n, i.name) || _matchesName(i.name, n),
          ),
        )
        .length;
    final urgency = priority(b).compareTo(priority(a));
    if (urgency != 0) return urgency;
    final time = (b.recipe.kind == kind ? 1 : 0).compareTo(
      a.recipe.kind == kind ? 1 : 0,
    );
    if (time != 0) return time;
    final available = b.coverage.compareTo(a.coverage);
    if (available != 0) return available;
    return a.recipe.name.compareTo(b.recipe.name);
  });
  return results;
}

class EatNowPage extends StatefulWidget {
  const EatNowPage({
    super.key,
    required this.journal,
    required this.pantry,
    this.useSoon = const [],
    required this.openRecipe,
  });

  final FoodJournal journal;
  final List<String> pantry, useSoon;
  final ValueChanged<Recipe> openRecipe;

  @override
  State<EatNowPage> createState() => _EatNowState();
}

class _EatNowState extends State<EatNowPage> {
  String query = "";
  bool readyOnly = false;
  String goal = 'Para mí';
  FoodJournal get journal => widget.journal;
  List<String> get pantry => widget.pantry;
  ValueChanged<Recipe> get openRecipe => widget.openRecipe;
  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final suggestions = _suggestions(
      journal,
      pantry,
      now,
      useSoon: widget.useSoon,
    );
    if (goal != 'Para mí') {
      suggestions.sort((a, b) {
        final order = switch (goal) {
          'Más ligero' => a.recipe.kcalPerServing.compareTo(b.recipe.kcalPerServing),
          'Cocinar rápido' => (a.recipe.minutes ?? 99999).compareTo(b.recipe.minutes ?? 99999),
          _ => b.coverage.compareTo(a.coverage),
        };
        return order != 0 ? order : a.recipe.name.compareTo(b.recipe.name);
      });
    }
    final target = journal.target;
    final remaining = target == null ? null : target - journal.consumedOn(now);
    final kind = MealKind.forHour(now.hour);
    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        const PageHeader(
          title: '¡Comer ahora!',
          subtitle: 'Ideas basadas en tu despensa',
        ),
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: double.infinity),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 12),
                  TextField(
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.search),
                      labelText: 'Buscar receta o ingrediente',
                      hintText: 'Por ejemplo: pasta, tomate, salmón…',
                      contentPadding: EdgeInsets.symmetric(horizontal: 20, vertical: 20),
                    ),
                    onChanged: (v) => setState(() => query = _normalize(v)),
                  ),
                  const SizedBox(height: 24),
                  if (query.isEmpty) ...[
                  Text(
                    'SmartBalance te recomienda',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE2EDDD),
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Text('HOY ME APETECE', style: TextStyle(color: _sage, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.6)),
                      const SizedBox(height: 6),
                      const Text('Una receta a mi medida', style: TextStyle(color: _ink, fontSize: 24, fontWeight: FontWeight.w800, letterSpacing: -.5)),
                      const SizedBox(height: 16),
                      LayoutBuilder(builder: (context, constraints) {
                        final columns = constraints.maxWidth >= 760 ? 4 : constraints.maxWidth >= 340 ? 2 : 1;
                        final width = (constraints.maxWidth - 16 * (columns - 1)) / columns;
                        return Wrap(spacing: 16, runSpacing: 16, children: [
                          for (final option in ['Para mí', 'Aprovechar despensa', 'Más ligero', 'Cocinar rápido'])
                            SizedBox(width: width, child: ChoiceChip(
                              label: SizedBox(width: double.infinity, child: Padding(
                                padding: const EdgeInsets.symmetric(vertical: 10),
                                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                  Icon(switch (option) {
                                    'Para mí' => Icons.auto_awesome_outlined,
                                    'Aprovechar despensa' => Icons.kitchen_outlined,
                                    'Más ligero' => Icons.eco_outlined,
                                    _ => Icons.schedule_outlined,
                                  }, color: goal == option ? const Color(0xFFF5D696) : _sage, size: 22),
                                  const SizedBox(height: 8),
                                  Text(option, style: TextStyle(color: goal == option ? Colors.white : _ink, fontWeight: FontWeight.w700, fontSize: 14)),
                                  const SizedBox(height: 3),
                                  Text(switch (option) {
                                    'Para mí' => 'Tu ritmo, tus preferencias',
                                    'Aprovechar despensa' => 'Dale vida a lo que tienes',
                                    'Más ligero' => 'Menos kcal por ración',
                                    _ => 'Más tiempo para disfrutar',
                                  }, softWrap: true, style: TextStyle(fontSize: 12, color: goal == option ? const Color(0xFFE1EFE1) : const Color(0xFF68736D))),
                                ]),
                              )),
                              selected: goal == option,
                              showCheckmark: false,
                              selectedColor: const Color(0xFF204F43),
                              backgroundColor: _cream,
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                              side: BorderSide(color: goal == option ? const Color(0xFF204F43) : const Color(0xFFD6DFD5)),
                              onSelected: (_) => setState(() => goal = option),
                            )),
                        ]);
                      }),
                      const SizedBox(height: 14),
                      Text(switch (goal) {
                        'Más ligero' => 'Ordenamos por energía por ración. Valores aproximados.',
                        'Cocinar rápido' => 'Las recetas más rápidas aparecen primero.',
                        'Aprovechar despensa' => 'Priorizamos los ingredientes que ya tienes en casa.',
                        _ => 'Combinamos tu objetivo diario, la hora y tu despensa.',
                      }, style: const TextStyle(color: _sage, fontSize: 13, height: 1.4)),
                    ]),
                  ),
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: FilterChip(
                      label: const Text('Solo con lo que tengo'),
                      selected: readyOnly,
                      onSelected: (v) => setState(() => readyOnly = v),
                    ),
                  ),
                  if (readyOnly &&
                      suggestions.every((s) => s.missing.isNotEmpty))
                    const Text(
                      'Aún faltan ingredientes. Desactiva el filtro para ver qué te falta.',
                    ),
                  Text('Momento sugerido · ${kind.label}'),
                  if (remaining != null)
                    Text(
                      remaining > 0
                          ? '${remaining.round()} kcal hasta tu objetivo'
                          : 'Has alcanzado tu objetivo diario',
                    ),
                  if (suggestions.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 16),
                      child: Text(
                        'Ninguna receta coincide con tus ingredientes excluidos.',
                      ),
                    ),
                  const SizedBox(height: 16),
                  _RecipeGrid(children: [for (final suggestion
                      in suggestions
                          .where((s) => !readyOnly || s.missing.isEmpty)
                          .take(3))
                    _RecipeOption(
                      suggestion.recipe,
                      onTap: () => openRecipe(suggestion.recipe),
                      detail: [
                        '${suggestion.recipe.kind.label} · ${suggestion.recipe.kcalPerServing.round()} kcal por ración',
                        if (suggestion.recipe.ingredients.any(
                          (i) => widget.useSoon.any(
                            (n) =>
                                _matchesName(n, i.name) ||
                                _matchesName(i.name, n),
                          ),
                        ))
                          'Aprovecha alimentos pendientes de revisión',
                        if (remaining != null && !suggestion.fits(remaining))
                          'Supera las calorías que te quedan',
                        if (suggestion.missing.isEmpty)
                          'Todos los ingredientes aparecen en tu almacén'
                        else
                          'No aparecen en tu almacén: ${suggestion.missing.join(', ')}',
                      ].join('\n'),
                    ),]),
                  const SizedBox(height: 16),
                  TextButton.icon(
                    onPressed: () async {
                      final excluded = await _foodInput(
                        context,
                        title: 'Ingredientes que quieres evitar',
                        label: 'Ingredientes separados por comas',
                        initial: journal.excluded.join(', '),
                        validator: (_) => null,
                      );
                      if (excluded == null || !context.mounted) return;
                      final terms = excluded
                          .split(',')
                          .map((term) => term.trim())
                          .where((term) => _normalize(term).isNotEmpty)
                          .toSet()
                          .toList();
                      await _saveFoodData(
                        context,
                        () => journal.setExcluded(terms),
                      );
                    },
                    icon: const Icon(Icons.tune),
                    label: const Text('Filtrar ingredientes'),
                  ),
                  const Text(
                    'Las coincidencias se buscan por nombre. Si tienes alergias, revisa los ingredientes y las etiquetas.',
                  ),
                  ],
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          query.isEmpty ? 'Recetario' : 'Resultados de búsqueda',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                      ),
                      FilledButton.icon(
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => RecipeEditor(journal: journal),
                          ),
                        ),
                        icon: const Icon(Icons.add),
                        label: const Text('Nueva receta'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  if (!journal.recipes.any((r) => _normalize(r.name).contains(query) || r.ingredients.any((i) => _normalize(i.name).contains(query))))
                    const Padding(padding: EdgeInsets.all(24), child: Text('No encontramos esa receta. Prueba otro nombre o ingrediente.')),
                  _RecipeGrid(children: [for (final recipe in journal.recipes.where(
                    (r) =>
                        _normalize(r.name).contains(query) ||
                        r.ingredients.any(
                          (i) => _normalize(i.name).contains(query),
                        ),
                  ))
                    _RecipeOption(recipe, onTap: () => openRecipe(recipe)),]),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _RecipeGrid extends StatelessWidget {
  const _RecipeGrid({required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, constraints) {
    final columns = constraints.maxWidth >= 1000 ? 3 : constraints.maxWidth >= 640 ? 2 : 1;
    final width = (constraints.maxWidth - 20 * (columns - 1)) / columns;
    return Wrap(spacing: 20, runSpacing: 20, children: [for (final child in children) SizedBox(width: width, child: child)]);
  });
}

class _RecipeOption extends StatelessWidget {
  const _RecipeOption(this.recipe, {required this.onTap, this.detail});
  final Recipe recipe;
  final VoidCallback onTap;
  final String? detail;

  @override
  Widget build(BuildContext context) => Card(
    elevation: 0,
    margin: EdgeInsets.zero,
    child: ListTile(
      contentPadding: const EdgeInsets.all(14),
      leading: const CircleAvatar(
        backgroundColor: _sageLight,
        child: Icon(Icons.restaurant_menu, color: _sage),
      ),
      title: Text(
        recipe.name,
        style: const TextStyle(fontWeight: FontWeight.w800),
      ),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Text(
          [
            detail ?? '${recipe.kcalPerServing.round()} kcal por ración',
            if (recipe.minutes != null) '${recipe.minutes} min',
            if (recipe.difficulty != null) recipe.difficulty!,
            if (recipe.tags.isNotEmpty) recipe.tags.join(' · '),
            'Ingredientes: ${recipe.ingredients.map((i) => i.name).join(', ')}',
          ].join('\n'),
        ),
      ),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    ),
  );
}
