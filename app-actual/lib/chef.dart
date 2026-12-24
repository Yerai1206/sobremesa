part of 'main.dart';

class _ChefDish {
  _ChefDish(this.recipe, this.portions)
    : id = DateTime.now().microsecondsSinceEpoch.toString();
  final Recipe recipe;
  String id;
  int portions, step = 0, batch = 1, batches = 1;
  bool paused = false, air = false;
  Set<int> used = {};
  // Positive values are deadlines, negative values are paused durations.
  Map<String, int> timers = {};
  List<String> get instructions {
    if (air && recipe.id == 'salmon-horno')
      return [
        'Corta la patata en rodajas finas y mézclala con el aceite.',
        'Distribuye las patatas en la cesta en una sola capa. Cocina a 190 °C durante 15 minutos, agitando a mitad de tiempo.',
        'Añade el salmón y los espárragos. Cocina a 180 °C y revisa a los 8 minutos. Continúa según el grosor hasta que el pescado esté cocinado y la patata tierna.',
        'Mezcla el yogur con el limón y el eneldo. Sirve con las patatas, los espárragos y el salmón.',
      ];
    final list = _cookingSteps(recipe);
    return list.length > 2 ? list.sublist(1, list.length - 1) : list;
  }

  double get batchPortions => portions / batches;
  Map<String, dynamic> toJson() => {
    'recipe': recipe.toJson(),
    'portions': portions,
    'id': id,
    'step': step,
    'batch': batch,
    'batches': batches,
    'paused': paused,
    'air': air,
    'used': used.toList(),
    'timers': timers,
  };
  factory _ChefDish.read(Map<String, dynamic> data) {
    final dish = _ChefDish(Recipe.fromJson(data['recipe']), data['portions']);
    return dish
      ..id = data['id']
      ..step = data['step']
      ..batch = data['batch']
      ..batches = data['batches']
      ..paused = data['paused']
      ..air = data['air']
      ..used = Set<int>.from(data['used'])
      ..timers = Map<String, int>.from(data['timers']);
  }
}

class _ChefPage extends StatefulWidget {
  const _ChefPage({
    required this.recipe,
    required this.portions,
    required this.journal,
    required this.pantry,
  });
  final Recipe recipe;
  final int portions;
  final FoodJournal journal;
  final GlobalKey<_PantryPageState> pantry;
  @override
  State<_ChefPage> createState() => _ChefState();
}

class _ChefState extends State<_ChefPage> {
  static const storage = 'sobremesa.chef.v1';
  final dishes = <_ChefDish>[];
  late _ChefDish dish;
  late Timer ticker;
  bool narration = false, mic = false, busy = false;
  final scroll = ScrollController();
  int get now => DateTime.now().millisecondsSinceEpoch;
  @override
  void initState() {
    super.initState();
    final raw = widget.journal._preferences?.getString(storage);
    if (raw != null) {
      final saved = jsonDecode(raw) as List;
      dishes.addAll(saved.map((v) => _ChefDish.read(v)));
      dishes.removeWhere(
        (d) =>
            widget.pantry.currentState?._chefReceipts.contains(d.id) ?? false,
      );
    }
    dish =
        dishes.where((d) => d.recipe.id == widget.recipe.id).firstOrNull ??
        _ChefDish(widget.recipe, widget.portions);
    if (!dishes.contains(dish)) dishes.add(dish);
    save();
    for (final d in dishes) {
      for (final t in d.timers.entries) {
        if (t.value > now) alarm(d, t.key, t.value);
      }
    }
    wake();
    ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mic) command(chefDevice('poll'));
      if (dishes.any((d) => d.timers.isNotEmpty)) setState(() {});
    });
  }

  void wake() => chefDevice(dishes.any((d) => !d.paused) ? 'wake' : 'sleep');
  void alarm(_ChefDish d, String label, int deadline) =>
      chefDevice('alarm', jsonEncode(['${d.id}/$label', deadline]));
  Future<void> save() async {
    try {
      if (await widget.journal._preferences?.setString(
            storage,
            jsonEncode(dishes.map((d) => d.toJson()).toList()),
          ) !=
          true)
        throw StateError('storage');
    } catch (_) {
      if (mounted)
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted)
            notice('No se pudo guardar el progreso en este dispositivo.');
        });
    }
  }

  void change(VoidCallback action) {
    setState(action);
    save();
    wake();
  }

  void notice(String message) =>
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
  void read() {
    if (chefDevice('speak', dish.instructions[dish.step]) == 'unsupported')
      notice('La lectura en voz alta no está disponible en este navegador.');
  }

  void select(_ChefDish next) {
    change(() => dish = next);
    chefDevice('quiet');
    if (narration && !dish.paused) read();
    if (scroll.hasClients) scroll.jumpTo(0);
  }

  void move(int delta) {
    if (busy || dish.paused) return;
    final next = dish.step + delta;
    if (next < 0) return;
    if (next >= dish.instructions.length) {
      if (dish.batch == dish.batches) {
        finish();
        return;
      }
      change(() {
        dish.batch++;
        dish.step = 0;
      });
    } else {
      change(() => dish.step = next);
    }
    if (narration) read();
    if (scroll.hasClients) scroll.jumpTo(0);
  }

  void pause() {
    change(() {
      dish.paused = !dish.paused;
      dish.timers.updateAll((key, value) {
        if (dish.paused && value > now) {
          alarm(dish, key, 0);
          return -(value - now).clamp(1, 86400000);
        }
        if (!dish.paused && value < 0) {
          final end = now - value;
          alarm(dish, key, end);
          return end;
        }
        return value;
      });
    });
    if (dish.paused) {
      chefDevice('quiet');
    } else if (narration) {
      read();
    }
  }

  int get suggested {
    final match = RegExp(r'(\d+)\s*(?:minuto|min\b)')
        .firstMatch(dish.instructions[dish.step]);
    return int.tryParse(match?.group(1) ?? '') ??
        (dish.recipe.id == 'arroz-curry' && dish.step == 2 ? 5 : 0);
  }

  void startTimer(int minutes) {
    if (dish.paused || busy) return;
    chefDevice('unlock');
    final base = 'Paso ${dish.step + 1} · ${minutes} min';
    var key = base;
    var n = 2;
    while (dish.timers.containsKey(key)) {
      key = '$base ($n)';
      n++;
    }
    final end = now + minutes * 60000;
    change(() => dish.timers[key] = end);
    alarm(dish, key, end);
  }

  void command(String value) {
    if (value.isEmpty || busy || ModalRoute.of(context)?.isCurrent != true)
      return;
    final v = _normalize(value);
    if (v.startsWith('!')) {
      setState(() => mic = false);
      notice(
        'El micrófono no está disponible. Revisa el permiso del navegador.',
      );
    } else if (v.contains('siguiente') &&
        dish.step + 1 < dish.instructions.length) {
      move(1);
    } else if (v.contains('anterior')) {
      move(-1);
    } else if (v.contains('pausa') && !dish.paused ||
        v.contains('continua') && dish.paused) {
      pause();
    } else if (v.contains('repite') || v.contains('repetir')) {
      read();
    } else if (v.contains('temporizador') && suggested > 0) {
      startTimer(suggested);
    }
  }

  @override
  void dispose() {
    ticker.cancel();
    scroll.dispose();
    chefDevice('sleep');
    chefDevice('off');
    chefDevice('quiet');
    super.dispose();
  }

  Future<void> addDish() async {
    var q = '';
    final r = await showDialog<Recipe>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, refresh) {
          final results = widget.journal.recipes.where(
            (r) =>
                r.steps.trim().isNotEmpty &&
                _normalize(r.name).contains(_normalize(q)),
          );
          return AlertDialog(
            title: const Text('Añadir plato'),
            content: SizedBox(
              width: 430,
              height: 360,
              child: Column(
                children: [
                  TextField(
                    decoration: const InputDecoration(
                      labelText: 'Buscar receta',
                    ),
                    onChanged: (v) => refresh(() => q = v),
                  ),
                  Expanded(
                    child: ListView(
                      children: [
                        for (final r in results)
                          ListTile(
                            title: Text(r.name),
                            onTap: () => Navigator.pop(ctx, r),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    if (r == null || !mounted) return;
    final d =
        dishes.where((d) => d.recipe.id == r.id).firstOrNull ??
        _ChefDish(r, r.servings);
    if (!dishes.contains(d)) dishes.add(d);
    select(d);
  }

  Future<void> finish() async {
    if (busy) return;
    final pantry = widget.pantry.currentState;
    if (pantry == null || pantry._loading || pantry._preferences == null) {
      notice('La nevera aún no está disponible. Vuelve a intentarlo.');
      return;
    }
    setState(() => busy = true);
    try {
      var served = dish.portions;
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, refresh) => AlertDialog(
            title: const Text('¿Has terminado de cocinar?'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Se descontarán los ingredientes marcados con existencias en gramos o kilos (${dish.used.length} marcados).',
                ),
                DropdownButton<int>(
                  menuMaxHeight: 360,
                  borderRadius: const BorderRadius.all(Radius.circular(16)),
                  value: served,
                  isExpanded: true,
                  items: [
                    for (var n = 0; n <= dish.portions; n++)
                      DropdownMenuItem(
                        value: n,
                        child: Text('$n raciones servidas'),
                      ),
                  ],
                  onChanged: (v) => refresh(() => served = v!),
                ),
                Text(
                  'Sobras para la nevera: ${dish.portions - served} raciones.',
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Volver'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Confirmar uso'),
              ),
            ],
          ),
        ),
      );
      if (confirmed != true || !mounted) return;
      final missed = <String>[];
      if (!pantry._chefReceipts.contains(dish.id)) {
        final stock = [...pantry._items];
        double consumedCents = 0;
        final rescued = <String,double>{};
        int unknownCosts = 0;
        for (final index in dish.used) {
          final ing = dish.recipe.ingredients[index];
          var grams = ing.grams * dish.portions / dish.recipe.servings;
          final matches =
              stock
                  .where(
                    (p) =>
                        _normalize(p.name) == _normalize(ing.name) &&
                        (p.daysLeft ?? 0) >= 0 && p.amount != null &&
                        ['g', 'kg'].contains(p.unit),
                  )
                  .toList()
                ..sort(
                  (a, b) {
                    final first = (a.expiry ?? DateTime(9999)).compareTo(b.expiry ?? DateTime(9999));
                    return first != 0 ? first : (a.bought ?? DateTime(9999)).compareTo(b.bought ?? DateTime(9999));
                  },
                );
          for (final p in matches) {
            if (grams <= 0) break;
            final factor = p.unit == 'kg' ? 1000 : 1;
            final available = p.amount! * factor;
            final usedGrams = available < grams ? available : grams;
            if((p.daysToReview??99)<=3 && (p.daysLeft??0)>=0){
              rescued[p.name]=(rescued[p.name]??0)+usedGrams;
            }
            final paid = p.product['paidUnitCents'];
            final ref = widget.journal.prices.where((r)=>r.ingredient==_normalize(p.name) && r.grams>0).lastOrNull;
            if (paid is num && p.product['paidUnit']==p.unit) {
              consumedCents += paid * usedGrams / factor;
            } else if (ref != null) {
              consumedCents += ref.cents * usedGrams / ref.grams;
            } else { unknownCosts++; }
            if (available <= grams) {
              stock.remove(p);
              grams -= available;
            } else {
              stock[stock.indexOf(p)] = p.withAmount(
                (available - grams) / factor,
              );
              grams = 0;
            }
          }
          if (grams > 0.01) missed.add(ing.name);
        }
        if (served < dish.portions)
          stock.add(
            PantryItem(
              'Sobras de ${dish.recipe.name}', location: 'Nevera',
              unit: 'raciones',
              amount: (dish.portions - served).toDouble(),
              group: PantryGroup.chilled,
              bought: DateTime.now(),
            ),
          );
        if (!await pantry._write(stock, chefReceipt: dish.id,event:{'type':'cookedCost','recipeId':dish.recipe.id,'rescued':rescued,'portions':dish.portions,'name':dish.recipe.name,'amount':'$served raciones','date':_dayKey(DateTime.now()),'cents':consumedCents.round(),'incomplete':unknownCosts>0 || missed.isNotEmpty})) {
          if (mounted)
            notice(
              'No se pudo actualizar la nevera. Puedes volver a confirmar.',
            );
          return;
        }
      }
      if (!mounted) return;
      for (final key in dish.timers.keys) {
        alarm(dish, key, 0);
      }
      dishes.remove(dish);
      await save();
      if (!mounted) return;
      notice(
        missed.isEmpty
            ? 'Receta terminada. Nevera actualizada.'
            : 'Receta terminada. Existencias insuficientes o sin peso: ${missed.join(', ')}.',
      );
      if (dishes.isEmpty) {
        Navigator.pop(context);
      } else {
        select(dishes.first);
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  List<int> get relevant {
    final ingredients = dish.recipe.ingredients;
    if (dish.recipe.id == 'arroz-curry' &&
        ingredients.length == 7 &&
        dish.instructions.length == 6)
      return const [
        [0],
        [1, 2, 3],
        [1, 6],
        [2, 3, 5],
        [4],
        [0, 1],
      ][dish.step];
    final words = _normalize(dish.instructions[dish.step]);
    return [
      for (var i = 0; i < ingredients.length; i++)
        if (_normalize(ingredients[i].name)
            .split(' ')
            .where((s) => s.length >= 4)
            .any(
              (s) => words.contains(
                s.substring(0, s.length > 5 ? s.length - 1 : s.length),
              ),
            ))
          i,
    ];
  }

  String duration(int millis) {
    final seconds = (millis.clamp(0, 86400000) / 1000).ceil();
    return '${(seconds ~/ 60).toString().padLeft(2, '0')}:${(seconds % 60).toString().padLeft(2, '0')}';
  }

  int remaining(_ChefDish d) =>
      ((d.recipe.minutes ?? 0) *
              (d.batches - d.batch + 1 - d.step / d.instructions.length))
          .ceil();
  Widget ingredient(int i) {
    final ing = dish.recipe.ingredients[i];
    return CheckboxListTile(
      contentPadding: EdgeInsets.zero,
      value: dish.used.contains(i),
      onChanged: dish.paused
          ? null
          : (v) => change(() {
              if (v == true) {
                dish.used.add(i);
              } else {
                dish.used.remove(i);
              }
            }),
      title: Text(ing.name),
      subtitle: Text(
        '${_number(ing.grams * dish.batchPortions / dish.recipe.servings)} g${dish.batches > 1 ? ' por tanda' : ''}',
      ),
      secondary: _IngredientPicture(ing.name),
    );
  }

  @override
  Widget build(BuildContext context) {
    final steps = dish.instructions, ingredients = dish.recipe.ingredients;
    final rice = dish.recipe.id == 'arroz-curry' && steps.length == 6;
    final photo = rice
        ? 'assets/recetas/chef-arroz-${dish.step}.jpg'
        : _dishPhoto(dish.recipe.id);
    final ordered =
        dishes.where((d) => !d.paused && d.recipe.minutes != null).toList()
          ..sort((a, b) => remaining(b).compareTo(remaining(a)));
    final substitutions = {
      'arroz': 'Arroz integral (ajusta la cocción al envase)',
      'cebolla': 'Puerro',
      'pimiento': 'Calabacín',
      'patata': 'Boniato',
      'espinacas': 'Acelgas',
      'eneldo': 'Perejil',
      'yogur natural': 'Yogur natural sin lactosa',
      'pechuga de pollo': 'Pechuga de pavo',
    };
    return _SectionPage(
      maxWidth: 780,
      appBar: AppBar(
        title: const Text('Modo chef'),
        actions: [
          IconButton(
            tooltip: 'Añadir plato',
            onPressed: busy ? null : addDish,
            icon: const Icon(Icons.playlist_add),
          ),
        ],
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 780),
            child: ListView(
              controller: scroll,
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
              children: [
                if (dishes.length > 1) ...[
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final d in dishes)
                        ChoiceChip(
                          label: Text(d.recipe.name),
                          selected: d == dish,
                          onSelected: busy ? null : (_) => select(d),
                        ),
                    ],
                  ),
                  if (ordered.length > 1)
                    ExpansionTile(
                      title: const Text('Coordinar los platos'),
                      children: [
                        for (final d in ordered)
                          ListTile(
                            title: Text(d.recipe.name),
                            subtitle: Text(
                              'Quedan unos ${remaining(d)} min · ${d == ordered.first ? 'prioriza este plato' : 'margen de ${remaining(ordered.first) - remaining(d)} min para acabar juntos'}',
                            ),
                          ),
                      ],
                    ),
                ],
                Text(
                  dish.recipe.name,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 12),
                LinearProgressIndicator(value: (dish.step + 1) / steps.length),
                const SizedBox(height: 8),
                Text(
                  'Paso ${dish.step + 1} de ${steps.length}${dish.batches > 1 ? ' · Tanda ${dish.batch} de ${dish.batches}' : ''}',
                ),
                if (photo != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: Image.asset(
                        photo,
                        height: 200,
                        width: double.infinity,
                        fit: BoxFit.cover,
                        semanticLabel: rice
                            ? steps[dish.step]
                            : 'Presentación del plato',
                      ),
                    ),
                  ),
                Text(
                  steps[dish.step],
                  style: Theme.of(context).textTheme.headlineSmall
                      ?.copyWith(height: 1.35, fontWeight: FontWeight.w600),
                ),
                if (dish.paused)
                  const Padding(
                    padding: EdgeInsets.all(8),
                    child: Text('Receta en pausa'),
                  ),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    FilledButton(
                      onPressed: dish.paused || busy ? null : () => move(1),
                      child: Text(
                        dish.step < steps.length - 1
                            ? 'Siguiente paso'
                            : dish.batch < dish.batches
                            ? 'Siguiente tanda'
                            : 'Terminar receta',
                      ),
                    ),
                    if (dish.step > 0)
                      TextButton(
                        onPressed: dish.paused || busy ? null : () => move(-1),
                        child: const Text('Anterior'),
                      ),
                    TextButton.icon(
                      onPressed: busy ? null : pause,
                      icon: Icon(dish.paused ? Icons.play_arrow : Icons.pause),
                      label: Text(dish.paused ? 'Continuar' : 'Pausar'),
                    ),
                  ],
                ),
                Wrap(
                  spacing: 8,
                  children: [
                    if (suggested > 0)
                      ActionChip(
                        label: Text('Iniciar ${duration(suggested * 60000)}'),
                        avatar: const Icon(Icons.timer_outlined),
                        onPressed: dish.paused
                            ? null
                            : () => startTimer(suggested),
                      ),
                    PopupMenuButton<int>(
                      tooltip: 'Añadir temporizador',
                      enabled: !dish.paused,
                      onSelected: startTimer,
                      itemBuilder: (_) => [
                        for (final n in [1, 2, 3, 5, 8, 10, 15, 20, 30, 45, 60])
                          PopupMenuItem(value: n, child: Text('$n min')),
                      ],
                      child: const Padding(
                        padding: EdgeInsets.all(12),
                        child: Text('+ Temporizador'),
                      ),
                    ),
                  ],
                ),
                for (final d in dishes)
                  for (final t in d.timers.entries)
                    ListTile(
                      leading: const Icon(Icons.timer_outlined),
                      title: Text(
                        '${dishes.length > 1 ? '${d.recipe.name} · ' : ''}${t.key}',
                      ),
                      subtitle: Text(
                        t.value > 0 && t.value <= now
                            ? 'Tiempo cumplido'
                            : duration(t.value < 0 ? -t.value : t.value - now),
                      ),
                      trailing: IconButton(
                        tooltip: 'Quitar temporizador',
                        onPressed: () => change(() {
                          alarm(d, t.key, 0);
                          d.timers.remove(t.key);
                        }),
                        icon: const Icon(Icons.close),
                      ),
                    ),
                const Divider(),
                if (relevant.isNotEmpty) ...[
                  Text(
                    'Ingredientes de este paso',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  for (final i in relevant) ingredient(i),
                ],
                ExpansionTile(
                  title: const Text('Todos los ingredientes'),
                  children: [
                    for (var i = 0; i < ingredients.length; i++) ingredient(i),
                  ],
                ),
                ExpansionTile(
                  title: const Text('Sustituciones'),
                  children: [
                    for (final i in ingredients)
                      if (substitutions.containsKey(_normalize(i.name)))
                        ListTile(
                          title: Text(i.name),
                          subtitle: Text(substitutions[_normalize(i.name)]!),
                        ),
                    if (!ingredients.any(
                      (i) => substitutions.containsKey(_normalize(i.name)),
                    ))
                      const ListTile(
                        title: Text(
                          'Sin sustituciones propuestas para estos ingredientes.',
                        ),
                      ),
                    const ListTile(
                      subtitle: Text(
                        'Si sustituyes un ingrediente, deja el original sin marcar.',
                      ),
                    ),
                  ],
                ),
                ExpansionTile(
                  title: Text('Opciones de cocina · ${dish.portions} raciones'),
                  children: [
                    ListTile(
                      title: const Text('Raciones totales'),
                      trailing: DropdownButton<int>(
                        menuMaxHeight: 360,
                        borderRadius: const BorderRadius.all(Radius.circular(16)),
                        value: dish.portions,
                        items: [
                          for (
                            var n = dish.batches;
                            n <= (dish.portions > 24 ? dish.portions : 24);
                            n++
                          )
                            DropdownMenuItem(value: n, child: Text('$n')),
                        ],
                        onChanged: (v) => change(() => dish.portions = v!),
                      ),
                    ),
                    ListTile(
                      title: const Text('Cocina por lotes'),
                      subtitle: const Text(
                        'Repite la preparación en tandas iguales.',
                      ),
                      trailing: DropdownButton<int>(
                        menuMaxHeight: 360,
                        borderRadius: const BorderRadius.all(Radius.circular(16)),
                        value: dish.batches,
                        items: [
                          for (var n = 1; n <= dish.portions; n++)
                            DropdownMenuItem(value: n, child: Text('$n ×')),
                        ],
                        onChanged: dish.batch > 1
                            ? null
                            : (v) => change(() => dish.batches = v!),
                      ),
                    ),
                    if (dish.recipe.id == 'salmon-horno')
                      SwitchListTile(
                        title: const Text('Preparar en airfryer'),
                        value: dish.air,
                        onChanged: dish.step != 0
                            ? null
                            : (v) => change(() => dish.air = v),
                      ),
                    SwitchListTile(
                      title: const Text('Leer instrucciones en voz alta'),
                      value: narration,
                      onChanged: (v) {
                        setState(() => narration = v);
                        if (v) {
                          read();
                        } else {
                          chefDevice('quiet');
                        }
                      },
                    ),
                    SwitchListTile(
                      title: const Text('Comandos de voz'),
                      subtitle: const Text(
                        'Siguiente, anterior, pausa, continuar, repetir o temporizador sugerido.',
                      ),
                      value: mic,
                      onChanged: (v) {
                        final result = chefDevice(v ? 'mic' : 'off');
                        if (result == 'unsupported') {
                          notice(
                            'El reconocimiento de voz no está disponible en este navegador.',
                          );
                          return;
                        }
                        setState(() => mic = v);
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
