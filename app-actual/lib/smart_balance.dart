part of 'main.dart';

const _goals = [
  'Alimentación equilibrada',
  'Mantenimiento',
  'Ganancia muscular',
  'Pérdida de grasa',
];
const _macroLabels = ['Proteínas', 'Carbohidratos', 'Grasas'];
const _sizes = {'Pequeña': 0.8, 'Estándar': 1.0, 'Grande': 1.3};

List<int> balanceGrams(int grams, List<double> weights) {
  if (weights.isEmpty) return [];
  final total = weights.reduce((a, b) => a + b);
  final raw = weights.map((w) => grams * w / total).toList();
  final result = raw.map((v) => v.floor()).toList();
  final order = List.generate(weights.length, (i) => i)
    ..sort((a, b) => (raw[b] - result[b]).compareTo(raw[a] - result[a]));
  final extra = grams - result.reduce((a, b) => a + b);
  for (final i in order.take(extra)) {
    result[i]++;
  }
  return result;
}

class _NutritionEditor extends StatefulWidget {
  const _NutritionEditor(this.name, this.original);
  final String name;
  final Map<String, dynamic> original;
  @override
  State<_NutritionEditor> createState() => _NutritionEditorState();
}

class _NutritionEditorState extends State<_NutritionEditor> {
  late final data = Map<String, dynamic>.from(widget.original);
  final form = GlobalKey<FormState>();
  late final energy = TextEditingController(
    text: data['target']?.toString() ?? '',
  );
  @override
  void dispose() {
    energy.dispose();
    super.dispose();
  }

  int? get age => int.tryParse(data['age'] ?? '');
  bool get adult => (age ?? 0) >= 18;
  bool get enabled => adult && data['count'] == true;
  double? value(String k) => _decimal(data[k] ?? '');
  int? get estimate {
    final h = value('height'), w = value('weight');
    if (!enabled ||
        data['sex'] == null ||
        h == null ||
        w == null ||
        age! < 19 ||
        age! > 78 ||
        h < 100 ||
        h > 250 ||
        w < 25 ||
        w > 350 ||
        !h.isFinite ||
        !w.isFinite ||
        data['special'] == true)
      return null;
    final base =
        ((10 * w +
                    6.25 * h -
                    5 * age! +
                    (data['sex'] == 'Masculino' ? 5 : -161)) *
                (data['activity'] as num? ?? 1.6))
            .round();
    if (base < 1500 || base > 4500) return null;
    return base;
  }

  bool get lossAllowed =>
      estimate != null &&
      estimate! >= 1800 &&
      value('weight')! * 10000 / (value('height')! * value('height')!) >= 20;
  EatingPlan get plan => switch (data['goal']) {
    'Ganancia muscular' => EatingPlan.slowBulk,
    'Pérdida de grasa' => EatingPlan.fatLoss,
    _ => EatingPlan.balanced,
  };
  Widget field(String k, String label, {bool numeric = false}) => TextFormField(
    key: ValueKey(k),
    initialValue: data[k] ?? '',
    decoration: InputDecoration(labelText: label),
    keyboardType: numeric
        ? const TextInputType.numberWithOptions(decimal: true)
        : TextInputType.text,
    onChanged: (s) => setState(() {
      data[k] = s.trim();
      if (k == 'age' && !adult) {
        data['count'] = false;
        data['goal'] = _goals.first;
        energy.clear();
      }
    }),
    validator: (s) {
      if (!numeric || s == null || s.trim().isEmpty) return null;
      if (k == 'age') return _validWhole(s, 0, 120);
      return _validDecimal(s, min: 0.1, max: k == 'height' ? 250 : 1000);
    },
  );
  @override
  Widget build(BuildContext context) {
    final base = estimate;
    final auto = base == null
        ? null
        : _planCalories(base, plan, lossAllowed).clamp(1500, 4500);
    return _SectionPage(
      maxWidth: 620,
      appBar: AppBar(title: Text('Perfil de ${widget.name}')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620),
          child: Form(
            key: form,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 12,
                children: [
                  const Text(
                    'Datos opcionales. Puedes organizar tus comidas y repartirlas sin contar calorías.',
                  ),
                  field('age', 'Edad en años', numeric: true),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Contar calorías'),
                    subtitle: !adult
                        ? const Text(
                            'Para activar el conteo, indica una edad adulta.',
                          )
                        : null,
                    value: enabled,
                    onChanged: adult
                        ? (v) => setState(() => data['count'] = v)
                        : null,
                  ),
                  DropdownButtonFormField<String>(
                    menuMaxHeight: 360,
                    borderRadius: const BorderRadius.all(Radius.circular(16)),
                    key: ValueKey(adult),
                    initialValue: adult
                        ? data['goal'] ?? _goals.first
                        : _goals.first,
                    decoration: const InputDecoration(labelText: 'Objetivo'),
                    items: [
                      for (final g in adult ? _goals : [_goals.first])
                        DropdownMenuItem(value: g, child: Text(g)),
                    ],
                    onChanged: (v) => setState(() => data['goal'] = v),
                  ),
                  DropdownButtonFormField<double>(
                    menuMaxHeight: 360,
                    borderRadius: const BorderRadius.all(Radius.circular(16)),
                    isExpanded: true,
                    initialValue: (data['activity'] as num?)?.toDouble() ?? 1.6,
                    decoration: const InputDecoration(
                      labelText: 'Actividad habitual',
                    ),
                    items: [
                      for (final a in _activity.entries)
                        DropdownMenuItem(value: a.key, child: Text(a.value)),
                    ],
                    onChanged: (v) => setState(() => data['activity'] = v),
                  ),
                  field('sport', 'Actividad física y frecuencia'),
                  field('dislike', 'Alimentos que prefieres evitar'),
                  const SizedBox(height: 16),
                  Text(
                    'Alergias e intolerancias',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  Wrap(
                    spacing: 6,
                    children: [
                      for (final label in _allergens.keys)
                        FilterChip(
                          label: Text(label),
                          selected: (data['allergies'] ?? []).contains(label),
                          onSelected: (v) => setState(() {
                            final labels = Set<String>.from(
                              data['allergies'] ?? [],
                            );
                            if (v) {
                              labels.add(label);
                            } else {
                              labels.remove(label);
                            }
                            data['allergies'] = labels.toList();
                          }),
                        ),
                    ],
                  ),
                  field('other', 'Otros alérgenos, separados por comas'),
                  if (enabled) ...[
                    field('height', 'Altura (cm)', numeric: true),
                    field('weight', 'Peso (kg)', numeric: true),
                    DropdownButtonFormField<String>(
                      menuMaxHeight: 360,
                      borderRadius: const BorderRadius.all(Radius.circular(16)),
                      initialValue: data['sex'],
                      decoration: const InputDecoration(
                        labelText: 'Sexo de referencia para estimar energía',
                      ),
                      items: [
                        for (final s in ['Femenino', 'Masculino'])
                          DropdownMenuItem(value: s, child: Text(s)),
                      ],
                      onChanged: (v) => setState(() => data['sex'] = v),
                    ),
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'Embarazo, lactancia o necesidades clínicas especiales',
                      ),
                      value: data['special'] == true,
                      onChanged: (v) => setState(() => data['special'] = v),
                    ),
                    if (auto != null) ...[
                      Text(
                        'Mantenimiento estimado · $base kcal al día (Mifflin–St Jeor).',
                      ),
                      if (plan == EatingPlan.fatLoss && !lossAllowed)
                        const Text(
                          'Usamos mantenimiento porque faltan las condiciones para estimar una reducción.',
                        ),
                      OutlinedButton(
                        onPressed: () => energy.text = '$auto',
                        child: Text('Usar referencia aproximada de $auto kcal'),
                      ),
                    ] else
                      const Text(
                        'La estimación requiere edad de 19 a 78 años, peso, altura y sexo de referencia. Se omite en situaciones especiales y fuera del intervalo de cálculo.',
                      ),
                    TextFormField(
                      controller: energy,
                      decoration: const InputDecoration(
                        labelText: 'Objetivo personal (kcal/día)',
                      ),
                      keyboardType: TextInputType.number,
                      validator: (v) => v == null || v.trim().isEmpty
                          ? null
                          : _validWhole(v, 1000, 7000),
                    ),
                    for (int i = 0; i < 3; i++)
                      field('m$i', '${_macroLabels[i]} (g/día)', numeric: true),
                  ],
                  const SizedBox(height: 20),
                  FilledButton(
                    onPressed: () {
                      if (!form.currentState!.validate()) return;
                      data['count'] = enabled;
                      data['target'] = enabled
                          ? int.tryParse(energy.text.trim())
                          : null;
                      data['base'] = base;
                      data['loss'] = lossAllowed;
                      data['plan'] = enabled
                          ? plan.name
                          : EatingPlan.balanced.name;
                      Navigator.pop(context, data);
                    },
                    child: const Text('Guardar perfil'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SmartBalance extends StatefulWidget {
  const _SmartBalance(this.journal, this.pantry, this.menu);
  final FoodJournal journal;
  final _PantryPageState? pantry;
  final _MenuCalendarState? menu;
  @override
  State<_SmartBalance> createState() => _BalanceState();
}

class _BalanceState extends State<_SmartBalance> {
  FoodJournal get journal => widget.journal;
  String selected = 'self';
  late Recipe? recipe = journal.recipes.firstOrNull;
  bool family = false, demo = false, saving = false;
  final absent = <String>{};
  final sizes = <String, String>{};
  final manual = <String, int>{};
  int cooked = 0, reserve = 0;
  final weight = TextEditingController(),
      left = TextEditingController(text: '0');
  @override
  void dispose() {
    weight.dispose();
    left.dispose();
    super.dispose();
  }

  Map<String, String> get people => demo
      ? {for (int i = 1; i <= 4; i++) 'demo$i': 'Persona $i'}
      : {
          'self': journal.displayName,
          for (final member in journal.members)
            if (member != journal.displayName) 'member:$member': member,
          for (final k in journal.profiles.keys)
            if (k.startsWith('guest:')) k: k.substring(6),
        };
  List<String> get present => family
      ? people.keys.where((id) => !absent.contains(id)).toList()
      : [selected];
  Map<String, dynamic> profile(String id) =>
      Map<String, dynamic>.from(journal.profiles[id] ?? {});
  bool counts(String id) =>
      !demo && (id == 'self' ? journal.counting : profile(id)['count'] == true);
  int? target(String id) => counts(id)
      ? (id == 'self' ? journal.target : profile(id)['target'])
      : null;
  List<Intake> meals(String id, DateTime d) => journal.entries
      .where((e) => e.person == (id == 'self' ? '' : id) && e.day == _dayKey(d))
      .toList();
  double consumed(String id) =>
      meals(id, DateTime.now()).fold<double>(0, (n, e) => n + e.kcal);
  Future<void> editProfile(String id, String name) async {
    final initial = profile(id);
    if (id == 'self') {
      initial['target'] = journal.target;
      initial['goal'] = switch (journal.eatingPlan) {
        EatingPlan.fatLoss || EatingPlan.definition => _goals[3],
        EatingPlan.slowBulk || EatingPlan.fastBulk => _goals[2],
        _ => initial['goal'] == _goals[1] ? _goals[1] : _goals[0],
      };
    }
    final saved = await Navigator.push<Map<String, dynamic>>(
      context,
      MaterialPageRoute(builder: (_) => _NutritionEditor(name, initial)),
    );
    if (!mounted || saved == null) return;
    final ok = await _saveFoodData(
      context,
      () => journal._save((d) {
        d['profiles'] = {...journal.profiles, id: saved};
        if (id == 'self') {
          d['target'] = saved['target'];
          d['allowLoss'] = saved['loss'];
          d['baseEnergy'] = saved['base'];
          d['eatingPlan'] = saved['plan'];
        }
      }),
    );
    if (mounted && ok)
      setState(() {
        selected = id;
        manual.clear();
      });
  }

  bool allowed(Recipe r, String id) {
    if (demo) return true;
    return _kitchenAllows(journal.kitchenProfile, r) &&
        !r.ingredients.any(
          (i) => journal.excluded.any((x) => _matchesName(i.name, x)),
        ) &&
        journal.allowsForProfile(r, id);
  }

  final nutrientCache = <Recipe, List<double?>>{};
  List<double?> macros(Recipe r) =>
      nutrientCache.putIfAbsent(r, () => calculateMacros(r));
  List<double?> calculateMacros(Recipe r) {
    final totals = <double?>[0, 0, 0];
    for (final ingredient in r.ingredients) {
      final product = widget.pantry?._items
          .where(
            (i) =>
                _normalize(i.name) == _normalize(ingredient.name) &&
                i.product['verified'] == true &&
                i.product['basis'] != 'ml',
          )
          .firstOrNull
          ?.product;
      final values = product?['values'] as List?;
      for (int i = 0; i < 3; i++) {
        final v = values != null && values.length > i + 1
            ? values[i + 1]
            : i == 0
            ? journal.nutritionFor(ingredient.name, liquid: false)?.protein
            : null;
        if (v is! num) {
          totals[i] = null;
        } else if (totals[i] != null) {
          totals[i] = totals[i]! + v * ingredient.grams / 100;
        }
      }
    }
    return totals;
  }

  double? missing(String id, int i) {
    final goal = _decimal(profile(id)['m$i'] ?? '');
    if (!counts(id) || goal == null) return null;
    final eaten = meals(id, DateTime.now());
    if (eaten.any((e) => e.macros.length <= i || e.macros[i] == null))
      return null;
    return goal - eaten.fold<double>(0, (sum, e) => sum + e.macros[i]!);
  }

  double factor(String id, Recipe r) {
    final size = sizes[id] ?? 'Automática';
    if (_sizes.containsKey(size)) return _sizes[size]!;
    if (!counts(id)) return 1;
    final kcal = target(id);
    final remainingMeals = (3 - meals(id, DateTime.now()).length).clamp(1, 3);
    final ratios = <double>[];
    if (kcal != null && r.kcalPerServing > 0)
      ratios.add((kcal - consumed(id)) / remainingMeals / r.kcalPerServing);
    final nutrients = macros(r);
    for (int i = 0; i < 3; i++) {
      final need = missing(id, i);
      if (need != null && (nutrients[i] ?? 0) > 0)
        ratios.add(need / remainingMeals * r.servings / nutrients[i]!);
    }
    if (ratios.isEmpty) return 1;
    return (ratios.reduce((a, b) => a + b) / ratios.length)
        .clamp(.8, 1.3)
        .toDouble();
  }

  double score(Recipe r) {
    final pantry =
        widget.pantry?._items
            .where((i) => (i.daysLeft ?? 0) >= 0)
            .map((i) => i.name)
            .toList() ??
        [];
    final cost = widget.menu?.costs[r.id];
    final budget = _decimal(journal.kitchenProfile['amount'] ?? '');
    final days = journal.kitchenProfile['period'] == 'Mensual'
        ? DateTime(DateTime.now().year, DateTime.now().month + 1, 0).day
        : 7;
    final maxCost = budget == null
        ? null
        : budget / days / (widget.menu?.defaultPeople ?? 1) / 3;
    double score =
        _Suggestion(r, pantry).coverage * 3 +
        _mealPreference(journal.kitchenProfile, r) * .3;
    if (maxCost != null && cost != null && cost > maxCost)
      score -= cost - maxCost;
    for (final id in present) {
      final goal = target(id);
      if (goal != null)
        score -=
            (r.kcalPerServing * factor(id, r) -
                    (goal - consumed(id)) /
                        (3 - meals(id, DateTime.now()).length).clamp(1, 3))
                .abs() /
            500;
      if (counts(id) && profile(id)['goal'] == _goals[2])
        score += (macros(r)[0] ?? 0) / r.servings / 30;
    }
    return score;
  }

  Future<void> logMeal(String id) async {
    final form = GlobalKey<FormState>();
    final values = <String, String>{};
    final fields = [
      'Comida',
      if (counts(id)) ...['Energía (kcal)', ..._macroLabels],
    ];
    final entry = await showDialog<Intake>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Comida de ${people[id]}'),
        scrollable: true,
        content: Form(
          key: form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final name in fields)
                TextFormField(
                  decoration: InputDecoration(
                    labelText: _macroLabels.contains(name)
                        ? '$name (g, opcional)'
                        : name,
                  ),
                  keyboardType: name == 'Comida'
                      ? TextInputType.text
                      : const TextInputType.numberWithOptions(decimal: true),
                  onChanged: (s) => values[name] = s.trim(),
                  validator: (s) => name == 'Comida'
                      ? _requiredText(s)
                      : _macroLabels.contains(name) && (s ?? '').trim().isEmpty
                      ? null
                      : _validDecimal(s, min: 0, max: 10000),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              if (!form.currentState!.validate()) return;
              Navigator.pop(
                ctx,
                Intake(
                  values['Comida']!,
                  _decimal(values['Energía (kcal)'] ?? '') ?? 0,
                  _dayKey(DateTime.now()),
                  person: id == 'self' ? '' : id,
                  macros: [
                    for (final k in _macroLabels) _decimal(values[k] ?? ''),
                  ],
                ),
              );
            },
            child: const Text('Registrar'),
          ),
        ],
      ),
    );
    if (entry == null || !mounted) return;
    await _saveFoodData(context, () => journal.addIntake(entry));
    if (mounted) setState(() {});
  }

  Widget progress(String id) {
    final now = DateTime.now(), today = meals(id, now), goal = target(id);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Hoy · ${today.length} comidas',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        if (counts(id)) ...[
          Text(
            '${_number(consumed(id))} kcal${goal == null ? '' : ' de $goal · ${_number((goal - consumed(id)).clamp(0, goal))} pendientes'}',
          ),
          if (goal != null && goal > 0)
            LinearProgressIndicator(
              value: (consumed(id) / goal).clamp(0.0, 1.0),
            ),
          for (int i = 0; i < 3; i++)
            if (_decimal(profile(id)['m$i'] ?? '') != null)
              Text(
                '${_macroLabels[i]} · ${missing(id, i) == null ? 'Datos incompletos' : '${_number(missing(id, i)!.clamp(0, double.infinity))} g pendientes'} de ${profile(id)['m$i']} g',
              ),
        ],
        TextButton.icon(
          onPressed: () => logMeal(id),
          icon: const Icon(Icons.add),
          label: const Text('Registrar otra comida'),
        ),
        for (final entry in today)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(entry.name),
            trailing: IconButton(
              tooltip: 'Quitar del diario',
              icon: const Icon(Icons.remove_circle_outline),
              onPressed: () async {
                await _saveFoodData(context, () => journal.removeIntake(entry));
                if (mounted) setState(() {});
              },
            ),
          ),
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          title: const Text('Últimos siete días'),
          children: [
            for (int n = 0; n < 7; n++)
              Builder(
                builder: (_) {
                  final day = DateTime(now.year, now.month, now.day - n),
                      entries = meals(id, day);
                  final kcal = entries.fold<double>(
                    0,
                    (sum, e) => sum + e.kcal,
                  );
                  return ListTile(
                    title: Text(
                      '${day.day}/${day.month} · ${entries.length} comidas',
                    ),
                    subtitle: counts(id)
                        ? Text(
                            '${_number(kcal)} kcal${goal == null ? '' : ' de $goal'}',
                          )
                        : null,
                  );
                },
              ),
          ],
        ),
      ],
    );
  }

  Future<void> record(Recipe r, Map<String, int> portions, double scale) async {
    if (saving || demo) return;
    setState(() => saving = true);
    final day = _dayKey(DateTime.now()), nutrients = macros(r);
    final entries = <Intake>[];
    for (final e in portions.entries) {
      final ratio = scale * e.value / cooked;
      entries.add(
        Intake(
          '${r.name} · ${e.value} g',
          counts(e.key) ? r.kcal * ratio : 0,
          day,
          person: e.key == 'self' ? '' : e.key,
          macros: counts(e.key)
              ? [for (final v in nutrients) v == null ? null : v * ratio]
              : [],
        ),
      );
    }
    final ok = await _saveFoodData(
      context,
      () => journal._save(
        (data) => data['entries'] = [...journal.entries, ...entries],
      ),
    );
    if (!mounted) return;
    if (ok && reserve > 0) {
      final p = widget.pantry;
      final added =
          p != null &&
          await p._write([
            ...p._items,
            PantryItem(
              'Sobras de ${r.name}',
              amount: reserve.toDouble(),
              unit: 'g',
              location: 'Nevera',
              group: PantryGroup.chilled,
              bought: DateTime.now(),
            ),
          ]);
      if (mounted && !added)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Comidas registradas. Añade las sobras a la nevera manualmente.',
            ),
          ),
        );
    }
    if (!mounted) return;
    if (ok) {
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Raciones registradas en cada diario.')),
      );
    } else
      setState(() => saving = false);
  }

  @override
  Widget build(BuildContext context) {
    final guests = present;
    final r = recipe;
    final excluded = r == null
        ? <String>[]
        : guests.where((id) => !allowed(r, id)).toList();
    final options = demo
        ? <(Recipe, double)>[]
        : [
            for (final option in journal.recipes)
              if (guests.every((id) => allowed(option, id)))
                (option, score(option)),
          ];
    options.sort((a, b) => b.$2.compareTo(a.$2));
    final weights = {
      if (r != null)
        for (final id in guests) id: factor(id, r),
    };
    final free = guests.where((id) => !manual.containsKey(id)).toList();
    final remaining =
        cooked -
        reserve -
        guests.fold<int>(0, (s, id) => s + (manual[id] ?? 0));
    final valid =
        guests.isNotEmpty &&
        cooked > 0 &&
        reserve >= 0 &&
        remaining >= free.length &&
        (free.isNotEmpty || remaining == 0);
    final parts = valid
        ? balanceGrams(remaining, [for (final id in free) weights[id] ?? 1])
        : <int>[];
    final portions = {
      if (valid)
        for (final id in guests) id: manual[id] ?? parts[free.indexOf(id)],
    };
    final scale = r == null
        ? 0.0
        : weights.values.fold<double>(0, (s, v) => s + v) / r.servings;
    final title = Theme.of(context).textTheme.titleLarge;
    return _SectionPage(
      maxWidth: _TableStyle.page,
      appBar: AppBar(title: const Text('SmartBalance')),
      body: _WorkspaceColumns(
        frameSections: true,
        sections: [('Comensales', [
              Text('Quién come hoy', style: title),
              const SizedBox(height: 12),
              Wrap(spacing:8,runSpacing:4,
                children: [
                  for (final mode in ['Individual', 'Familiar', 'Ejemplo'])
                    ChoiceChip(
                      label: Text(mode),
                      selected:
                          mode ==
                          (demo
                              ? 'Ejemplo'
                              : family
                              ? 'Familiar'
                              : 'Individual'),
                      onSelected: (_) => setState(() {
                        if (demo && mode != 'Ejemplo') {
                          weight.clear();
                          cooked = 0;
                          reserve = 0;
                          left.text = '0';
                        }
                        demo = mode == 'Ejemplo';
                        family = mode != 'Individual';
                        manual.clear();
                        absent.clear();
                        sizes.clear();
                        if (demo) {
                          sizes.addAll({
                            'demo1': 'Pequeña',
                            'demo2': 'Estándar',
                            'demo3': 'Grande',
                            'demo4': 'Estándar',
                          });
                          weight.text = '1200';
                          cooked = 1200;
                          left.text = '0';
                          reserve = 0;
                        }
                      }),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              if (!demo) ...[
                DropdownButtonFormField<String>(
                  menuMaxHeight: 360,
                  borderRadius: const BorderRadius.all(Radius.circular(16)),
                  key: ValueKey(selected),
                  isExpanded: true,
                  initialValue: selected,
                  decoration: const InputDecoration(
                    labelText: 'Perfil nutricional',
                  ),
                  items: [
                    for (final entry in people.entries)
                      DropdownMenuItem(
                        value: entry.key,
                        child: Text(entry.value),
                      ),
                  ],
                  onChanged: (v) => setState(() {
                    selected = v!;
                    manual.clear();
                  }),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  children: [
                    TextButton.icon(
                      icon: const Icon(Icons.tune),
                      label: const Text('Editar perfil'),
                      onPressed: () => editProfile(selected, people[selected]!),
                    ),
                    TextButton.icon(
                      icon: const Icon(Icons.person_add_outlined),
                      label: const Text('Añadir comensal'),
                      onPressed: () async {
                        final name = await _foodInput(
                          context,
                          title: 'Nuevo comensal',
                          label: 'Nombre',
                          initial: '',
                          validator: (v) =>
                              people.values.any(
                                (n) => _normalize(n) == _normalize(v ?? ''),
                              )
                              ? 'Este nombre ya existe'
                              : _requiredText(v),
                        );
                        if (mounted && name != null)
                          await editProfile(
                            'guest:${name.trim()}',
                            name.trim(),
                          );
                      },
                    ),
                  ],
                ),
                if (!family) ...[const Divider(height: 32), progress(selected)],
              ] else
                const Text('Simulación de reparto proporcional. Cambia el peso o las raciones para probar.'),
            ]),
            if (!demo) ('Receta', [
                Text('Qué cocinar', style: title),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  menuMaxHeight: 360,
                  borderRadius: const BorderRadius.all(Radius.circular(16)),
                  key: ValueKey(r?.id),
                  isExpanded: true,
                  initialValue: r?.id,
                  items: [
                    for (final dish in journal.recipes)
                      DropdownMenuItem(
                        value: dish.id,
                        child: Text(dish.name, overflow: TextOverflow.ellipsis),
                      ),
                  ],
                  onChanged: (id) => setState(() {
                    recipe = journal.findRecipe(id!);
                    manual.clear();
                  }),
                ),
                if (excluded.isNotEmpty)
                  Text(
                    'Revisa las alergias o preferencias de ${excluded.map((id) => people[id]).join(', ')}. No podemos recomendar este plato para todo el grupo.',
                    style: TextStyle(color: _colors(context).error),
                  ),
                if (options.isEmpty)
                  const Text(
                    'Ninguna receta cumple todos los filtros. Revisa las restricciones antes de servir.',
                  ),
                const SizedBox(height: 16),
                for (final choice in options.where((o) => o.$1 != r).take(3))
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(choice.$1.name),
                    subtitle: Text(
                      [
                        if (widget.menu?.costs[choice.$1.id]
                            case final double cost)
                          '≈ ${_euros(cost * 100)} por ración',
                        '${_Suggestion(choice.$1, widget.pantry?._items.where((i) => (i.daysLeft ?? 0) >= 0).map((i) => i.name).toList() ?? []).missing.length} ingredientes pendientes',
                      ].join(' · '),
                    ),
                    trailing: const Icon(Icons.swap_horiz),
                    onTap: () => setState(() {
                      recipe = choice.$1;
                      manual.clear();
                    }),
                  ),
                const SizedBox(height: 16),
                const Text(
                  'El filtro revisa los ingredientes conocidos. Comprueba las etiquetas y posibles trazas.',
                ),
            ]),
            ('Reparto', [
              if (r != null) ...[
                Text('Reparto · ${guests.length} ${guests.length == 1 ? 'comensal' : 'comensales'}', style: title),
                const SizedBox(height: 18),
                _AdaptiveFields(first: TextField(
                  controller: weight,
                  decoration: const InputDecoration(
                    floatingLabelBehavior: FloatingLabelBehavior.always,
                    labelText: 'Peso total cocinado (g)',
                  ),
                  keyboardType: TextInputType.number,
                  onChanged: (v) =>
                      setState(() => cooked = int.tryParse(v) ?? 0),
                ), second: TextField(
                  controller: left,
                  decoration: const InputDecoration(
                    floatingLabelBehavior: FloatingLabelBehavior.always,
                    labelText: 'Reservar como sobras (g)',
                  ),
                  keyboardType: TextInputType.number,
                  onChanged: (v) =>
                      setState(() => reserve = int.tryParse(v) ?? -1),
                )),
                const SizedBox(height: 10),
                for (final id in family ? people.keys : [selected])
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              if (family)
                                Checkbox(
                                  value: !absent.contains(id),
                                  onChanged: (v) => setState(() {
                                    if (v == true) {
                                      absent.remove(id);
                                    } else {
                                      absent.add(id);
                                      manual.remove(id);
                                    }
                                  }),
                                ),
                              Expanded(
                                child: Text(
                                  people[id]!,
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleMedium,
                                ),
                              ),
                              if (portions.containsKey(id))
                                Text('${portions[id]} g', style: title),
                            ],
                          ),
                          if (guests.contains(id)) ...[
                            Wrap(
                              spacing: 12, runSpacing: 12,
                              children: [
                                for (final size in [
                                  'Automática',
                                  ..._sizes.keys,
                                ])
                                  ChoiceChip(
                                    label: Text(size),
                                    selected:
                                        !manual.containsKey(id) &&
                                        (sizes[id] ?? 'Automática') == size,
                                    onSelected: (_) => setState(() {
                                      sizes[id] = size;
                                      manual.remove(id);
                                    }),
                                  ),
                                TextButton(
                                  onPressed: () async {
                                    final val = await _foodInput(
                                      context,
                                      title: 'Ajustar ración',
                                      label: 'Gramos para ${people[id]}',
                                      initial: '${portions[id] ?? 1}',
                                      validator: (v) => _validWhole(
                                        v,
                                        1,
                                        cooked > 0 ? cooked : 1,
                                      ),
                                      keyboard: TextInputType.number,
                                    );
                                    if (mounted && val != null)
                                      setState(
                                        () => manual[id] = int.parse(val),
                                      );
                                  },
                                  child: const Text('Fijar gramos'),
                                ),
                              ],
                            ),
                            Text(
                              manual.containsKey(id)
                                  ? 'Cantidad fijada a mano.'
                                  : (sizes[id] ?? 'Automática') != 'Automática'
                                  ? 'Tamaño elegido · ×${_number(weights[id]!)}'
                                  : target(id) == null
                                  ? 'Reparto por raciones · ×${_number(weights[id]!)}'
                                  : 'Quedan ${_number((target(id)! - consumed(id)).clamp(0, double.infinity))} kcal para ${(3 - meals(id, DateTime.now()).length).clamp(1, 3)} comidas previstas. Ajuste por energía y macros disponibles · ×${_number(weights[id]!)}',
                            ),
                            if (valid && counts(id))
                              for (int i = 0; i < 3; i++)
                                if (macros(r)[i] != null)
                                  Text(
                                    '${_macroLabels[i]} · ${_number(macros(r)[i]! * scale * portions[id]! / cooked)} g',
                                  ),
                            if (valid && counts(id))
                              Text(
                                '≈ ${_number(r.kcal * scale * portions[id]! / cooked)} kcal',
                              ),
                          ],
                        ],
                      ),
                    ),
                  ),
                const SizedBox(height: 12),
                if (weight.text.isEmpty)
                  const Text(
                    'Pesa la receta ya cocinada para calcular los gramos que debes servir.',
                  )
                else if (!valid)
                  const Text(
                    'Revisa el peso, los gramos fijos y las sobras. Cada asistente debe recibir al menos un gramo.',
                  ),
                if (!demo && guests.isNotEmpty) ...[
                  if (guests.any(
                    (id) =>
                        counts(id) &&
                        [0, 1, 2].any(
                          (i) =>
                              missing(id, i) != null &&
                              missing(id, i)! > 0 &&
                              macros(r)[i] == 0,
                        ),
                  ))
                    const Text(
                      'La receta no aporta todos los nutrientes que quedan pendientes. Considera otra opción para completar el día.',
                    ),
                  const Divider(height: 32),
                  Text(
                    family
                        ? 'Ingredientes para el grupo'
                        : 'Ingredientes para tu ración',
                    style: title,
                  ),
                  const SizedBox(height: 12),
                  for (final i in r.ingredients)
                    Padding(padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(spacing: 12, children: [
                        Expanded(child: Text(i.name)),
                        Text('${_number(i.grams * scale)} g'),
                      ])),
                  const SizedBox(height: 12),
                  if (guests.any(counts) && macros(r).contains(null))
                    const Text(
                      'Datos nutricionales parciales. Los nutrientes sin información quedan fuera del cálculo.',
                    ),
                  if (valid &&
                      guests.any(
                        (id) =>
                            target(id) != null &&
                            consumed(id) +
                                    r.kcal * scale * portions[id]! / cooked >
                                target(id)!,
                      ))
                    const Text(
                      'Con este reparto se supera al menos una referencia diaria. Puedes reservar más sobras o elegir otra receta.',
                    ),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed:
                        valid &&
                            !saving &&
                            excluded.isEmpty &&
                            portions.values.every((g) => g > 0)
                        ? () => record(r, portions, scale)
                        : null,
                    child: const Text('Registrar raciones consumidas'),
                  ),
                ],
              ],
            ]),
        ],
      ),
    );
  }
}
