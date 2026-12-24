part of 'main.dart';

List<String> _picks(Map<String, String> answers, String key) =>
    (answers[key] ?? '').split(' · ').where((s) => s.isNotEmpty).toList();
List<String> _foods(String? input) => (input ?? '')
    .split(RegExp('[,;\n]'))
    .map(_normalize)
    .where((s) => s.isNotEmpty)
    .toList();

const _allergens = {
  'Gluten': 'trigo|avena|pan|pasta|macarrones|cuscus|noquis|salsa de soja|cebada|centeno|espelta',
  'Lactosa': 'leche|yogur|queso|parmesano|mozzarella|ricotta|kefir|mantequilla|nata|pesto',
  'Leche': 'leche|yogur|queso|parmesano|mozzarella|ricotta|kefir|mantequilla|nata|pesto',
  'Huevo': 'huevo|noquis|pasta|macarrones|mayonesa',
  'Pescado': 'atun|salmon|merluza|pescado|bacalao|sardina|anchoa|caballa',
  'Crustáceos': 'gamba|langostino|cangrejo|camaron',
  'Moluscos': 'mejillon|almeja|calamar|pulpo|sepia',
  'Frutos de cáscara':
      'almendra|nueces|nuez|pistacho|avellana|anacardo|pesto|piñon',
  'Cacahuete': 'cacahuete|mani',
  'Soja': 'soja|tofu|tempeh',
  'Sésamo': 'sesamo|tahini',
  'Apio': 'apio',
  'Mostaza': 'mostaza',
  'Altramuces': 'altramuz|altramuces',
  'Sulfitos': 'vino|vinagre|sulfito',
};
const _plantIngredients =
    'aceite de oliva|aceitunas|aguacate|ajo|albahaca|almendras|alubias cocidas|arroz|avena|berenjena|boniato|brocoli|calabacin|calabaza|canela|cebolla|cebollino|champiñones|comino|cuscus|eneldo|esparragos|espinacas|fresas|garbanzos cocidos|guisantes|lechuga|lentejas cocidas|limon|mango|manzana|melocoton|nueces|oregano|patata|pepino|pera|pimenton|pimiento|platano|puerro|quinoa|sal|sesamo|setas|tahini|tofu|tomate|tomates cherry|zanahoria';
final _plants = _plantIngredients.split('|').toSet()
  ..addAll([
    'aceite de oliva virgen extra',
    'pimiento asado',
    'tomate maduro',
    'tomate triturado',
  ]);
bool _kitchenAllows(Map<String, String> a, Recipe r) {
  if (a.isEmpty) return true;
  final names = r.ingredients.map((i) => _normalize(i.name)).toList();
  bool contains(String term) => names.any((s) => s.contains(term));
  for (final term in _foods(a['otherAllergy'])) {
    final group = _allergens.entries
        .where((e) => _normalize(e.key) == term)
        .firstOrNull;
    if (group != null) {
      if (group.value.split('|').any(contains)) return false;
    } else if (!Recipe.examples.any(
      (recipe) => recipe.ingredients.any((i) => _normalize(i.name) == term),
    )) {
      // An unrecognised restriction needs clarification before suggesting a dish.
      return false;
    }
  }
  if (_foods(a['dislike']).any(contains) ||
      _foods(a['otherAllergy']).any(contains))
    return false;
  final allergies = _picks(a, 'allergy');
  if (allergies.isNotEmpty || (a['otherAllergy'] ?? '').isNotEmpty) {
    // Composed products and user recipes without a reviewed ingredient list are not auto-selected.
    final original = Recipe.examples.where((e) => e.id == r.id).firstOrNull;
    if (original == null ||
        jsonEncode(original.ingredients) != jsonEncode(r.ingredients))
      return false;
    if (names.any(
      (s) => [
        'pesto',
        'curry',
        'salsa',

        'ñoquis',
        'jamon',
        'tortillas de trigo',
      ].any(s.contains),
    ))
      return false;
    if (allergies.any(
      (label) => (_allergens[label] ?? '').split('|').any(contains),
    ))
      return false;
  }
  if (a['diet'] == 'Vegana' || a['diet'] == 'Vegetariana') {
    final dairyEgg = {
      'huevos',
      'yogur natural',
      'mozzarella',
      'parmesano',
      'ricotta',
      'kefir',
      'leche',
      'mantequilla',
    };
    if (!names.every(
      (s) =>
          _plants.contains(s) ||
          (a['diet'] == 'Vegetariana' && dairyEgg.contains(s)),
    ))
      return false;
  }
  return true;
}

bool _fitsKitchenMenu(Map<String, String> a, Recipe r) {
  if (!_kitchenAllows(a, r)) return false;
  final minutes = int.tryParse(a['minutes'] ?? '');
  if (minutes != null && (r.minutes == null || r.minutes! > minutes))
    return false;
  final equipment = _picks(a, 'equipment');
  final steps = _normalize('${r.name} ${r.steps}');
  if (equipment.isNotEmpty) {
    const requirements = {
      'Horno': 'horno|hornea|gratina|rostiza',
      'Placa de cocina': 'sart[eé]n|plancha|saltea|sofr[ií]|hirviendo|cuece|hierve',
      'Batidora': 'batidora|tritura',
      'Microondas': 'microondas',
      'Airfryer': 'airfryer|freidora de aire',
      'Olla a presión': 'olla a presion',
      'Thermomix': 'thermomix',
    };
    for (final entry in requirements.entries) {
      if (!equipment.contains(entry.key) && RegExp(entry.value).hasMatch(steps)) return false;
    }
  }  return true;
}

int _mealPreference(Map<String, String> a, Recipe r) {
  final names = _normalize(r.ingredients.map((i) => i.name).join(' '));
  final goals = _picks(a, 'goals');
  return _foods(a['like']).where(names.contains).length * 5 +
      (goals.contains('Ganar músculo') && r.tags.contains('Ganancia muscular')
          ? 3
          : 0) +
      (goals.contains('Ahorrar') &&
              ['lentejas', 'garbanzos', 'alubias', 'arroz'].any(names.contains)
          ? 2
          : 0) +
      (a['skill'] == 'Estoy empezando' && r.difficulty == 'Fácil' ? 1 : 0);
}

const _quizSteps = [
  ('Sobre ti', '¿Cómo te llamamos?', Icons.face_outlined),
  ('Hogar', '¿Para quién cocinas?', Icons.groups_outlined),
  ('Objetivos', '¿Qué te gustaría conseguir?', Icons.flag_outlined),
  ('Alimentación', '¿Cómo comes habitualmente?', Icons.restaurant_outlined),
  ('Alergias', '¿Qué debemos tener en cuenta?', Icons.fact_check_outlined),
  (
    'Preferencias',
    '¿Qué te gusta encontrar en el plato?',
    Icons.favorite_border,
  ),
  ('Presupuesto', '¿Cuánto quieres gastar en comida?', Icons.wallet_outlined),
  ('Supermercados', '¿Dónde sueles comprar?', Icons.storefront_outlined),
  ('Cocina', '¿Cómo te manejas en la cocina?', Icons.soup_kitchen_outlined),
  ('Equipamiento', '¿Qué tienes a mano?', Icons.kitchen_outlined),
  ('Tiempo', '¿Cuánto tiempo tienes para cocinar?', Icons.timer_outlined),
  ('Horarios', '¿A qué hora sueles comer?', Icons.schedule),
  (
    'Hábitos',
    '¿Cuántas veces comes fuera por semana?',
    Icons.lunch_dining_outlined,
  ),
  ('Actividad', '¿Cómo es tu actividad física?', Icons.directions_walk),
  ('Resumen', 'Así queda tu mesa', Icons.menu_book_outlined),
];
const _fieldNames = {
  'name': 'Nombre',
  'age': 'Edad',
  'nutrition': 'Datos nutricionales opcionales',
  'people': 'Comensales habituales',
  'homeSize': 'Personas en casa',
  'diners': 'Quién se sienta a la mesa',
  'goals': 'Objetivos',
  'diet': 'Alimentación',
  'allergy': 'Alérgenos',
  'otherAllergy': 'Otras alergias e intolerancias',
  'like': 'Favoritos',
  'dislike': 'Alimentos rechazados',
  'period': 'Frecuencia del presupuesto',
  'amount': 'Presupuesto (€)',
  'shops': 'Supermercados',
  'otherShop': 'Otro establecimiento',
  'skill': 'Experiencia',
  'equipment': 'Electrodomésticos',
  'minutes': 'Minutos para cocinar',
  'Desayuno': 'Desayuno',
  'Comida': 'Comida',
  'Merienda': 'Merienda',
  'Cena': 'Cena',
  'outside': 'Comidas fuera por semana',
  'activity': 'Actividad física',
};

class _KitchenQuiz extends StatefulWidget {
  const _KitchenQuiz(this.journal);
  final FoodJournal journal;
  @override
  State<_KitchenQuiz> createState() => _KitchenQuizState();
}

class _KitchenQuizState extends State<_KitchenQuiz> {
  static const draftKey = 'sobremesa.kitchenDraft.v1';
  final a = <String, String>{};
  final form = GlobalKey<FormState>();
  ProfilePreferences? prefs;
  Future<void> pending = Future.value();
  int step = 0, previewDay = 0;
  bool ready = false, saving = false, failed = false, tutorial = false;
  List<int> get visible => [
    for (var i = 0; i < _quizSteps.length; i++)
      if (i != 13 ||
          _picks(
            a,
            'goals',
          ).any((g) => ['Ganar músculo', 'Comer mejor'].contains(g)))
        i,
  ];
  @override
  void initState() {
    super.initState();
    restore();
  }

  Future<void> restore() async {
    try {
      prefs = await ProfilePreferences.getInstance();
      final profile = widget.journal.kitchenProfile;
      a.addAll(profile);
      if (profile.isNotEmpty) step = 14;
      if (profile.isNotEmpty || widget.journal.displayName != 'Álex')
        a['name'] = widget.journal.displayName;
      if (widget.journal.stores.isNotEmpty)
        a['shops'] = widget.journal.stores
            .map((id) => _retailStores[id] ?? id)
            .join(' · ');
      final raw = prefs!.getString(draftKey);
      if (raw != null) {
        final d = jsonDecode(raw) as Map;
        if (d['base'] == profile['revision']) {
          a.addAll((d['answers'] as Map).cast<String, String>());
          step = d['step'] as int;
        }
      }
      if (!visible.contains(step)) step = 0;
    } catch (_) {
      failed = true;
    }
    if (mounted) setState(() => ready = true);
  }

  void persist() {
    final raw = jsonEncode({
      'base': widget.journal.kitchenProfile['revision'],
      'answers': a,
      'step': step,
    });
    pending = pending.then((_) async {
      try {
        prefs ??= await ProfilePreferences.getInstance();
        if (!await prefs!.setString(draftKey, raw)) throw StateError('draft');
        if (mounted && failed) setState(() => failed = false);
      } catch (_) {
        if (mounted) setState(() => failed = true);
      }
    });
  }

  void change(String key, String value) {
    setState(() => a[key] = value);
    persist();
  }

  static const stepFields = [
    ['name', 'age', 'nutrition'],
    ['people', 'homeSize', 'diners'],
    ['goals'],
    ['diet'],
    ['allergy', 'otherAllergy'],
    ['like', 'dislike'],
    ['period', 'amount'],
    ['shops', 'otherShop'],
    ['skill'],
    ['equipment'],
    ['minutes'],
    ['Desayuno', 'Comida', 'Merienda', 'Cena'],
    ['outside'],
    ['activity'],
  ];
  void omit() {
    final current = step;
    for (final key in stepFields[current]) {
      a[key] = '';
    }
    go(visible.firstWhere((s) => s > current));
  }

  void go(int next) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => step = next);
    persist();
  }

  Future<void> finish() async {
    if (saving) return;
    setState(() => saving = true);
    await pending;
    if (!mounted) return;
    final result = Map<String, String>.from(a)
      ..['revision'] = DateTime.now().microsecondsSinceEpoch.toString();
    if (!visible.contains(13)) result.remove('activity');
    if ((int.tryParse(result['people'] ?? '') ?? 1) <= 1)
      result.remove('diners');
    if ((result['period'] ?? '').isEmpty) result.remove('amount');
    result['menu'] = _proposeWeek(widget.journal, result).join(' · ');
    final ok = await _saveFoodData(
      context,
      () => widget.journal.finishKitchenProfile(result),
    );
    if (ok) {
      try {
        await prefs?.remove(draftKey);
      } catch (_) {
        /* A previous revision is ignored on restore. */
      }
    }
    if (mounted)
      setState(() {
        saving = false;
        tutorial = ok;
      });
  }

  Widget field(
    String key, {
    num? min,
    num? max,
    bool decimal = false,
    String? hint,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: TextFormField(
      key: ValueKey(key),
      initialValue: a[key] ?? '',
      keyboardType: min == null
          ? TextInputType.text
          : TextInputType.numberWithOptions(decimal: decimal),
      decoration: InputDecoration(labelText: _fieldNames[key], hintText: hint),
      onChanged: (v) => change(key, v),
      validator: (v) {
        if (min == null || v == null || v.trim().isEmpty) return null;
        final n = decimal
            ? double.tryParse(v.replaceAll(',', '.'))
            : int.tryParse(v);
        return n == null || !n.isFinite || n < min || n > max!
            ? 'Introduce un valor entre $min y $max.'
            : null;
      },
    ),
  );
  Widget choices(String key, List<String> values, {bool multi = false}) =>
      LayoutBuilder(
        builder: (context, box) {
          final width = box.maxWidth >= 540
              ? (box.maxWidth - 12) / 2
              : box.maxWidth;
          return Wrap(
            spacing: 12,
            runSpacing: 8,
            children: [
              for (final value in values)
                SizedBox(
                  width: width,
                  child: Builder(
                    builder: (context) {
                      final selected = _picks(a, key).contains(value);
                      return Material(
                        color: selected
                            ? _colors(context).primaryContainer
                            : _colors(context).surfaceContainerLow,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                          side: BorderSide(
                            color: selected
                                ? _colors(context).primary
                                : _colors(context).outlineVariant,
                          ),
                        ),
                        child: ListTile(
                          selected: selected,
                          leading: key == 'goals'
                              ? _TableIcon(
                                  const {
                                    'Ahorrar': 'super',
                                    'Comer mejor': 'almacen',
                                    'Ganar músculo': 'comer',
                                    'Organizarme': 'plan',
                                  }[value]!,
                                )
                              : Icon(_quizSteps[step].$3),
                          title: Text(value),
                          trailing: Icon(
                            selected
                                ? Icons.check_circle
                                : multi
                                ? Icons.check_box_outline_blank
                                : Icons.radio_button_unchecked,
                          ),
                          onTap: () {
                            final picks = _picks(a, key);
                            if (selected) {
                              picks.remove(value);
                            } else {
                              picks.add(value);
                            }
                            change(
                              key,
                              multi
                                  ? picks.join(' · ')
                                  : selected
                                  ? ''
                                  : value,
                            );
                          },
                        ),
                      );
                    },
                  ),
                ),
            ],
          );
        },
      );
  Future<void> pickTime(String meal) async {
    final parts = (a[meal] ?? '').isEmpty ? null : a[meal]!.split(':');
    final initial = parts == null
        ? TimeOfDay(
            hour: const {
              'Desayuno': 8,
              'Comida': 14,
              'Merienda': 17,
              'Cena': 21,
            }[meal]!,
            minute: 0,
          )
        : TimeOfDay(
            hour: int.parse(parts.first),
            minute: int.parse(parts.last),
          );
    final value = await showTimePicker(
      context: context,
      initialTime: initial,
      helpText: meal,
      cancelText: 'Cancelar',
      confirmText: 'Guardar',
      builder: (ctx, child) => MediaQuery(
        data: MediaQuery.of(ctx).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (mounted && value != null)
      change(
        meal,
        '${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}',
      );
  }

  List<Widget> get questions => switch (step) {
    0 => [
      field('name', hint: 'Tu nombre o apodo'),
      field('age', min: 1, max: 120),
      field('nutrition', hint: 'Por ejemplo, un objetivo que ya sigues'),
    ],
    1 => [
      field('homeSize', min: 1, max: 99),
      field('people', min: 1, max: 99),
      if ((int.tryParse(a['people'] ?? '') ?? 1) > 1)
        field('diners', hint: 'Por ejemplo, dos adultos y una niña'),
    ],
    2 => [
      choices('goals', [
        'Ahorrar',
        'Comer mejor',
        'Ganar músculo',
        'Organizarme',
      ], multi: true),
    ],
    3 => [
      choices('diet', ['Tradicional', 'Vegetariana', 'Vegana', 'Flexible']),
    ],
    4 => [
      const Text(
        'Marca los que correspondan. Comprueba los ingredientes y las trazas en las etiquetas.',
      ),
      const SizedBox(height: 12),
      Wrap(
        spacing: 8,
        runSpacing: 6,
        children: [
          for (final label in _allergens.keys)
            FilterChip(
              label: Text(label),
              selected: _picks(a, 'allergy').contains(label),
              onSelected: (on) {
                final picks = _picks(a, 'allergy');
                if (on) {
                  picks.add(label);
                } else {
                  picks.remove(label);
                }
                change('allergy', picks.join(' · '));
              },
            ),
        ],
      ),
      const SizedBox(height: 14),
      field('otherAllergy', hint: 'Separa los ingredientes con comas'),
    ],
    5 => [
      field('like', hint: 'Arroz, tomate…'),
      field('dislike', hint: 'Separa los alimentos con comas'),
    ],
    6 => [
      choices('period', ['Semanal', 'Mensual']),
      if ((a['period'] ?? '').isNotEmpty) ...[
        const SizedBox(height: 12),
        field('amount', min: 0, max: 100000, decimal: true),
      ],
    ],
    7 => [
      choices('shops', _retailStores.values.toList(), multi: true),
      const SizedBox(height: 12),
      field('otherShop'),
    ],
    8 => [
      choices('skill', [
        'Estoy empezando',
        'Cocino a menudo',
        'Tengo mucha experiencia',
      ]),
    ],
    9 => [
      choices('equipment', [
        'Placa de cocina',
        'Horno',
        'Airfryer',
        'Microondas',
        'Thermomix',
        'Olla a presión',
        'Batidora',
      ], multi: true),
    ],
    10 => [field('minutes', min: 1, max: 1440, hint: 'Por ejemplo, 30')],
    11 => [
      for (final meal in ['Desayuno', 'Comida', 'Merienda', 'Cena'])
        ListTile(
          title: Text(meal),
          subtitle: Text(a[meal] ?? 'Elegir hora'),
          onTap: () => pickTime(meal),
          trailing: (a[meal] ?? '').isNotEmpty
              ? IconButton(
                  tooltip: 'Quitar hora',
                  icon: const Icon(Icons.clear),
                  onPressed: () {
                    setState(() => a.remove(meal));
                    persist();
                  },
                )
              : const Icon(Icons.schedule),
        ),
    ],
    12 => [
      choices('outside', [
        'Nunca',
        '1 o 2 veces',
        '3 o 4 veces',
        '5 o más veces',
      ]),
    ],
    13 => [
      choices('activity', [
        'Poca actividad',
        'Actividad moderada',
        'Actividad frecuente',
      ]),
    ],
    _ => [
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          onPressed: saving ? null : () => go(0),
          icon: const Icon(Icons.edit_outlined),
          label: const Text('Revisar mis respuestas'),
        ),
      ),
      for (final entry in _fieldNames.entries)
        if ((a[entry.key] ?? '').trim().isNotEmpty &&
            (entry.key != 'activity' || visible.contains(13)) &&
            (entry.key != 'diners' ||
                (int.tryParse(a['people'] ?? '') ?? 1) > 1))
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(entry.value),
            subtitle: Text(a[entry.key]!),
            trailing: const Icon(Icons.edit_outlined),
            onTap: saving
                ? null
                : () => go(
                    stepFields.indexWhere((group) => group.contains(entry.key)),
                  ),
          ),
      if (!_fieldNames.keys.any((k) => (a[k] ?? '').trim().isNotEmpty))
        const Text(
          'Puedes probar un menú de ejemplo y completar tu perfil cuando quieras.',
        ),
      const SizedBox(height: 12),
      const Text(
        'Al guardar, se preparará una nueva propuesta para tu menú semanal.',
      ),
    ],
  };
  @override
  Widget build(BuildContext context) {
    if (!ready)
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final index = visible.indexOf(step);
    return _SectionPage(
      maxWidth: 720,
      appBar: AppBar(
        title: const Text('Mi mesa'),
        leading: CloseButton(
          onPressed: saving
              ? null
              : () async {
                  await pending;
                  if (context.mounted) Navigator.pop(context);
                },
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: tutorial
                ? ListView(
                    padding: const EdgeInsets.all(24),
                    children: [
                      Image.asset(
                        'assets/branding/puchero.png',
                        height: 100,
                        excludeFromSemantics: true,
                      ),
                      Text(
                        'Tu mesa está preparada',
                        style: Theme.of(context).textTheme.headlineMedium,
                      ),
                      const Text(
                        'Prueba una de estas acciones. Puedes volver al cuestionario desde Perfil.',
                      ),
                      if (_picks(widget.journal.kitchenProfile, 'menu')
                          case final menu when menu.length == 10) ...[
                        const SizedBox(height: 16),
                        const Text('Elige un día para ver sus dos platos.'),
                        Wrap(
                          spacing: 6,
                          children: [
                            for (var d = 0; d < 5; d++)
                              ChoiceChip(
                                label: Text(
                                  const [
                                    'Lunes',
                                    'Martes',
                                    'Miércoles',
                                    'Jueves',
                                    'Viernes',
                                  ][d],
                                ),
                                selected: previewDay == d,
                                onSelected: (_) =>
                                    setState(() => previewDay = d),
                              ),
                          ],
                        ),
                        for (var slot = 0; slot < 2; slot++)
                          ListTile(
                            title: Text(
                              widget.journal
                                      .findRecipe(menu[previewDay * 2 + slot])
                                      ?.name ??
                                  'Receta pendiente',
                            ),
                            subtitle: Text(slot == 0 ? 'Comida' : 'Cena'),
                          ),
                      ] else
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 16),
                          child: Text(
                            'Todavía no hay platos que encajen con tus respuestas. Puedes añadir recetas o revisar tu perfil.',
                          ),
                        ),
                      for (final (label, detail, page) in const [
                        (
                          'Abrir mi menú',
                          'Toca un día y elige una receta para cambiar ese plato.',
                          4,
                        ),
                        (
                          'Revisar mi nevera',
                          'Pulsa Añadir para guardar tu primer alimento.',
                          1,
                        ),
                        (
                          'Explorar la compra',
                          'Busca un producto y añádelo a tu cesta.',
                          6,
                        ),
                      ])
                        Card(
                          child: ListTile(
                            title: Text(label),
                            subtitle: Text(detail),
                            trailing: const Icon(Icons.arrow_forward),
                            onTap: () => Navigator.pop(context, page),
                          ),
                        ),
                    ],
                  )
                : Form(
                    key: form,
                    child: SingleChildScrollView(
                      key: ValueKey(step),
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            '${_quizSteps[step].$1} · ${index + 1} de ${visible.length}',
                          ),
                          const SizedBox(height: 8),
                          LinearProgressIndicator(
                            value: (index + 1) / visible.length,
                          ),
                          const SizedBox(height: 18),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: Image.asset(
                              'assets/branding/${step == 4 || step == 5 ? 'huerta' : 'puchero'}.png',
                              height: 64,
                              excludeFromSemantics: true,
                            ),
                          ),
                          Text(
                            _quizSteps[step].$2,
                            style: Theme.of(context).textTheme.headlineMedium,
                          ),
                          const SizedBox(height: 16),
                          ...questions,
                          const SizedBox(height: 20),
                          if (failed)
                            TextButton(
                              onPressed: persist,
                              child: const Text(
                                'No se pudo guardar el borrador. Reintentar',
                              ),
                            ),
                          Wrap(
                            spacing: 10,
                            runSpacing: 8,
                            children: [
                              if (index > 0)
                                OutlinedButton(
                                  onPressed: saving
                                      ? null
                                      : () => go(visible[index - 1]),
                                  child: const Text('Anterior'),
                                ),
                              FilledButton(
                                onPressed: saving
                                    ? null
                                    : () {
                                        if (!form.currentState!.validate())
                                          return;
                                        if (step == 14) {
                                          finish();
                                        } else {
                                          go(visible[index + 1]);
                                        }
                                      },
                                child: Text(
                                  step == 14
                                      ? 'Guardar y generar menú'
                                      : 'Continuar',
                                ),
                              ),
                              if (step != 14)
                                TextButton(
                                  onPressed: () {
                                    omit();
                                  },
                                  child: const Text('Omitir por ahora'),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}
