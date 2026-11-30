part of 'main.dart';

class _IngredientFields {
  _IngredientFields([Ingredient? initial])
    : name = TextEditingController(text: initial?.name),
      grams = TextEditingController(
        text: initial?.grams.toString().replaceAll('.', ','),
      ),
      energy = TextEditingController(
        text: initial?.kcalPer100g.toString().replaceAll('.', ','),
      );

  final TextEditingController name, grams, energy;

  double get kcal =>
      (_decimal(grams.text) ?? 0) * (_decimal(energy.text) ?? 0) / 100;

  void dispose() {
    name.dispose();
    grams.dispose();
    energy.dispose();
  }
}

String? _requiredText(String? value) =>
    value == null || value.trim().isEmpty ? 'Completa este campo' : null;

String? _validDecimal(
  String? text, {
  required double min,
  required double max,
}) {
  final value = _decimal(text ?? '');
  if (value == null || !value.isFinite || value < min || value > max) {
    return 'Introduce un valor de ${_number(min)} a ${_number(max)}';
  }
  return null;
}

String? _validWhole(String? text, int min, int max) {
  final value = int.tryParse(text?.trim() ?? '');
  if (value == null || value < min || value > max) {
    return 'Introduce un entero de $min a $max';
  }
  return null;
}

class RecipeEditor extends StatefulWidget {
  const RecipeEditor({super.key, required this.journal, this.recipe});
  final FoodJournal journal;
  final Recipe? recipe;

  @override
  State<RecipeEditor> createState() => _RecipeEditorState();
}

class _RecipeEditorState extends State<RecipeEditor> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.recipe?.name);
  late final _servings = TextEditingController(
    text: '${widget.recipe?.servings ?? 4}',
  );
  late final _steps = TextEditingController(text: widget.recipe?.steps);
  late final _minutes = TextEditingController(
    text: widget.recipe?.minutes?.toString() ?? '',
  );
  late String? _difficulty = widget.recipe?.difficulty;
  late final _tags = widget.recipe?.tags.toSet() ?? <String>{};
  late MealKind _kind = widget.recipe?.kind ?? MealKind.comida;
  late final _ingredients =
      widget.recipe?.ingredients.map(_IngredientFields.new).toList() ??
      [_IngredientFields()];
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _servings.dispose();
    _steps.dispose();
    _minutes.dispose();
    for (final fields in _ingredients) {
      fields.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || !_form.currentState!.validate()) return;
    setState(() => _saving = true);
    final saved = await _saveFoodData(
      context,
      () => widget.journal.saveRecipe(
        Recipe(
          id:
              widget.recipe?.id ??
              DateTime.now().microsecondsSinceEpoch.toString(),
          name: _name.text.trim(),
          servings: int.parse(_servings.text.trim()),
          kind: _kind,
          ingredients: [
            for (final fields in _ingredients)
              Ingredient(
                fields.name.text.trim(),
                _decimal(fields.grams.text)!,
                _decimal(fields.energy.text)!,
              ),
          ],
          steps: _steps.text.trim(),
          minutes: int.tryParse(_minutes.text),
          difficulty: _difficulty,
          tags: _tags.toList(),
        ),
      ),
    );
    if (!mounted) return;
    if (saved) {
      Navigator.pop(context);
    } else {
      setState(() => _saving = false);
    }
  }

  void _remove(_IngredientFields fields) {
    setState(() => _ingredients.remove(fields));
    WidgetsBinding.instance.addPostFrameCallback((_) => fields.dispose());
  }

  @override
  Widget build(BuildContext context) {
    final servings = int.tryParse(_servings.text.trim()) ?? 0;
    final total = _ingredients.fold(0.0, (sum, fields) => sum + fields.kcal);
    final validTotal = total.isFinite && total >= 0 && servings > 0;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.recipe == null ? 'Nueva receta' : 'Editar receta'),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 700),
          child: Form(
            key: _form,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextFormField(
                    controller: _name,
                    decoration: const InputDecoration(
                      labelText: 'Nombre de la receta',
                    ),
                    validator: _requiredText,
                  ),
                  TextFormField(
                    controller: _servings,
                    decoration: const InputDecoration(labelText: 'Raciones'),
                    keyboardType: TextInputType.number,
                    validator: (value) => _validWhole(value, 1, 999),
                    onChanged: (_) => setState(() {}),
                  ),
                  TextFormField(
                    controller: _minutes,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Tiempo total (minutos)',
                    ),
                    validator: (v) => v == null || v.trim().isEmpty
                        ? null
                        : _validWhole(v, 1, 1440),
                  ),
                  DropdownButtonFormField<String>(
                    initialValue: _difficulty,
                    decoration: const InputDecoration(labelText: 'Dificultad'),
                    items: [
                      for (final d in ['Fácil', 'Media', 'Difícil'])
                        DropdownMenuItem(value: d, child: Text(d)),
                    ],
                    onChanged: (v) => setState(() => _difficulty = v),
                  ),
                  const SizedBox(height: 12),
                  const Text('Objetivos orientativos'),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final tag in [
                        'Pérdida de peso',
                        'Ganancia muscular',
                        'Mantenimiento',
                      ])
                        FilterChip(
                          label: Text(tag),
                          selected: _tags.contains(tag),
                          onSelected: (v) => setState(() {
                            if (v) {
                              _tags.add(tag);
                            } else {
                              _tags.remove(tag);
                            }
                          }),
                        ),
                    ],
                  ),
                  DropdownButtonFormField<MealKind>(
                    initialValue: _kind,
                    decoration: const InputDecoration(
                      labelText: 'Tipo de comida',
                    ),
                    items: [
                      for (final kind in MealKind.values)
                        DropdownMenuItem(value: kind, child: Text(kind.label)),
                    ],
                    onChanged: (value) => _kind = value!,
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'Ingredientes',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const Text(
                    'Usa los gramos y las kcal por 100 g del mismo producto.',
                  ),
                  for (final fields in _ingredients)
                    Card(
                      key: ObjectKey(fields),
                      margin: const EdgeInsets.only(top: 12),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: TextFormField(
                                    controller: fields.name,
                                    decoration: const InputDecoration(
                                      labelText: 'Ingrediente',
                                    ),
                                    validator: (value) =>
                                        _normalize(value ?? '').isEmpty
                                        ? 'Introduce el ingrediente'
                                        : null,
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Quitar ingrediente',
                                  onPressed: _ingredients.length == 1
                                      ? null
                                      : () => _remove(fields),
                                  icon: const Icon(Icons.delete_outline),
                                ),
                              ],
                            ),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: TextFormField(
                                    controller: fields.grams,
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                          decimal: true,
                                        ),
                                    decoration: const InputDecoration(
                                      labelText: 'Cantidad (g)',
                                      errorMaxLines: 2,
                                    ),
                                    onChanged: (_) => setState(() {}),
                                    validator: (value) => _validDecimal(
                                      value,
                                      min: 0.01,
                                      max: 100000,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: TextFormField(
                                    controller: fields.energy,
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                          decimal: true,
                                        ),
                                    decoration: const InputDecoration(
                                      labelText: 'kcal por 100 g',
                                      errorMaxLines: 2,
                                    ),
                                    onChanged: (_) => setState(() {}),
                                    validator: (value) =>
                                        _validDecimal(value, min: 0, max: 900),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  TextButton.icon(
                    onPressed: () =>
                        setState(() => _ingredients.add(_IngredientFields())),
                    icon: const Icon(Icons.add),
                    label: const Text('Añadir ingrediente'),
                  ),
                  TextFormField(
                    controller: _steps,
                    maxLines: 4,
                    decoration: const InputDecoration(
                      labelText: 'Preparación',
                      alignLabelWithHint: true,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (validTotal)
                Text(
                  '${total.round()} kcal en total · ${(total / servings).round()} kcal por ración',
                ),
              const SizedBox(height: 6),
              FilledButton(
                onPressed: _saving ? null : _save,
                child: const Text('Guardar receta'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<bool> _saveFoodData(
  BuildContext context,
  Future<void> Function() save,
) async {
  try {
    await save();
    return true;
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No se pudo guardar. Inténtalo de nuevo.'),
        ),
      );
    }
    return false;
  }
}

class RecipeDetailPage extends StatefulWidget {
  const RecipeDetailPage({
    super.key,
    required this.journal,
    required this.recipeId,
    required this.onPlan,
  });

  final FoodJournal journal;
  final String recipeId;
  final Future<bool> Function(Recipe) onPlan;

  @override
  State<RecipeDetailPage> createState() => _RecipeDetailPageState();
}

class _RecipeDetailPageState extends State<RecipeDetailPage> {
  final prepared = <String>{};
  bool _busy = false;
  int? _servings;
  final _doneSteps = <int>{};

  Future<void> _addToPlan(Recipe recipe) async {
    setState(() => _busy = true);
    final saved = await widget.onPlan(recipe);
    if (!mounted) return;
    setState(() => _busy = false);
    if (saved) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Receta en el planificador')),
      );
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.journal,
    builder: (context, _) {
      final original = widget.journal.findRecipe(widget.recipeId);
      if (original == null) return const Scaffold(body: Center(child: Text('Esta receta ya no está disponible.')));
      final portions = _servings ?? original.servings;
      final factor = portions / original.servings;
      final recipe = Recipe(id: original.id, name: original.name, servings: portions,
        kind: original.kind, ingredients: [for (final i in original.ingredients) Ingredient(i.name, i.grams * factor, i.kcalPer100g)],
        steps: original.steps, minutes: original.minutes, difficulty: original.difficulty, tags: original.tags);
      final steps = _cookingSteps(recipe);
      final photo = _dishPhoto(recipe.id);
      final film = _dishFilm(recipe.id);
      return Scaffold(
        appBar: AppBar(
          title: const Text('Receta'),
          actions: [
            IconButton(
              tooltip: 'Editar receta',
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) =>
                      RecipeEditor(journal: widget.journal, recipe: original),
                ),
              ),
            ),
          ],
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 700),
            child: ListView(
              padding: const EdgeInsets.all(24),
              children: [
                ClipRRect(borderRadius: BorderRadius.circular(24), child:
                  photo != null ? Image.asset(photo, height: 260, width: double.infinity, fit: BoxFit.cover) :
                  Container(height: 150, color: _sageLight, child: const Center(child: Icon(Icons.restaurant_menu, size: 68, color: _sage)))),
                const SizedBox(height: 18),
                Text(
                  recipe.name,
                  style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w800, color: _sage, letterSpacing: -.6),
                ),
                Text(
                  '${recipe.kind.label} · ${recipe.servings} raciones · ${recipe.kcalPerServing.round()} kcal por ración',
                ),
                Wrap(
                  spacing: 8,
                  children: [
                    if (recipe.minutes != null)
                      Chip(
                        avatar: const Icon(Icons.schedule, size: 18),
                        label: Text('${recipe.minutes} min'),
                      ),
                    if (recipe.difficulty != null)
                      Chip(label: Text(recipe.difficulty!)),
                    for (final tag in recipe.tags) Chip(label: Text(tag)),
                  ],
                ),
                if (film != null) Padding(padding: const EdgeInsets.only(top: 12), child: OutlinedButton.icon(
                  onPressed: film, icon: const Icon(Icons.play_circle_outline), label: const Text('Ver vídeo ilustrativo · receta base'))),
                const SizedBox(height: 20),
                _RecipeBox(title: '¿Cuántos nos sentamos a la mesa?', child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    IconButton.filledTonal(tooltip: 'Quitar una ración', onPressed: portions > 1 ? () => setState(() => _servings = portions - 1) : null, icon: const Icon(Icons.remove)),
                    Expanded(child: Text('$portions ${portions == 1 ? 'ración' : 'raciones'}', textAlign: TextAlign.center, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: _sage))),
                    IconButton.filledTonal(tooltip: 'Añadir una ración', onPressed: portions < 24 ? () => setState(() => _servings = portions + 1) : null, icon: const Icon(Icons.add)),
                  ]),
                  const SizedBox(height: 12),
                  Text('${recipe.kcal.round()} kcal en total · ${recipe.kcalPerServing.round()} kcal por ración', style: const TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  const Text('Las cantidades se ajustan al momento. La energía es aproximada; los tiempos de cocción no se multiplican por las raciones.', style: TextStyle(color: Color(0xFF68736D), height: 1.4)),
                ])),
                const SizedBox(height: 16),
                _RecipeBox(title: 'Ingredientes sobre la mesa', child: Column(children: [
                for (final item in recipe.ingredients)
                  CheckboxListTile(
                    value: prepared.contains(item.name),
                    onChanged: (v) => setState(() {
                      if (v == true) {
                        prepared.add(item.name);
                      } else {
                        prepared.remove(item.name);
                      }
                    }),
                    contentPadding: EdgeInsets.zero,
                    title: Text(item.name),
                    subtitle: Text('${_number(item.grams)} g · ${item.kcal.round()} kcal en esta cantidad'),
                    secondary: _IngredientPicture(item.name),
                  ),
                ])),
                const SizedBox(height: 16),
                _RecipeBox(title: 'Manos a la cocina', child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  if (portions != original.servings) Padding(padding: const EdgeInsets.only(bottom: 12), child: Text('Usa las cantidades de la lista ajustada. Las cantidades escritas en las instrucciones originales o en el vídeo corresponden a ${original.servings} raciones.')),
                  Text('${_doneSteps.length} de ${steps.length} pasos completados', style: const TextStyle(color: _sage)),
                  const SizedBox(height: 12),
                  for (var index = 0; index < steps.length; index++) Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Material(color: _doneSteps.contains(index) ? _sageLight : _cream, borderRadius: BorderRadius.circular(18), child: CheckboxListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      value: _doneSteps.contains(index),
                      onChanged: (done) => setState(() => done == true ? _doneSteps.add(index) : _doneSteps.remove(index)),
                      secondary: CircleAvatar(backgroundColor: _sage, foregroundColor: Colors.white, child: Text('${index + 1}')),
                      title: Text(steps[index], style: const TextStyle(fontSize: 15, height: 1.6)),
                    )),
                  ),
                ])),
                const SizedBox(height: 20),
                FilledButton.icon(
                  style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                  onPressed: _busy
                      ? null
                      : () => _recordRecipe(context, widget.journal, recipe),
                  icon: const Icon(Icons.restaurant),
                  label: const Text('Registrar comida consumida'),
                ),
                const SizedBox(height: 14),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                  onPressed: _busy ? null : () => _addToPlan(recipe),
                  icon: const Icon(Icons.bookmark_add_outlined),
                  label: const Text('Añadir al planificador'),
                ),
                const SizedBox(height: 14),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => GroceryComparisonPage(
                        recipe: recipe,
                        journal: widget.journal,
                      ),
                    ),
                  ),
                  icon: const Icon(Icons.shopping_cart_outlined),
                  label: const Text('Comparar supermercados'),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}
