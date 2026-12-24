part of 'main.dart';

class _Activity {
  const _Activity(
    this.day,
    this.kind,
    this.title,
    this.details, {
    this.member = '',
    this.intake,
    this.recipe,
  });
  final String day, kind, title, member;
  final Map<String, dynamic> details;
  final Intake? intake;
  final Recipe? recipe;
  Map<String, dynamic> toJson() => {
    'fecha': day,
    'tipo': kind,
    'nombre': title,
    'miembro': member,
    ...details,
  };
}

List<_Activity> _householdActivity(HomePage home) {
  final j = home.journal, prefs = j._preferences!;
  Recipe? recipe(Object? id, String name) => j.recipes
      .where((r) => r.id == id || _normalize(r.name) == _normalize(name))
      .firstOrNull;
  final result = <_Activity>[
    for (final e in j.entries)
      _Activity(
        e.day,
        'Diario',
        e.name,
        {'kcal': e.kcal, 'macros': e.macros},
        member: e.person.isEmpty ? 'self' : e.person,
        intake: e,
        recipe: recipe(null, e.name),
      ),
  ];
  final table = jsonDecode(prefs.getString(_TableState.key) ?? '{}') as Map;
  for (final e in table['history'] ?? []) {
    final name = e['name'] as String;
    result.add(
      _Activity(
        e['day'],
        'Comida',
        name,
        Map<String, dynamic>.from(e),
        member: 'self',
        recipe: recipe(null, name),
      ),
    );
  }
  // El total manual del periodo también incluye gastos fechados en Comer ahora.
  for (final key in prefs.getKeys().where(
    (k) => k.startsWith('sobremesa.home.spent.'),
  )) {
    final start = DateTime.tryParse(key.split('.').last);
    if (start == null) continue;
    final monthly = key.contains('.month.');
    final end = monthly
        ? DateTime(start.year, start.month + 1)
        : DateUtils.addDaysToDate(start, 7);
    final recorded = result
        .where(
          (e) =>
              e.kind == 'Comida' &&
              (e.details['spendPeriod'] == key ||
                  (e.details['spendPeriod'] == null &&
                      e.day.compareTo(_dayKey(start)) >= 0 &&
                      e.day.compareTo(_dayKey(end)) < 0)),
        )
        .fold<int>(0, (n, e) => n + (e.details['spent'] as int? ?? 0));
    final other = (prefs.getInt(key) ?? 0) - recorded;
    if (other > 0)
      result.add(
        _Activity(
          _dayKey(start),
          'Gasto',
          'Gasto manual de la ${monthly ? "mensualidad" : "semana"}',
          {
            'cents': other,
            'periodEnd': _dayKey(DateUtils.addDaysToDate(end, -1)),
          },
        ),
      );
  }
  final pantry =
      jsonDecode(prefs.getString(_PantryPageState._storageKey) ?? '{}') as Map;
  for (final e in pantry['ledger'] ?? []) {
    final name = (e['name'] ?? e['store'] ?? 'Compra').toString();
    final r = recipe(e['recipeId'], name);
    final kind = switch (e['type']) {
      'ticket' => 'Compra',
      'waste' => 'Desperdicio',
      'cookedCost'
          when e['recipeId'] != null ||
              (r != null && '${e['amount']}'.endsWith(' raciones')) =>
        'Receta cocinada',
      _ => 'Consumo',
    };
    result.add(
      _Activity(
        e['date'],
        kind,
        name,
        Map<String, dynamic>.from(e),
        recipe: kind == 'Receta cocinada' ? r : null,
      ),
    );
  }
  return result..sort((a, b) => b.day.compareTo(a.day));
}

class _ActivityPage extends StatefulWidget {
  const _ActivityPage(this.home);
  final HomePage home;
  @override
  State<_ActivityPage> createState() => _ActivityState();
}

class _ActivityState extends State<_ActivityPage> {
  String member = '*', kind = 'Todos';
  DateTimeRange? range;
  HomePage get home => widget.home;
  FoodJournal get j => home.journal;
  Future<void> export(Object data, String name) async {
    final contents = const JsonEncoder.withIndent('  ').convert(data);
    if (kIsWeb) {
      downloadText(contents, 'sobremesa-$name.json', 'application/json');
    } else {
      await Clipboard.setData(ClipboardData(text: contents));
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Datos copiados en formato JSON')),
        );
    }
  }

  Future<void> edit(Intake e) async {
    final name = await _foodInput(
      context,
      title: 'Corregir registro',
      label: 'Comida',
      initial: e.name,
      validator: _requiredText,
    );
    if (name == null || !mounted) return;
    final day = await showDatePicker(
      context: context,
      initialDate: DateTime.parse(e.day),
      firstDate: DateTime(1900),
      lastDate: DateTime(2200),
    );
    if (day == null || !mounted) return;
    final energy = await _foodInput(
      context,
      title: 'Corregir consumo',
      label: 'kcal de la ración',
      initial: _number(e.kcal),
      validator: (s) {
        final v = _decimal(s ?? '');
        return v != null && v.isFinite && v >= 0
            ? null
            : 'Introduce un número positivo o cero';
      },
    );
    if (energy == null || !mounted) return;
    await _saveFoodData(
      context,
      () => j._save((d) {
        d['entries'] = [
          for (final entry in j.entries)
            if (identical(entry, e))
              Intake(
                name,
                _decimal(energy)!,
                _dayKey(day),
                person: e.person,
                planId: e.planId,
                macros: e.macros,
              )
            else
              entry,
        ];
      }),
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final all = _householdActivity(home);
    final members = {
      'self': j.displayName,
      for (final m in j.members) 'member:$m': m,
      for (final e in all)
        if (e.member.startsWith('member:')) e.member: e.member.substring(7),
    };
    final rows = all
        .where(
          (e) =>
              (kind == 'Todos' ||
                  kind == e.kind ||
                  (kind == 'Gasto' &&
                      (e.kind == 'Compra' || (e.details['spent'] ?? 0) > 0))) &&
              (member == '*' || member == e.member) &&
              (range == null ||
                  (e.day.compareTo(_dayKey(range!.start)) >= 0 &&
                      e.day.compareTo(_dayKey(range!.end)) <= 0)),
        )
        .toList();
    return _SectionPage(
      appBar: AppBar(title: const Text('Mi actividad')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _AdaptiveFields(
            first: FilledButton.tonalIcon(
              icon: const Icon(Icons.bar_chart_outlined),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => _ReportPage(home)),
              ),
              label: const Text('Estadísticas e informes'),
            ),
            second: OutlinedButton.icon(
              icon: const Icon(Icons.calendar_today_outlined),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => _HabitPage(home)),
              ),
              label: const Text('Hábitos y resumen anual'),
            ),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 12,
            children: [
              DropdownButton<String>(
                menuMaxHeight: 360,
                borderRadius: const BorderRadius.all(Radius.circular(16)),
                value: kind,
                items: [
                  for (final k in [
                    'Todos',
                    'Diario',
                    'Comida',
                    'Receta cocinada',
                    'Compra',
                    'Gasto',
                    'Consumo',
                    'Desperdicio',
                  ])
                    DropdownMenuItem(value: k, child: Text(k)),
                ],
                onChanged: (v) => setState(() => kind = v!),
              ),
              DropdownButton<String>(
                menuMaxHeight: 360,
                borderRadius: const BorderRadius.all(Radius.circular(16)),
                value: member,
                items: [
                  const DropdownMenuItem(
                    value: '*',
                    child: Text('Todo el hogar'),
                  ),
                  for (final m in members.entries)
                    DropdownMenuItem(value: m.key, child: Text(m.value)),
                ],
                onChanged: (v) => setState(() => member = v!),
              ),
              TextButton(
                onPressed: () async {
                  final r = await showDateRangePicker(
                    context: context,
                    firstDate: DateTime(1900),
                    lastDate: DateTime(2200),
                    initialDateRange: range,
                  );
                  if (r != null) setState(() => range = r);
                },
                child: Text(
                  range == null
                      ? 'Elegir fechas'
                      : '${_dayKey(range!.start)} – ${_dayKey(range!.end)}',
                ),
              ),
              if (range != null)
                TextButton(
                  onPressed: () => setState(() => range = null),
                  child: const Text('Todas las fechas'),
                ),
              TextButton(
                onPressed: () =>
                    export(rows.map((e) => e.toJson()).toList(), 'actividad'),
                child: const Text('Exportar selección'),
              ),
            ],
          ),
          if (rows.isEmpty) const Text('Sin registros en esta selección.'),
          for (final e in rows)
            Card(
              child: ExpansionTile(
                title: Text(e.title),
                subtitle: Text(
                  '${e.day} · ${e.kind} · ${members[e.member] ?? "Hogar"}',
                ),
                children: [
                  if (e.details['amount'] != null)
                    Text(e.details['amount'].toString()),
                  if (e.intake != null) Text('${_number(e.intake!.kcal)} kcal'),
                  if (e.details['cents'] != null || e.details['spent'] != null)
                    Text(_euros(e.details['cents'] ?? e.details['spent'])),
                  for (final line in e.details['rows'] ?? [])
                    Text(
                      '${line['name']} · ${line['amount']} ${line['unit'] ?? ""}',
                    ),
                  Wrap(
                    children: [
                      if (e.recipe != null)
                        TextButton(
                          onPressed: () => home.openBoardRecipe(e.recipe!),
                          child: const Text('Recuperar receta'),
                        ),
                      if (e.intake case final entry?) ...[
                        TextButton(
                          onPressed: () => edit(entry),
                          child: const Text('Editar registro'),
                        ),
                        TextButton(
                          onPressed: () async {
                            await _saveFoodData(
                              context,
                              () => j.addIntake(
                                Intake(
                                  entry.name,
                                  entry.kcal,
                                  _dayKey(DateTime.now()),
                                  person: entry.person,
                                  macros: entry.macros,
                                ),
                              ),
                            );
                            if (mounted) setState(() {});
                          },
                          child: const Text('Repetir hoy'),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
