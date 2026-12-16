part of 'main.dart';

String tableInvite(String summary) =>
    'MESA1-${base64Url.encode(utf8.encode(summary))}';

String? readTableInvite(String code) {
  if (!code.startsWith('MESA1-') || code.length > 100000) return null;
  try {
    final text = utf8.decode(base64Url.decode(code.substring(6)));
    return text.trim().isEmpty ? null : text;
  } on FormatException {
    return null;
  }
}

bool enoughStock(Recipe r, List<PantryItem> stock, int people) {
  final grams = <String, double>{};
  for (final i in stock) {
    if (i.amount == null || (i.daysLeft ?? 0) < 0) continue;
    final scale = switch (i.unit.toLowerCase()) {
      'g' => 1,
      'kg' => 1000,
      _ => 0,
    };
    final key = _normalize(i.name);
    grams[key] = (grams[key] ?? 0) + i.amount! * scale;
  }
  for (final i in r.ingredients) {
    final key = _normalize(i.name);
    grams[key] = (grams[key] ?? 0) - i.grams * people / r.servings;
    if (grams[key]! < -0.00001) return false;
  }
  return r.ingredients.isNotEmpty;
}

class _TablePage extends StatefulWidget {
  const _TablePage(this.home, this.index, this.cost);
  final HomePage home;
  final int index;
  final double? Function(Recipe) cost;
  @override
  State<_TablePage> createState() => _TableState();
}

class _TableState extends State<_TablePage> {
  FoodJournal get j => widget.home.journal;
  SharedPreferences get prefs => j._preferences!;
  static const key = 'sobremesa.table.v1';
  late final Map data = jsonDecode(prefs.getString(key) ?? '{}');
  List list(String k) => data.putIfAbsent(k, () => []);
  Map map(String k) => data.putIfAbsent(k, () => {});
  List get events => list('events');
  List<String> get names =>
      {j.displayName, ...j.members, ...list('guests').cast<String>()}.toList();
  List<Recipe> get recipes => widget.home.boardRecipes;
  int people = 1, mode = 0;
  int? minutes;
  double? budget;
  bool stockOnly = false, busy = false;
  String query = '';
  Future<void> save() async {
    if (mounted) setState(() {});
    if (!await prefs.setString(key, jsonEncode(data)))
      message('No se han guardado los cambios');
  }

  void message(String s) {
    if (mounted)
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s)));
  }

  Future<void> copy(String s) async {
    await Clipboard.setData(ClipboardData(text: s));
    message('Copiado para compartir');
  }

  Future<String?> ask(String label, [String value = '']) => _foodInput(
    context,
    title: label,
    label: label,
    initial: value,
    validator: _requiredText,
  );
  Widget heading(String s) => Padding(
    padding: const EdgeInsets.only(top: 18, bottom: 10),
    child: Text(s, style: Theme.of(context).textTheme.titleLarge),
  );
  Widget action(String label, VoidCallback fn) =>
      FilledButton.tonal(onPressed: busy ? null : fn, child: Text(label));
  Widget row(List<Widget> children) =>
      Wrap(spacing: 6, runSpacing: 4, children: children);
  Widget field(
    String label,
    ValueChanged<String> change, {
    bool numeric = false,
  }) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: TextField(
      key: ValueKey(label),
      keyboardType: numeric
          ? const TextInputType.numberWithOptions(decimal: true)
          : null,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
      ),
      onChanged: change,
    ),
  );
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(
        [
          '¡Comer ahora!',
          'Nuestro hogar',
          'Comidas familiares',
          'Modo sobremesa',
        ][widget.index],
      ),
    ),
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: ListView(
            padding: const EdgeInsets.all(18),
            children: switch (widget.index) {
              0 => now(),
              1 => family(),
              2 => calendar(),
              _ => talk(),
            },
          ),
        ),
      ),
    ),
  );
  double? cost(Recipe r, int n) =>
      widget.cost(r) == null ? null : widget.cost(r)! * n / r.servings;
  String price(Recipe r, int n) =>
      cost(r, n) == null ? 'Sin precio completo' : _euros(cost(r, n)!);
  static const modes = [
    'Cocinar en casa',
    'Pedir a domicilio',
    'Comer fuera',
    'Comer sobras',
  ];
  List<Widget> now() {
    final options = recipes
        .where(
          (r) =>
              (minutes == null || (r.minutes ?? 99999) <= minutes!) &&
              (budget == null ||
                  (cost(r, people) ?? double.infinity) <= budget! * 100) &&
              (!stockOnly || enoughStock(r, widget.home.stock, people)) &&
              _normalize(r.name).contains(_normalize(query)),
        )
        .toList();
    final menu = widget.home.calendar?.call();
    final today = DateTime.now();
    final tomorrow = DateUtils.addDaysToDate(today, 1);
    return [
      row([
        for (final (i, m) in modes.indexed)
          ChoiceChip(
            label: Text(m),
            selected: i == mode,
            onSelected: (_) => setState(() => mode = i),
          ),
      ]),
      ListTile(
        title: Text('$people comensales'),
        leading: IconButton(
          onPressed: people > 1 ? () => setState(() => people--) : null,
          icon: const Icon(Icons.remove),
        ),
        trailing: IconButton(
          onPressed: () => setState(() => people++),
          icon: const Icon(Icons.add),
        ),
      ),
      if (mode == 0) ...[
        field(
          'Minutos disponibles',
          (v) => setState(() => minutes = int.tryParse(v)),
          numeric: true,
        ),
        field(
          'Presupuesto total (€)',
          (v) => setState(() => budget = _decimal(v)),
          numeric: true,
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Sin comprar ingredientes'),
          subtitle: const Text('Se comprueban las cantidades en g y kg.'),
          value: stockOnly,
          onChanged: (v) => setState(() => stockOnly = v),
        ),
        field('Buscar receta', (v) => setState(() => query = v)),
        if (options.isEmpty)
          const Text(
            'Sin coincidencias verificables. Prueba a quitar un límite.',
          ),
        for (final r in options.take(20))
          Card(
            child: ExpansionTile(
              title: Text(r.name),
              subtitle: Text(
                '${r.minutes ?? "—"} min · ${price(r, people)}${enoughStock(r, widget.home.stock, people) ? " · Todo en casa" : ""}',
              ),
              children: [
                Padding(
                  padding: const EdgeInsets.all(14),
                  child: Text('${ingredients(r, people)}\n\n${r.steps}'),
                ),
                action(
                  'Registrar mi ración',
                  () => record(r.name, r.kcalPerServing),
                ),
              ],
            ),
          ),
      ] else if (mode == 3) ...[
        action('Guardar sobras', () async {
          final s = await ask('Plato preparado');
          if (s == null) return;
          final n = int.tryParse(await ask('Raciones', '1') ?? '');
          if (n != null && n > 0) {
            list('left').add({'name': s, 'n': n, 'day': _dayKey(today)});
            await save();
          }
        }),
        if (list('left').isEmpty) const Text('Aún no has guardado raciones.'),
        for (final l in list('left'))
          Card(
            child: ListTile(
              title: Text(l['name']),
              subtitle: Text("${l['n']} raciones · ${l['day']}"),
              onTap: () => l['n'] >= people
                  ? record(l['name'], null, l)
                  : message('Faltan raciones'),
              trailing: IconButton(
                icon: const Icon(Icons.delete_outline),
                onPressed: () {
                  list('left').remove(l);
                  save();
                },
              ),
            ),
          ),
      ] else
        action('Registrar · ${modes[mode]}', () async {
          final s = await ask('Nombre del plato');
          if (s != null) await record(s, null);
        }),
      if (menu != null) ...[
        heading('Menú de hoy'),
        for (final k in MealKind.values)
          if (menu.recipes[menu.days[_dayKey(today)]?.dishes[k.name]]
              case final r?)
            ListTile(
              title: Text(r.name),
              subtitle: Text(k.label),
              trailing: TextButton(
                child: Text(
                  menu.days[_dayKey(tomorrow)]?.dishes[k.name] != null
                      ? 'Intercambiar con mañana'
                      : 'Pasar a mañana',
                ),
                onPressed: () async {
                  final prev = menu.selected;
                  menu.selected = today;
                  if (menu.canMove(k, tomorrow)) {
                    await menu.move(k, tomorrow);
                  } else {
                    message('Día fuera o comida bloqueada');
                  }
                  menu.selected = prev;
                  if (menu.mounted) menu.setState(() {});
                  if (mounted) setState(() {});
                },
              ),
            ),
      ],
      heading('Historial reciente'),
      for (final e in list('history').reversed.take(8))
        ListTile(
          title: Text(e['name']),
          subtitle: Text("${e['day']} · ${e['mode']} · ${e['n']} personas"),
          trailing: Text(_euros(e['spent'])),
        ),
    ];
  }

  String ingredients(Recipe r, int n) => r.ingredients
      .map((i) => '${i.name} · ${_number(i.grams * n / r.servings)} g')
      .join('\n');
  Future<void> record(String name, double? kcal, [Map? left]) async {
    if (busy) return;
    final amount = await ask('Gasto nuevo sin ticket (€)', '0');
    if (amount == null) return;
    final euros = _decimal(amount);
    if (euros == null || !euros.isFinite || euros < 0) {
      message('Importe no válido');
      return;
    }
    if (kcal == null && j.counting) {
      final input = await ask('Kcal de tu ración (0 si no se conocen)', '0');
      if (input == null) return;
      kcal = _decimal(input);
      if (kcal == null || !kcal.isFinite || kcal < 0) {
        message('Calorías no válidas');
        return;
      }
    }
    setState(() => busy = true);
    try {
      final d = DateTime.now(),
          monthly = j.kitchenProfile['period'] == 'Mensual';
      final period = monthly
          ? DateTime(d.year, d.month)
          : DateTime(d.year, d.month, d.day - d.weekday + 1);
      final k =
          'sobremesa.home.spent.${monthly ? "month" : "week"}.${_dayKey(period)}';
      final spent = (euros * 100).round();
      await j.addIntake(Intake(name, kcal ?? 0, _dayKey(d)));
      if (spent > 0) await prefs.setInt(k, (prefs.getInt(k) ?? 0) + spent);
      if (left != null) {
        left['n'] -= people;
        if (left['n'] == 0) list('left').remove(left);
      }
      list('history').add({
        'name': name,
        'mode': modes[mode],
        'day': _dayKey(d),
        'n': people,
        'spent': spent,
        'spendPeriod': k,
      });
      await save();
      message('Comida registrada');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> addPerson(bool guest) async {
    final n = await ask(guest ? 'Nombre del invitado' : 'Perfil sin cuenta');
    if (n == null) return;
    if (names.any((s) => _normalize(n) == _normalize(s))) {
      message('Ese nombre ya existe');
      return;
    }
    if (guest) {
      list('guests').add(n);
    } else {
      await j.changeMember(n);
    }
    await save();
  }

  Widget incoming() => Column(
    children: [
      action('Abrir código de invitación', () async {
        final code = await ask('Pega el código MESA1');
        if (code == null) return;
        final summary = readTableInvite(code.trim());
        if (summary == null) {
          message('Código no válido');
          return;
        }
        data['received'] = summary;
        await save();
      }),
      if (data['received'] case final String summary) ...[
        heading('Invitación recibida · Copia sin sincronizar'),
        SelectableText(summary),
        TextButton(
          onPressed: () {
            data.remove('received');
            save();
          },
          child: const Text('Descartar invitación'),
        ),
      ],
    ],
  );

  List<Widget> family() {
    if (j.household.isEmpty)
      return [
        heading('Tu mesa, a tu manera'),
        const Text('Puedes seguir usando Sobremesa sin crear un hogar.'),
        action('Crear un hogar', () async {
          final n = await ask('Nombre del hogar');
          if (n != null) {
            await j.setHousehold(n);
            await save();
          }
        }),
        incoming(),
      ];
    return [
      heading(j.household),
      Text('${j.members.length + 1} miembros · Este dispositivo'),
      const Text(
        'Los permisos limitan el resumen que copias para cada persona. No protegen el acceso al dispositivo. Los objetivos y el diario personal quedan fuera del resumen.',
      ),
      ListTile(
        leading: const Icon(Icons.home),
        title: Text(j.displayName),
        subtitle: const Text('Administrador · Tú'),
      ),
      for (final n in names.skip(1)) person(n),
      row([
        action('Añadir miembro', () => addPerson(false)),
        action('Añadir invitado', () => addPerson(true)),
      ]),
      incoming(),
      TextButton(
        onPressed: () async {
          final ok = await showDialog<bool>(
            context: context,
            builder: (c) => AlertDialog(
              title: const Text('¿Abandonar el hogar?'),
              content: const Text(
                'Se eliminarán los miembros, invitados y comidas familiares de este dispositivo. Se conservarán la despensa y el diario.',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(c, false),
                  child: const Text('Cancelar'),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(c, true),
                  child: const Text('Abandonar'),
                ),
              ],
            ),
          );
          if (ok != true) return;
          await j._save((d) {
            d['members'] = <String>[];
            d['household'] = '';
          });
          for (final k in ['events', 'guests', 'access', 'requests']) {
            data.remove(k);
          }
          await save();
        },
        child: const Text('Abandonar el hogar'),
      ),
    ];
  }

  Widget person(String n) {
    final guest = list('guests').contains(n);
    final rights = map('access').putIfAbsent(n, () => []) as List;
    final admin = rights.contains('Administrador');
    return Card(
      child: ExpansionTile(
        leading: CircleAvatar(child: Text(n.characters.first)),
        title: Text(n),
        subtitle: Text(
          guest
              ? 'Invitado'
              : admin
              ? 'Administrador'
              : 'Perfil gestionado',
        ),
        children: [
          for (final s in [
            if (!guest) 'Administrador',
            'Nevera',
            'Lista de compra',
            'Presupuesto',
            'Comidas seleccionadas',
          ])
            CheckboxListTile(
              title: Text(s),
              value: admin || rights.contains(s),
              onChanged: admin && s != 'Administrador'
                  ? null
                  : (v) {
                      if (v == true) {
                        rights.add(s);
                      } else {
                        rights.remove(s);
                      }
                      save();
                    },
            ),
          for (final code in [false, true])
            action(code ? 'Copiar código con resumen' : 'Copiar invitación y resumen', () {
              bool can(String s) => admin || rights.contains(s);
              final summary = [
                '$n, te invito a ${j.household}. Confírmame si te apuntas.',
                if (can('Nevera'))
                  for (final i in widget.home.stock) '${i.name} · ${i.stock}',
                if (can('Lista de compra'))
                  for (final e in j.retailBasket.entries)
                    '${e.key} × ${_number(e.value)}',
                if (can('Presupuesto'))
                  'Presupuesto: ${j.kitchenProfile["amount"] ?? "sin definir"} ${j.kitchenProfile["period"] ?? ""}',
                if (can('Comidas seleccionadas'))
                  for (final e in events)
                    if (e['answers'].containsKey(n)) eventText(e),
              ].join('\n');
              copy(code ? tableInvite(summary) : summary);
            }),
          TextButton(
            onPressed: () async {
              if (guest) {
                list('guests').remove(n);
              } else {
                await j.changeMember(n, remove: true);
              }
              map('access').remove(n);
              for (final e in events) {
                e['answers'].remove(n);
                e['votes'].remove(n);
              }
              await save();
            },
            child: const Text('Quitar del hogar'),
          ),
        ],
      ),
    );
  }

  Future<Recipe?> choose() async {
    String q = '';
    return showDialog<Recipe>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, update) => AlertDialog(
          title: const Text('Elegir receta'),
          content: SizedBox(
            width: 420,
            height: 400,
            child: Column(
              children: [
                field('Buscar', (v) => update(() => q = v)),
                Expanded(
                  child: ListView(
                    children: [
                      for (final r
                          in recipes
                              .where(
                                (r) =>
                                    _normalize(r.name).contains(_normalize(q)),
                              )
                              .take(40))
                        ListTile(
                          title: Text(r.name),
                          onTap: () => Navigator.pop(c, r),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<DateTime?> date(DateTime initial) async {
    final d = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (d == null || !mounted) return null;
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
    );
    return t == null
        ? null
        : DateTime(d.year, d.month, d.day, t.hour, t.minute);
  }

  String eventText(Map e) =>
      "${e['date'].toString().substring(0, 16).replaceFirst('T', ' · ')} · ${e['name']}";
  List<Widget> calendar() {
    events.sort((a, b) => a['date'].compareTo(b['date']) as int);
    return [
      action('Programar una comida', () async {
        final r = await choose();
        if (r == null || !mounted) return;
        final d = await date(DateTime.now().add(const Duration(hours: 1)));
        if (d == null) return;
        events.add({
          'uid': DateTime.now().microsecondsSinceEpoch.toString(),
          'date': d.toIso8601String(),
          'name': r.name,
          'id': r.id,
          'answers': {j.displayName: 'Sí'},
          'options': {r.id: r.name},
          'votes': {},
        });
        await save();
      }),
      const Text(
        'Marca a quién invitas y registra sus respuestas aquí. Copia los avisos para enviarlos por tu cuenta.',
      ),
      for (final e in events) event(e),
      heading('Peticiones para otro día'),
      action('Pedir un plato', () async {
        final r = await choose();
        if (r == null || !mounted) return;
        final d = await date(DateTime.now().add(const Duration(days: 1)));
        if (d != null) {
          list('requests').add('${_dayKey(d)} · ${r.name}');
          await save();
        }
      }),
      for (final s in list('requests'))
        ListTile(
          title: Text(s),
          trailing: IconButton(
            icon: const Icon(Icons.check),
            onPressed: () {
              list('requests').remove(s);
              save();
            },
          ),
        ),
    ];
  }

  Widget event(Map e) {
    final Map answers = e['answers'],
        votes = e['votes'],
        options = e['options'];
    final n = answers.values.where((v) => v == 'Sí').length;
    final r = j.recipes.where((r) => r.id == e['id']).firstOrNull;
    return Card(
      child: ExpansionTile(
        key: ObjectKey(e),
        title: Text(eventText(e)),
        subtitle: Text(
          '$n confirmados · ${answers.values.where((v) => v == "Pendiente").length} pendientes',
        ),
        children: [
          if (r != null && n > 0) Text('${price(r, n)}\n${ingredients(r, n)}'),
          for (final name in names)
            Column(
              children: [
                CheckboxListTile(
                  title: Text(name),
                  value: answers.containsKey(name),
                  onChanged: (v) {
                    if (v == true) {
                      answers[name] = 'Pendiente';
                    } else {
                      answers.remove(name);
                      votes.remove(name);
                    }
                    save();
                  },
                ),
                if (answers.containsKey(name))
                  row([
                    for (final a in ['Sí', 'No', 'Pendiente'])
                      ChoiceChip(
                        label: Text(a),
                        selected: answers[name] == a,
                        onSelected: (_) {
                          answers[name] = a;
                          save();
                        },
                      ),
                  ]),
                if (options.length > 1 && answers.containsKey(name))
                  PopupMenuButton<String>(
                    onSelected: (id) {
                      votes[name] = id;
                      save();
                    },
                    itemBuilder: (_) => [
                      for (final id in options.keys)
                        PopupMenuItem(value: id, child: Text(options[id])),
                    ],
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text('Voto · ${options[votes[name]] ?? "Elegir"}'),
                    ),
                  ),
              ],
            ),
          if (options.length > 1)
            for (final id in options.keys)
              ListTile(
                title: Text(options[id]),
                subtitle: Text(
                  '${votes.values.where((v) => v == id).length} votos',
                ),
                onTap: () {
                  e['id'] = id;
                  e['name'] = options[id];
                  save();
                },
              ),
          row([
            action('Proponer para votar', () async {
              final p = await choose();
              if (p != null) {
                options[p.id] = p.name;
                await save();
              }
            }),
            if (kIsWeb)
              action('Calendario · Aviso 30 min antes', () {
                final start = DateTime.parse(e['date']);
                downloadCalendar(
                  _calendarFile(
                    MealPlan(
                      _dayKey(start),
                      e['name'],
                      '',
                      id: 'family-${e["uid"] ?? start.millisecondsSinceEpoch}',
                      start: start,
                    ),
                  ),
                );
              }),
            action('Cambiar fecha', () async {
              final d = await date(DateTime.parse(e['date']));
              if (d != null) {
                e['date'] = d.toIso8601String();
                for (final k in answers.keys.toList()) {
                  answers[k] = 'Pendiente';
                }
                await save();
              }
            }),
            for (final type in [
              'Invitación',
              'Recordatorio',
              'Cambio de planes',
            ])
              action(
                'Copiar $type',
                () => copy(
                  '$type · ${eventText(e)}\n¿Te apuntas? Sí / No / Pendiente',
                ),
              ),
            TextButton(
              onPressed: () {
                events.remove(e);
                save();
              },
              child: const Text('Eliminar comida'),
            ),
          ]),
        ],
      ),
    );
  }

  static const prompts = {
    'Recuerdos': [
      'Si pudieras volver a vivir un día de tu infancia, ¿cuál elegirías?',
      '¿Qué olor te lleva a otra cocina?',
      '¿Qué comida te recuerda a un viaje?',
    ],
    'En familia': [
      '¿Qué te gustaría que hiciéramos juntos el domingo?',
      '¿Qué has aprendido de alguien de esta mesa?',
      '¿Qué pequeña tradición inventarías hoy?',
    ],
    'Peques': [
      '¿Qué voz tendría tu fruta favorita?',
      'Si tu mascota cocinara, ¿qué haría?',
      '¿Qué nombre pondrías a una sopa azul?',
    ],
    'Para reír': [
      '¿Qué superpoder inútil elegirías?',
      '¿Cómo anunciarías esta cena en la radio?',
      '¿Qué ingrediente sería el peor compañero de piso?',
    ],
    'Juegos': [
      'Encadenad alimentos con la última letra del anterior.',
      'Describid un plato sin nombrar sus ingredientes.',
      'Inventad un cuento añadiendo una frase por turno.',
    ],
    'Retos': [
      'Decidle a cada persona algo que valoráis de ella.',
      'Inventad entre todos una cena de un solo color.',
      'Imitad por turnos un utensilio de cocina.',
    ],
  };
  String category = 'Todas';
  bool offline = false;
  List<String> get pool => [
    if (category == 'Todas')
      ...prompts.values.expand((v) => v)
    else
      ...?prompts[category],
    if (category == 'Todas' || category == 'Propias')
      ...list('custom').cast<String>(),
  ];
  void next() {
    final choices = pool;
    if (choices.isEmpty) return;
    final recent = list('recent');
    final q = choices.firstWhere(
      (s) => !recent.contains(s),
      orElse: () => recent.cast<String>().firstWhere(choices.contains),
    );
    recent.remove(q);
    recent.add(q);
    if (recent.length > 12) recent.removeAt(0);
    data['current'] = q;
    save();
  }

  List<Widget> talk() {
    final day = _dayKey(DateTime.now());
    if (data['day'] != day) {
      data['day'] = day;
      final all = prompts.values.expand((v) => v).toList();
      final offset =
          DateTime.parse(day).difference(DateTime(2026)).inDays.abs() %
          all.length;
      final q = [
        ...all.skip(offset),
        ...all.take(offset),
      ].firstWhere((s) => !list('recent').contains(s));
      data['daily'] = data['current'] = q;
      list('recent').add(q);
      if (list('recent').length > 12) list('recent').removeAt(0);
      prefs.setString(key, jsonEncode(data));
    }
    final String q = data['current'];
    final fav = list('favorites');
    if (offline)
      return [
        const SizedBox(height: 100),
        const Icon(Icons.phonelink_erase, size: 62),
        heading('Deja el móvil y disfruta del momento.'),
        Text(q),
        TextButton(
          onPressed: () => setState(() => offline = false),
          child: const Text('Volver a la mesa'),
        ),
      ];
    return [
      heading('La pregunta de hoy'),
      Text(data['daily'], style: Theme.of(context).textTheme.headlineSmall),
      const SizedBox(height: 24),
      row([
        for (final s in ['Todas', ...prompts.keys, 'Propias'])
          ChoiceChip(
            label: Text(s),
            selected: category == s,
            onSelected: (_) {
              setState(() => category = s);
              next();
            },
          ),
      ]),
      if (pool.isNotEmpty) ...[
        if (q != data['daily']) heading(q),
        row([
          action('Otra propuesta', next),
          action(
            fav.contains(q) ? 'Quitar de favoritas' : 'Guardar favorita',
            () {
              if (!fav.remove(q)) fav.add(q);
              save();
            },
          ),
          action('Sin móviles', () => setState(() => offline = true)),
        ]),
      ],
      action('Crear pregunta', () async {
        final s = await ask('Tu pregunta');
        if (s != null) {
          if (!list('custom').contains(s)) list('custom').add(s);
          category = 'Propias';
          data['current'] = s;
          await save();
        }
      }),
      if (fav.isNotEmpty) heading('Favoritas'),
      for (final s in fav)
        ListTile(
          title: Text(s),
          onTap: () {
            category = 'Todas';
            data['current'] = s;
            save();
          },
        ),
    ];
  }
}
