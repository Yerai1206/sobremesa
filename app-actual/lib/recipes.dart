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
                _decimal(fields.energy.text)??0,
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
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('«${_name.text.trim()}» ya está en tu recetario.')));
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
    return _SectionPage(
      maxWidth: 700,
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
                    menuMaxHeight: 360,
                    borderRadius: const BorderRadius.all(Radius.circular(16)),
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
                    menuMaxHeight: 360,
                    borderRadius: const BorderRadius.all(Radius.circular(16)),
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
                  if(widget.journal.counting) const Text(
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
                                if(widget.journal.counting) Expanded(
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
              if (validTotal && widget.journal.counting)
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
          content: Text('No pudimos guardar el cambio. Vuelve a intentarlo.'),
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
    required this.recipeId, this.onChef,
    required this.onPlan,
  });

  final FoodJournal journal;
  final String recipeId;
  final void Function(Recipe,int)? onChef;
  final Future<bool> Function(Recipe) onPlan;

  @override
  State<RecipeDetailPage> createState() => _RecipeDetailPageState();
}

class _RecipeDetailPageState extends State<RecipeDetailPage> {
  final prepared = <String>{};
  bool _busy = false;
  int? _servings;
  final _doneSteps = <int>{};

  Future<void> _swapPoultry(Recipe original, Ingredient ingredient) async {
    final chicken = _normalize(ingredient.name).contains('pavo');
    final replacement = chicken ? 'Pechuga de pollo' : 'Pavo picado';
    final energy = chicken ? 120.0 : 140.0;
    final updated = Recipe(
      id: original.id,
      name: original.name.replaceAll(chicken ? 'pavo' : 'pollo', chicken ? 'pollo' : 'pavo'),
      servings: original.servings,
      kind: original.kind,
      ingredients: [for (final item in original.ingredients)
        if (identical(item, ingredient)) Ingredient(replacement, item.grams, energy) else item],
      steps: original.steps.replaceAll(chicken ? 'pavo' : 'pollo', chicken ? 'pollo' : 'pavo'),
      minutes: original.minutes, difficulty: original.difficulty, tags: original.tags,
    );
    await _saveFoodData(context, () => widget.journal.saveRecipe(updated));
  }

  Future<void> _addToPlan(Recipe recipe) async {
    setState(() => _busy = true);
    final saved = await widget.onPlan(recipe);
    if (!mounted) return;
    setState(() => _busy = false);
    if (saved) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('«${recipe.name}» ya está en tu planificador.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.journal,
    builder: (context, _) {
      final original = widget.journal.findRecipe(widget.recipeId);
      if (original == null) return _SectionPage(
        maxWidth: _TableStyle.page,
        appBar: AppBar(title: const Text('Receta')),
        body: Center(child: Padding(padding: const EdgeInsets.all(24), child: Column(mainAxisSize: MainAxisSize.min, children: [
          Image.asset('assets/branding/puchero.png', height: 110, excludeFromSemantics: true),
          const SizedBox(height: 16),
          const Text('Esta receta ya no está disponible.', textAlign: TextAlign.center),
          const SizedBox(height: 16),
          if (Navigator.canPop(context)) OutlinedButton(onPressed: () => Navigator.pop(context), child: const Text('Volver al recetario')),
        ]))),
      );
      final portions = _servings ?? original.servings;
      final factor = portions / original.servings;
      final recipe = Recipe(id: original.id, name: original.name, servings: portions,
        kind: original.kind, ingredients: [for (final i in original.ingredients) Ingredient(i.name, i.grams * factor, i.kcalPer100g)],
        steps: original.steps, minutes: original.minutes, difficulty: original.difficulty, tags: original.tags);
      final steps = _cookingSteps(recipe);
      final photo = _dishPhoto(recipe.id);
      final film = _dishFilm(recipe.id);
      return _SectionPage(
        maxWidth: _TableStyle.page,
        appBar: AppBar(
          title: const Text('Receta'),
          actions: [
            IconButton(
              tooltip: widget.journal.favorites.contains(original.id) ? 'Quitar de favoritos' : 'Añadir a favoritos',
              icon: Icon(widget.journal.favorites.contains(original.id) ? Icons.favorite : Icons.favorite_border),
              onPressed: () => _saveFoodData(context, () => widget.journal.toggleFavorite(original.id)),
            ),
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
        body: _WorkspaceColumns(
          sections: [('Ficha', [
                ClipRRect(borderRadius: BorderRadius.circular(24), child:
                  photo != null ? Image.asset(photo, height: 260, width: double.infinity, fit: BoxFit.cover) :
                  Container(height: 150, color: _colors(context).primaryContainer, child: Center(child: Image.asset('assets/branding/puchero.png', height: 110, excludeFromSemantics: true)))),
                const SizedBox(height: 16),
                Text(
                  recipe.name,
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const SizedBox(height:8),
                Text(style:_TableStyle.numbers.copyWith(color:_colors(context).onSurfaceVariant),
                  !widget.journal.counting?'${recipe.kind.label} · ${recipe.servings} raciones':'${recipe.kind.label} · ${recipe.servings} raciones · ${recipe.kcalPerServing.round()} kcal por ración',
                ),
                Wrap(
                  spacing: 12, runSpacing: 10,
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
                if(widget.onChef != null && original.steps.trim().isNotEmpty) FilledButton.icon(onPressed:()=>widget.onChef!(original,portions),icon:const Icon(Icons.soup_kitchen_outlined),label:const Text('Modo chef')),
                if (film != null) Padding(padding: const EdgeInsets.only(top: 12), child: OutlinedButton.icon(
                  onPressed: film, icon: const Icon(Icons.play_circle_outline), label: const Text('Ver vídeo ilustrativo · receta base'))),
                const SizedBox(height: 20),
                _RecipeBox(title: '¿Cuántos nos sentamos a la mesa?', child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    IconButton.filledTonal(tooltip: 'Quitar una ración', onPressed: portions > 1 ? () => setState(() => _servings = portions - 1) : null, icon: const Icon(Icons.remove)),
                    Expanded(child: Text('$portions ${portions == 1 ? 'ración' : 'raciones'}', textAlign: TextAlign.center, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: _colors(context).primary))),
                    IconButton.filledTonal(tooltip: 'Añadir una ración', onPressed: portions < 24 ? () => setState(() => _servings = portions + 1) : null, icon: const Icon(Icons.add)),
                  ]),
                  const SizedBox(height: 12),
                  if(widget.journal.counting) Text('${recipe.kcal.round()} kcal en total · ${recipe.kcalPerServing.round()} kcal por ración', style: const TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  Text('Las cantidades de la lista se ajustan a las raciones. Las cantidades indicadas en los pasos corresponden a la receta original. La energía es aproximada y puede variar según los productos y la preparación.', style: TextStyle(color: _colors(context).onSurfaceVariant, height: 1.4)),
                ])),
          ]), ('Ingredientes', [
                _RecipeBox(title: 'Ingredientes sobre la mesa', child: Column(children: [
                for (final item in recipe.ingredients)
                  Column(children: [CheckboxListTile(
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
                    subtitle: Text(!widget.journal.counting?'${_number(item.grams)} g':'${_number(item.grams)} g · ${item.kcal.round()} kcal en esta cantidad'),
                    secondary: _IngredientPicture(item.name),
                  ),
                  if (original.id == 'macarrones-fit' && (item.name == 'Pavo picado' || item.name == 'Pechuga de pollo'))
                    Column(children: [
                    _FoodNutritionTag(item.name, widget.journal, liquid: false),
                    Align(alignment: Alignment.centerRight, child: TextButton.icon(
                      onPressed: () => _swapPoultry(original, original.ingredients.firstWhere((i) => i.name == item.name)),
                      icon: const Icon(Icons.swap_horiz),
                      label: Text(item.name == 'Pavo picado' ? 'Cambiar por pollo picado' : 'Cambiar por pavo picado'),
                    )),
                    ]),
                  ]),
                ])),
                const SizedBox(height: 16),
                if (_recipeOrigins[original.id] case final url?) ListTile(
                  title: const Text('Adaptación de RecetasGratis'),
                  subtitle: const Text('Raciones, pesos y pasos adaptados. Energía aproximada a partir de los ingredientes.'),
                  trailing: const Icon(Icons.open_in_new),
                  onTap: () => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
                ),
          ]), ('Preparación', [
                _RecipeBox(title: 'Manos a la cocina', child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  if (portions != original.servings) Padding(padding: const EdgeInsets.only(bottom: 12), child: Text('Usa las cantidades de la lista ajustada. Las cantidades escritas en las instrucciones originales o en el vídeo corresponden a ${original.servings} raciones.')),
                  Text('${_doneSteps.length} de ${steps.length} pasos completados', style: TextStyle(color: _colors(context).primary)),
                  const SizedBox(height: 12),
                  for (var index = 0; index < steps.length; index++) Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Material(color: _doneSteps.contains(index) ? _colors(context).primaryContainer : _colors(context).surface, borderRadius: BorderRadius.circular(18), child: CheckboxListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      value: _doneSteps.contains(index),
                      onChanged: (done) => setState(() => done == true ? _doneSteps.add(index) : _doneSteps.remove(index)),
                      secondary: CircleAvatar(backgroundColor: _forest, foregroundColor: Colors.white, child: Text('${index + 1}')),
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
          ])],
        ),
      );
    },
  );
}
