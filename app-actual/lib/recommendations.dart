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
      if (journal.allowsForProfile(recipe) &&
          _kitchenAllows(journal.kitchenProfile, recipe) &&
          !recipe.ingredients.any(
            (item) =>
                journal.excluded.any((term) => _matchesName(item.name, term)),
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

enum _RecipeShelf { today, all, personal, favorites }

class _EatNowState extends State<EatNowPage> {
  String query = "";
  final _search = TextEditingController();
  _RecipeShelf shelf = _RecipeShelf.today;
  bool readyOnly = false;
  String goal = 'Para mí';
  FoodJournal get journal => widget.journal;
  List<String> get pantry => widget.pantry;
  ValueChanged<Recipe> get openRecipe => widget.openRecipe;
  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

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
          'Más ligero' when journal.counting =>
            a.recipe.kcalPerServing.compareTo(b.recipe.kcalPerServing),
          'Cocinar rápido' => (a.recipe.minutes ?? 99999).compareTo(
            b.recipe.minutes ?? 99999,
          ),
          _ => b.coverage.compareTo(a.coverage),
        };
        return order != 0 ? order : a.recipe.name.compareTo(b.recipe.name);
      });
    }
    final target = journal.target;
    final remaining = target == null ? null : target - journal.consumedOn(now);
    final kind = MealKind.forHour(now.hour);
    final catalogIds = Recipe.examples.map((recipe) => recipe.id).toSet();
    final recipes =
        journal.recipes.where((recipe) {
            final inShelf = switch (shelf) {
              _RecipeShelf.personal => !catalogIds.contains(recipe.id),
              _RecipeShelf.favorites => journal.favorites.contains(recipe.id),
              _ => true,
            };
            return inShelf &&
                (_normalize(recipe.name).contains(query) ||
                    recipe.ingredients.any(
                      (i) => _normalize(i.name).contains(query),
                    ));
          }).toList()
          ..sort((a, b) => _normalize(a.name).compareTo(_normalize(b.name)));
    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        const PageHeader(
          title: 'Recetario',
          subtitle: 'Encuentra qué cocinar o guarda tus propias recetas.',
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
                  _ActionStrip(
                    wrap: true,
                    children: [
                      for (final (option, label) in const [
                        (_RecipeShelf.today, 'Para hoy'),
                        (_RecipeShelf.all, 'Todas'),
                        (_RecipeShelf.personal, 'Mis recetas'),
                        (_RecipeShelf.favorites, 'Favoritos'),
                      ])
                        ChoiceChip(
                          label: Center(child: Text(label, softWrap: true)),
                          selected: shelf == option,
                          onSelected: (_) => setState(() => shelf = option),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _AdaptiveFields(
                    trailingAction: true,
                    first: TextField(
                      controller: _search,
                      decoration: const InputDecoration(
                        prefixIcon: Icon(Icons.search),
                        labelText: 'Buscar receta o ingrediente',
                        hintText: 'Por ejemplo: pasta, tomate, salmón…',
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 20,
                        ),
                      ),
                      onChanged: (v) => setState(() => query = _normalize(v)),
                    ),
                    second: Align(
                      alignment: Alignment.centerLeft,
                      child: FilledButton.icon(
                        onPressed: () async {
                          await Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => RecipeEditor(journal: journal),
                            ),
                          );
                          if (mounted) {
                            _search.clear();
                            setState(() {
                              query = '';
                              shelf = _RecipeShelf.personal;
                            });
                          }
                        },
                        icon: const Icon(Icons.add),
                        label: const Text('Nueva receta'),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  if (query.isEmpty && shelf == _RecipeShelf.today) ...[
                    Text(
                      'SmartBalance te recomienda',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: _colors(context).surfaceContainerLow,
                        border: Border.all(
                          color: _colors(context).outlineVariant,
                        ),
                        borderRadius: _TableStyle.panel.borderRadius,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Orden de las recetas',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 16),
                          _ActionStrip(
                            wrap: true,
                            fill: true,
                            children: [
                              for (final (option, icon) in [
                                ('Para mí', Icons.auto_awesome_outlined),
                                ('Aprovechar despensa', Icons.kitchen_outlined),
                                if (journal.counting)
                                  ('Más ligero', Icons.eco_outlined),
                                ('Cocinar rápido', Icons.schedule_outlined),
                              ])
                                ChoiceChip(
                                  showCheckmark: false,
                                  avatar: Icon(icon, size: 18),
                                  label: Align(
                                    alignment: Alignment.centerLeft,
                                    child: Text(option, softWrap: true),
                                  ),
                                  selected: goal == option,
                                  onSelected: (_) =>
                                      setState(() => goal = option),
                                ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          Text(
                            switch (goal) {
                              'Más ligero' => 'Ordenamos por energía por ración. Valores aproximados.',
                              'Cocinar rápido' =>
                                'Las recetas más rápidas aparecen primero.',
                              'Aprovechar despensa' => 'Priorizamos los ingredientes que ya tienes en casa.',
                              _ => 'Combinamos tu objetivo diario, la hora y tu despensa.',
                            },
                            style: TextStyle(
                              color: _colors(context).onSurfaceVariant,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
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
                    const SizedBox(height: 12),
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
                    _RecipeGrid(
                      children: [
                        for (final suggestion
                            in suggestions
                                .where((s) => !readyOnly || s.missing.isEmpty)
                                .take(3))
                          _RecipeOption(
                            suggestion.recipe,
                            onTap: () => openRecipe(suggestion.recipe),
                            detail: [
                              !journal.counting
                                  ? suggestion.recipe.kind.label
                                  : '${suggestion.recipe.kind.label} · ${suggestion.recipe.kcalPerServing.round()} kcal por ración',
                              if (suggestion.recipe.ingredients.any(
                                (i) => widget.useSoon.any(
                                  (n) =>
                                      _matchesName(n, i.name) ||
                                      _matchesName(i.name, n),
                                ),
                              ))
                                'Aprovecha alimentos pendientes de revisión',
                              if (remaining != null &&
                                  !suggestion.fits(remaining))
                                'Supera las calorías que te quedan',
                              if (suggestion.missing.isEmpty)
                                'Tienes los ingredientes en el almacén'
                              else
                                '${suggestion.missing.length} sin registrar: ${suggestion.missing.join(', ')}',
                            ].join('\n'),
                          ),
                      ],
                    ),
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
                  if (query.isNotEmpty && recipes.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Text(
                        'Resultados de búsqueda',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ),
                  if (shelf != _RecipeShelf.today || query.isNotEmpty)
                    if (recipes.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 20),
                        child: Column(
                          children: [
                            Image.asset(
                              'assets/branding/puchero.png',
                              height: 100,
                              excludeFromSemantics: true,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              query.isNotEmpty
                                  ? 'No encontramos recetas con esa búsqueda.'
                                  : shelf == _RecipeShelf.personal
                                  ? 'Añade tu primera receta con el botón Nueva receta.'
                                  : 'Abre una receta y márcala como favorita para verla aquí.',
                              textAlign: TextAlign.center,
                            ),
                            if (query.isNotEmpty)
                              TextButton(
                                onPressed: () {
                                  _search.clear();
                                  setState(() => query = '');
                                },
                                child: const Text('Borrar búsqueda'),
                              ),
                          ],
                        ),
                      )
                    else
                      _RecipeGrid(
                        children: [
                          for (final recipe in recipes)
                            _RecipeOption(
                              recipe,
                              detail: journal.counting
                                  ? null
                                  : recipe.kind.label,
                              onTap: () => openRecipe(recipe),
                            ),
                        ],
                      ),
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
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final columns = constraints.maxWidth >= 1000
          ? 3
          : constraints.maxWidth >= 640
          ? 2
          : 1;
      return Column(
        spacing: 16,
        children: [
          for (int start = 0; start < children.length; start += columns)
            IntrinsicHeight(
              child: Row(
                spacing: 16,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (int offset = 0; offset < columns; offset++)
                    Expanded(
                      child: start + offset < children.length
                          ? children[start + offset]
                          : const SizedBox.shrink(),
                    ),
                ],
              ),
            ),
        ],
      );
    },
  );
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
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 12,
              children: [
                Row(
                  spacing: 12,
                  children: [
                    if (_dishPhoto(recipe.id) case final photo?)
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.asset(
                          photo,
                          width: 56,
                          height: 56,
                          fit: BoxFit.cover,
                          excludeFromSemantics: true,
                        ),
                      )
                    else
                      Icon(
                        Icons.restaurant_menu,
                        color: _colors(context).secondary,
                      ),
                    Expanded(
                      child: Text(
                        recipe.name,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    Icon(
                      Icons.arrow_forward,
                      size: 18,
                      color: _colors(context).primary,
                    ),
                  ],
                ),
                Text(
                  [
                    detail ??
                        '${recipe.kcalPerServing.round()} kcal por ración',
                    [
                      if (recipe.minutes != null) '${recipe.minutes} min',
                      if (recipe.difficulty != null) recipe.difficulty!,
                      ...recipe.tags,
                    ].join(' · '),
                    if (detail == null || !detail!.contains('\n'))
                      recipe.ingredients.map((i) => i.name).join(', '),
                  ].where((line) => line.isNotEmpty).join('\n'),
                  style: _TableStyle.numbers.copyWith(
                    color: _colors(context).onSurfaceVariant,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
