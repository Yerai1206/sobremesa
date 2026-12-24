part of 'main.dart';

DateTime _shiftDate(DateTime d, int days) =>
    DateTime(d.year, d.month, d.day + days);
DateTime _firstDay(DateTime d) => _shiftDate(d, 1 - d.weekday);
const _weekdayNames = [
  'Lunes',
  'Martes',
  'Miércoles',
  'Jueves',
  'Viernes',
  'Sábado',
  'Domingo',
];
const _monthNames = [
  'ene.',
  'feb.',
  'mar.',
  'abr.',
  'may.',
  'jun.',
  'jul.',
  'ago.',
  'sept.',
  'oct.',
  'nov.',
  'dic.',
];
String _shortDate(DateTime d) => '${d.day} ${_monthNames[d.month - 1]}';

class _MenuDay {
  _MenuDay();
  final dishes = <String, String>{};
  final locks = <String>{};
  final guests = <String>[];
  int? people;
  bool outside = false;
  Map<String, dynamic> toJson() => {
    'dishes': dishes,
    'locks': locks.toList(),
    'guests': guests,
    'people': people,
    'outside': outside,
  };
  factory _MenuDay.fromJson(Map data) => _MenuDay()
    ..dishes.addAll(Map<String, String>.from(data['dishes']))
    ..locks.addAll(List<String>.from(data['locks']))
    ..guests.addAll(List<String>.from(data['guests']))
    ..people = data['people'] as int?
    ..outside = data['outside'] == true;
}

class WeeklyPrepPage extends StatefulWidget {
  final VoidCallback? onShopping;
  const WeeklyPrepPage({
    this.onShopping,
    super.key,
    this.active = true,
    required this.journal,
    required this.stock,
    required this.openRecipe,
    this.onChanged,
  });
  final bool active;
  final FoodJournal journal;
  final List<PantryItem> stock;
  final ValueChanged<Recipe> openRecipe;
  final VoidCallback? onChanged;
  @override
  State<WeeklyPrepPage> createState() => _MenuCalendarState();
}

class _MenuCalendarState extends State<WeeklyPrepPage> {
  static const storage = 'sobremesa.menu.calendar.v1';
  final days = <String, _MenuDay>{};
  final favorites = <String, Map>{};
  final rates = <String, double>{};
  final groupRates = <PantryGroup, double>{};
  Map<String, Recipe> recipes = {};
  final costs = <String, double?>{};
  final groups = <String, Set<PantryGroup>>{};
  final ingredients = <String, Set<String>>{};
  final weekdays = {1, 2, 3, 4, 5, 6, 7};
  final kinds = {...MealKind.values};
  DateTime selected = _shiftDate(DateTime.now(), 0);
  String span = 'Semana', signature = '';
  bool ready = false, failed = false, saving = false, initialized = false;

  ProfilePreferences get prefs => widget.journal._preferences!;
  Map<String, String> get profile => widget.journal.kitchenProfile;
  String get settingsSignature => jsonEncode([
    profile,
    widget.journal.excluded,
    widget.journal.profiles['self']?['allergies'],
    widget.journal.profiles['self']?['other'],
    widget.journal.profiles['self']?['dislike'],
    widget.journal.target,
    widget.journal.eatingPlan.name,
    widget.journal.members,
    widget.journal.recipes.map((r) => r.toJson()).toList(),
    prefs.getStringList('sobremesa.home.attendance.${_dayKey(DateTime.now())}'),
    widget.journal.prices.map((p) => p.toJson()).toList(),
  ]);
  int get defaultPeople =>
      (int.tryParse(profile['people'] ?? '') ??
              {widget.journal.displayName, ...widget.journal.members}.length)
          .clamp(1, 99);
  int count(DateTime date, _MenuDay day) {
    final attendance = prefs.getStringList(
      'sobremesa.home.attendance.${_dayKey(date)}',
    );
    return (day.people ?? attendance?.length ?? defaultPeople) +
        day.guests.length;
  }

  DateTime get monday => _firstDay(selected);
  List<DateTime> get week => List.generate(7, (i) => _shiftDate(monday, i));
  List<DateTime> get period => switch (span) {
    'Día' => [selected],
    'Mes' => List.generate(
      DateTime(selected.year, selected.month + 1, 0).day,
      (i) => DateTime(selected.year, selected.month, i + 1),
    ),
    _ => week,
  };
  String hour(MealKind kind) =>
      profile[kind.label] ?? ['08:00', '14:00', '17:30', '20:30'][kind.index];
  List<MealPlan> get upcoming {
    final events = <MealPlan>[];
    final today = _dayKey(DateTime.now());
    for (final entry in days.entries.where(
      (e) => e.key.compareTo(today) >= 0 && !e.value.outside,
    )) {
      final date = DateTime.parse(entry.key);
      if (count(date, entry.value) == 0) continue;
      for (final kind in MealKind.values) {
        final r = recipes[entry.value.dishes[kind.name]];
        if (r == null) continue;
        final clock = hour(kind).split(':');
        final start = DateTime(
          date.year,
          date.month,
          date.day,
          int.tryParse(clock.first) ?? 14,
          int.tryParse(clock.last) ?? 0,
        );
        events.add(
          MealPlan(
            entry.key,
            r.name,
            kind.label,
            recipeId: r.id,
            start: start,
            reminder: 0,
          ),
        );
      }
    }
    return events;
  }

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void didUpdateWidget(covariant WeeklyPrepPage old) {
    super.didUpdateWidget(old);
    if (!ready || saving) return;
    if (signature != settingsSignature || (widget.active && !initialized)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && ready && !saving) reconcile();
      });
    }
  }

  Future<void> load() async {
    try {
      final catalog = await _RetailCatalog.loadBundled();
      final dates = catalog.dates;
      final samples = <PantryGroup, List<double>>{};
      for (final p in catalog.products.where((p) => p.unit == 'kg')) {
        final price = dates
            .map((d) => catalog.prices[d]?['mercadona']?[p.id])
            .whereType<double>()
            .firstOrNull;
        if (price == null) continue;
        rates[_normalize(p.name)] = price;
        (samples[_suggestPantryGroup(p.name)] ??= []).add(price);
      }
      for (final e in samples.entries) {
        e.value.sort();
        groupRates[e.key] = e.value[e.value.length ~/ 2];
      }
      if (!mounted) return;
      final raw = prefs.getString(storage);
      if (raw != null) {
        final data = jsonDecode(raw) as Map;
        for (final e in (data['days'] as Map).entries) {
          days[e.key] = _MenuDay.fromJson(e.value);
        }
        favorites.addAll(Map<String, Map>.from(data['favorites']));
        weekdays
          ..clear()
          ..addAll(List<int>.from(data['weekdays']));
        kinds
          ..clear()
          ..addAll(
            List<String>.from(data['kinds']).map(MealKind.values.byName),
          );
        initialized = true;
        signature = data['signature'] as String? ?? settingsSignature;
      }
      indexRecipes();
      if (raw == null) {
        final legacy = prefs.getString('sobremesa.weeklyPrep.v1');
        final old = legacy == null ? null : jsonDecode(legacy);
        final ids =
            old?['profile'] == profile['revision'] && old?['ids'] != null
            ? List<String>.from(old['ids'])
            : _picks(profile, 'menu');
        if (ids.length == 10) {
          for (var i = 0; i < 10; i++) {
            final day = days.putIfAbsent(_dayKey(week[i ~/ 2]), _MenuDay.new);
            if (recipes.containsKey(ids[i]))
              day.dishes[i.isEven ? 'comida' : 'cena'] = ids[i];
            day.people = old?['people'] as int?;
          }
        }
      }
      setState(() {
        ready = true;
        failed = false;
      });
      if (widget.active || days.isNotEmpty) {
        reconcile();
      } else {
        signature = settingsSignature;
      }
    } catch (_) {
      if (mounted) setState(() => failed = true);
    }
  }

  void indexRecipes() {
    recipes = {
      for (final r in widget.journal.recipes)
        if (widget.journal.allowsForProfile(r) &&
            _fitsKitchenMenu(profile, r) &&
            !r.ingredients.any(
              (i) =>
                  widget.journal.excluded.any((x) => _matchesName(i.name, x)),
            ))
          r.id: r,
    };
    for (final r in recipes.values) {
      ingredients[r.id] = {for (final i in r.ingredients) _normalize(i.name)};
      groups[r.id] = {
        for (final i in r.ingredients) _suggestPantryGroup(i.name),
      };
      var total = 0.0, complete = true;
      for (final i in r.ingredients) {
        final name = _normalize(i.name);
        final own = widget.journal.prices
            .where((p) => p.ingredient == name && p.grams > 0)
            .lastOrNull;
        final rate = own != null
            ? own.cents * 10 / own.grams
            : rates[name] ?? groupRates[_suggestPantryGroup(i.name)];
        if (rate == null) {
          complete = false;
          break;
        }
        total += rate * i.grams / 1000 / r.servings;
      }
      costs[r.id] = complete ? total : null;
    }
  }

  void reconcile() {
    final changed = signature != settingsSignature;
    indexRecipes();
    signature = settingsSignature;
    if (!initialized && !widget.active && days.isEmpty) return;
    if (!initialized) {
      generate(week, fillOnly: true);
      initialized = true;
    } else if (changed) {
      final today = _dayKey(DateTime.now());
      for (final e in days.entries.where((e) => e.key.compareTo(today) >= 0)) {
        for (final k in e.value.dishes.keys.toList()) {
          if (!recipes.containsKey(e.value.dishes[k])) {
            e.value.locks.remove(k);
            e.value.dishes[k] = '';
          }
        }
      }
      generate(
        days.keys
            .where((k) => k.compareTo(today) >= 0)
            .map(DateTime.parse)
            .toList(),
        existingOnly: true,
      );
    }
    commit();
  }

  Future<void> commit() async {
    setState(() => saving = true);
    final data = jsonEncode({
      'signature': signature,
      'days': days,
      'favorites': favorites,
      'weekdays': weekdays.toList(),
      'kinds': kinds.map((k) => k.name).toList(),
    });
    final ok = await _saveFoodData(context, () async {
      if (!await prefs.setString(storage, data)) throw StateError('menu');
    });
    if (mounted) {
      setState(() {
        saving = false;
        failed = !ok;
      });
      widget.onChanged?.call();
    }
  }

  void generate(
    List<DateTime> dates, {
    bool economical = false,
    double? dailyAllowance,
    bool fillOnly = false,
    bool existingOnly = false,
  }) {
    final pantry = {
      for (final i in widget.stock.where((i) => (i.daysLeft ?? 0) >= 0))
        _normalize(i.name),
    };
    final urgent = {
      for (final i in widget.stock.where(
        (i) => (i.daysLeft ?? 0) >= 0 && (i.daysToReview ?? 99) <= 3,
      ))
        _normalize(i.name),
    };
    final budget = _decimal(profile['amount'] ?? '');
    final hits = <String, int>{}, foodHits = <String, int>{};
    final groupHits = <PantryGroup, int>{};
    void used(String id) {
      hits.update(id, (v) => v + 1, ifAbsent: () => 1);
      for (final n in ingredients[id] ?? <String>{}) {
        foodHits.update(n, (v) => v + 1, ifAbsent: () => 1);
      }
      for (final g in groups[id] ?? <PantryGroup>{}) {
        groupHits.update(g, (v) => v + 1, ifAbsent: () => 1);
      }
    }

    for (final d in dates) {
      final day = days[_dayKey(d)];
      if (day != null && !day.outside) {
        for (final k in day.dishes.keys.where(
          (k) => day.locks.contains(k) || fillOnly,
        )) {
          used(day.dishes[k]!);
        }
      }
    }
    for (final d in dates) {
      if (!existingOnly && !weekdays.contains(d.weekday)) continue;
      final day = days.putIfAbsent(_dayKey(d), _MenuDay.new);
      if (day.outside) continue;
      final people = count(d, day);
      for (final kind in MealKind.values) {
        final key = kind.name;
        if (existingOnly ? !day.dishes.containsKey(key) : !kinds.contains(kind))
          continue;
        if (day.locks.contains(key) ||
            (fillOnly && day.dishes.containsKey(key)))
          continue;
        final old = day.dishes[key];
        final share = [.22, .36, .12, .30][kind.index];
        final limit = dailyAllowance != null
            ? dailyAllowance * share / (people > 0 ? people : 1)
            : budget == null
            ? null
            : budget /
                  (profile['period'] == 'Mensual'
                      ? DateTime(d.year, d.month + 1, 0).day
                      : 7) *
                  share /
                  (people > 0 ? people : 1);
        final target = (widget.journal.target ?? 2000) * share;
        double score(Recipe r) {
          final names = ingredients[r.id]!,
              gs = groups[r.id]!,
              cost = costs[r.id];
          return (economical ? (cost ?? 15) * 12 : 0) +
              (hits[r.id] ?? 0) * 12 +
              (r.id == old ? 6 : 0) +
              (widget.journal.counting
                  ? (r.kcalPerServing - target).abs() / target * 4
                  : 0) +
              (limit == null
                  ? 0
                  : cost == null
                  ? 9
                  : (cost - limit).clamp(0, 10000) * 6) -
              names.intersection(urgent).length * 4 -
              names.intersection(pantry).length * 1.5 -
              names.where(foodHits.containsKey).length * .35 +
              gs.fold<double>(0, (sum, g) => sum + (groupHits[g] ?? 0) * .05) -
              _mealPreference(profile, r) * .5;
        }

        Recipe? best;
        double bestScore = double.infinity;
        for (final r in recipes.values.where((r) => r.kind == kind)) {
          final value = score(r);
          if (value < bestScore) {
            bestScore = value;
            best = r;
          }
        }
        day.dishes[key] = best?.id ?? '';
        if (best != null) used(best.id);
      }
    }
  }

  String get periodTitle => span == 'Día'
      ? _shortDate(selected)
      : '${_shortDate(period.first)} – ${_shortDate(period.last)}';
  void navigate(int delta) => setState(() {
    selected = span == 'Mes'
        ? DateTime(selected.year, selected.month + delta, 1)
        : _shiftDate(selected, delta * (span == 'Semana' ? 7 : 1));
  });
  Future<void> chooseDate() async {
    final result = await showDatePicker(
      context: context,
      initialDate: selected,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100, 12, 31),
    );
    if (result != null && mounted) setState(() => selected = result);
  }

  Future<void> configure() async {
    final chosenDays = {...weekdays}, chosenMeals = {...kinds};
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, refresh) => AlertDialog(
          title: const Text('Elegir días y comidas'),
          scrollable: true,
          content: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(periodTitle),
              const SizedBox(height: 12),
              Wrap(
                spacing: 6,
                children: [
                  for (var i = 1; i <= 7; i++)
                    FilterChip(
                      label: Text(_weekdayNames[i - 1]),
                      selected: chosenDays.contains(i),
                      onSelected: (v) => refresh(() {
                        if (v) {
                          chosenDays.add(i);
                        } else {
                          chosenDays.remove(i);
                        }
                      }),
                    ),
                ],
              ),
              const Divider(),
              Wrap(
                spacing: 6,
                children: [
                  for (final k in MealKind.values)
                    FilterChip(
                      label: Text(k.label),
                      selected: chosenMeals.contains(k),
                      onSelected: (v) => refresh(() {
                        if (v) {
                          chosenMeals.add(k);
                        } else {
                          chosenMeals.remove(k);
                        }
                      }),
                    ),
                ],
              ),
              const Text(
                'Se regeneran solo los turnos elegidos. Los platos bloqueados se conservan.',
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed:
                  chosenMeals.isEmpty ||
                      !period.any((d) => chosenDays.contains(d.weekday))
                  ? null
                  : () => Navigator.pop(ctx, true),
              child: const Text('Generar menú'),
            ),
          ],
        ),
      ),
    );
    if (ok == true && mounted) {
      weekdays
        ..clear()
        ..addAll(chosenDays);
      kinds
        ..clear()
        ..addAll(chosenMeals);
      generate(period);
      await commit();
    }
  }

  Future<void> household(_MenuDay day) async {
    var people = (day.people ?? count(selected, day) - day.guests.length)
        .toString();
    var guestText = day.guests.join(', ');
    final form = GlobalKey<FormState>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Comensales · ${_shortDate(selected)}'),
        scrollable: true,
        content: Form(
          key: form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                initialValue: people,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Personas del hogar',
                ),
                onChanged: (v) => people = v,
                validator: (v) {
                  final n = int.tryParse(v ?? '');
                  return n == null || n < 0 || n > 99
                      ? 'Introduce de 0 a 99 personas'
                      : null;
                },
              ),
              TextFormField(
                initialValue: guestText,
                decoration: const InputDecoration(
                  labelText: 'Invitados ocasionales',
                  hintText: 'Nombres separados por comas',
                ),
                onChanged: (v) => guestText = v,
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
              if (form.currentState!.validate()) Navigator.pop(ctx, true);
            },
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
    if (ok == true && mounted) {
      day.people = int.parse(people);
      day.guests
        ..clear()
        ..addAll(
          guestText
              .split(',')
              .map((s) => s.trim())
              .where((s) => s.isNotEmpty)
              .toSet(),
        );
      days[_dayKey(selected)] = day;
      generate([selected], existingOnly: true);
      await commit();
    }
  }

  Future<void> chooseRecipe(MealKind kind, _MenuDay day) async {
    final choices = recipes.values.where((r) => r.kind == kind).toList();
    var query = '';
    final id = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, refresh) => FractionallySizedBox(
          heightFactor: .8,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Elegir receta · ${kind.label}',
                  style: Theme.of(ctx).textTheme.titleLarge,
                ),
                TextField(
                  decoration: const InputDecoration(
                    labelText: 'Buscar receta',
                    prefixIcon: Icon(Icons.search),
                  ),
                  onChanged: (v) => refresh(() => query = _normalize(v)),
                ),
                if (choices.isEmpty)
                  const Text('No hay recetas compatibles para este turno.'),
                Expanded(
                  child: ListView(
                    children: [
                      for (final r in choices.where(
                        (r) => _normalize(r.name).contains(query),
                      ))
                        ListTile(
                          title: Text(r.name),
                          subtitle: !widget.journal.counting
                              ? null
                              : Text(
                                  '${r.kcalPerServing.round()} kcal por persona',
                                ),
                          onTap: () => Navigator.pop(ctx, r.id),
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
    if (id != null && mounted) {
      day.dishes[kind.name] = id;
      days[_dayKey(selected)] = day;
      await commit();
    }
  }

  bool canMove(MealKind k, DateTime dest) {
    final source = days[_dayKey(selected)], target = days[_dayKey(dest)];
    return _dayKey(dest) != _dayKey(selected) &&
        source?.dishes[k.name] != null &&
        source?.outside != true &&
        source?.locks.contains(k.name) != true &&
        target?.outside != true &&
        target?.locks.contains(k.name) != true;
  }

  Future<void> move(MealKind k, DateTime dest) async {
    if (!canMove(k, dest)) return;
    final source = days[_dayKey(selected)]!,
        target = days.putIfAbsent(_dayKey(dest), _MenuDay.new);
    final old = target.dishes[k.name];
    target.dishes[k.name] = source.dishes.remove(k.name)!;
    if (old != null) source.dishes[k.name] = old;
    selected = dest;
    await commit();
  }

  Map snapshot(DateTime start) => {
    for (var i = 0; i < 7; i++)
      if (days[_dayKey(_shiftDate(start, i))] case final d?)
        '$i': jsonDecode(jsonEncode(d)),
  };
  Future<void> copyWeek() async {
    final sources = <String, Map>{};
    for (final key in days.keys) {
      final start = _firstDay(DateTime.parse(key));
      if (start.isBefore(monday))
        sources.putIfAbsent(
          'Semana del ${_shortDate(start)} ${start.year}',
          () => snapshot(start),
        );
    }
    for (final e in favorites.entries) {
      sources['★ ${e.key}'] = e.value;
    }
    final choice = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Copiar una semana'),
        children: [
          if (sources.isEmpty)
            const Padding(
              padding: EdgeInsets.all(20),
              child: Text(
                'Aquí aparecerán tus semanas anteriores y favoritas.',
              ),
            ),
          for (final key in sources.keys)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, key),
              child: Text(key),
            ),
        ],
      ),
    );
    if (choice == null || !mounted) return;
    for (var i = 0; i < 7; i++) {
      final key = _dayKey(week[i]),
          original = days[key],
          data = sources[choice]!['$i'];
      final next = data == null ? _MenuDay() : _MenuDay.fromJson(data);
      next.dishes.removeWhere((_, v) => !recipes.containsKey(v));
      next.locks.removeWhere((k) => !next.dishes.containsKey(k));
      if (original != null) {
        for (final k in original.locks) {
          if (original.dishes[k] case final id?) {
            next.dishes[k] = id;
            next.locks.add(k);
          }
        }
      }
      days[key] = next;
    }
    await commit();
  }

  Widget shopping() {
    final amounts = <String, double>{},
        names = <String, String>{},
        uses = <String, int>{};
    final servings = <String, int>{};
    for (final date in period) {
      final day = days[_dayKey(date)];
      if (day == null || day.outside) continue;
      final diners = count(date, day);
      if (diners == 0) continue;
      for (final id in day.dishes.values) {
        final r = recipes[id];
        if (r == null) continue;
        servings.update(id, (v) => v + diners, ifAbsent: () => diners);
        for (final i in r.ingredients) {
          final key = _normalize(i.name);
          names[key] = i.name;
          uses.update(key, (n) => n + 1, ifAbsent: () => 1);
          amounts.update(
            key,
            (n) => n + i.grams * diners / r.servings,
            ifAbsent: () => i.grams * diners / r.servings,
          );
        }
      }
    }
    final stock = <String, double>{};
    for (final i in widget.stock.where(
      (i) => (i.daysLeft ?? 0) >= 0 && (i.unit == 'kg' || i.unit == 'g'),
    )) {
      final key = _normalize(i.name);
      stock.update(
        key,
        (n) => n + (i.amount ?? 0) * (i.unit == 'kg' ? 1000 : 1),
        ifAbsent: () => (i.amount ?? 0) * (i.unit == 'kg' ? 1000 : 1),
      );
    }
    final missing =
        amounts.keys.where((k) => amounts[k]! > (stock[k] ?? 0)).toList()
          ..sort();
    final known = servings.keys.every((id) => costs[id] != null);
    final total = servings.entries.fold<double>(
      0,
      (n, e) => n + (costs[e.key] ?? 0) * e.value,
    );
    return Column(
      children: [
        Card(
          child: ExpansionTile(
            leading: const Icon(Icons.shopping_basket_outlined),
            title: const Text('Lista de compra'),
            subtitle: Text(
              '${missing.length} ingredientes pendientes · $periodTitle',
            ),
            children: [
              if (widget.onShopping != null)
                TextButton.icon(
                  onPressed: widget.onShopping,
                  icon: const Icon(Icons.checklist),
                  label: const Text('Preparar lista del menú'),
                ),
              if (missing.isEmpty)
                const ListTile(title: Text('Nada pendiente para este periodo')),
              for (final k in missing)
                ListTile(
                  title: Text(names[k]!),
                  trailing: Text('${_number(amounts[k]! - (stock[k] ?? 0))} g'),
                ),
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'Se descuenta la despensa registrada en gramos y kilos. Comprueba los productos anotados en otras unidades.',
                ),
              ),
            ],
          ),
        ),
        Card(
          child: ExpansionTile(
            leading: const Icon(Icons.soup_kitchen_outlined),
            title: const Text('Una semana más fácil'),
            subtitle: const Text('Comidas y cenas para dejar preparadas'),
            children: [
              ListTile(
                title: Text(
                  known
                      ? 'Coste estimado · ${_euros(total * 100)}'
                      : 'Coste parcial · ${_euros(total * 100)}',
                ),
                subtitle: const Text(
                  'Por cantidad utilizada. Se emplean tus precios, referencias del catálogo y, cuando falta el producto, la mediana de su grupo.',
                ),
              ),
              for (final e in servings.entries)
                ListTile(
                  title: Text(recipes[e.key]!.name),
                  trailing: Text('${e.value} rac.'),
                  onTap: () => widget.openRecipe(recipes[e.key]!),
                ),
              if (uses.values.any((n) => n > 1))
                ListTile(
                  title: const Text('Ingredientes compartidos'),
                  subtitle: Text(
                    uses.keys
                        .where((k) => uses[k]! > 1)
                        .map((k) => names[k])
                        .take(8)
                        .join(', '),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget dish(MealKind k, _MenuDay day) {
    final id = day.dishes[k.name],
        r = recipes[id],
        locked = day.locks.contains(k.name);
    final cost = costs[id];
    final tile = Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      child: ListTile(
        leading: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              hour(k),
              style: _TableStyle.numbers.copyWith(fontWeight: FontWeight.bold),
            ),
            Icon(
              [
                Icons.wb_twilight,
                Icons.wb_sunny_outlined,
                Icons.local_cafe_outlined,
                Icons.nightlight_outlined,
              ][k.index],
              size: 18,
            ),
          ],
        ),
        title: Text(r?.name ?? 'Añadir ${k.label.toLowerCase()}'),
        subtitle: Text(
          [
            k.label,
            if (r != null)
              cost == null
                  ? 'Precio pendiente'
                  : '≈ ${_euros(cost * 100)} por persona',
            if (locked) 'Bloqueada',
          ].join(' · '),
        ),
        onTap: r == null
            ? () => chooseRecipe(k, day)
            : () => widget.openRecipe(r),
        trailing: PopupMenuButton<String>(
          tooltip: 'Opciones de ${k.label}',
          onSelected: (v) async {
            switch (v) {
              case 'edit':
                await chooseRecipe(k, day);
              case 'lock':
                if (locked) {
                  day.locks.remove(k.name);
                } else {
                  day.locks.add(k.name);
                }
                await commit();
              case 'remove':
                day.dishes.remove(k.name);
                await commit();
              case 'move':
                final dest = await showDatePicker(
                  context: context,
                  currentDate: selected,
                  firstDate: DateTime(2000),
                  lastDate: DateTime(2100),
                  selectableDayPredicate: (d) => canMove(k, d),
                );
                if (dest != null && mounted) await move(k, dest);
            }
          },
          itemBuilder: (_) => [
            if (!locked)
              const PopupMenuItem(value: 'edit', child: Text('Elegir receta')),
            if (r != null)
              PopupMenuItem(
                value: 'lock',
                child: Text(locked ? 'Desbloquear receta' : 'Bloquear receta'),
              ),
            if (r != null && !locked)
              const PopupMenuItem(
                value: 'move',
                child: Text('Mover o intercambiar'),
              ),
            if (id != null && !locked)
              const PopupMenuItem(
                value: 'remove',
                child: Text('Quitar del día'),
              ),
          ],
        ),
      ),
    );
    if (r == null || locked) return tile;
    return LongPressDraggable<MealKind>(
      data: k,
      feedback: Material(
        elevation: 4,
        child: Padding(padding: const EdgeInsets.all(14), child: Text(r.name)),
      ),
      child: tile,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (failed)
      return Center(
        child: TextButton(
          onPressed: ready ? commit : load,
          child: Text(
            ready ? 'Reintentar guardar el menú' : 'Reintentar cargar el menú',
          ),
        ),
      );
    if (!ready) return const Center(child: CircularProgressIndicator());
    final day = days[_dayKey(selected)] ?? _MenuDay();
    final weekKey = _dayKey(monday);
    final selectedKinds = MealKind.values
        .where((k) => day.dishes.containsKey(k.name))
        .toList();
    return AbsorbPointer(
      absorbing: saving,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(24, 12, 24, 40),
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 12,
            children: [
              Text(
                'Menú semanal',
                style: Theme.of(context).textTheme.headlineLarge?.copyWith(
                  fontSize: MediaQuery.sizeOf(context).width < 680 ? 28 : 36,
                ),
              ),
              SegmentedButton<String>(
                showSelectedIcon: false,
                segments: [
                  for (final s in ['Día', 'Semana', 'Mes'])
                    ButtonSegment(value: s, label: Text(s)),
                ],
                selected: {span},
                onSelectionChanged: (v) => setState(() => span = v.first),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Card(
            margin: EdgeInsets.zero,
            child: Row(
              children: [
                IconButton(
                  tooltip: 'Periodo anterior',
                  onPressed: () => navigate(-1),
                  icon: const Icon(Icons.chevron_left),
                ),
                Expanded(
                  child: TextButton(
                    onPressed: chooseDate,
                    child: Text(periodTitle),
                  ),
                ),
                IconButton(
                  tooltip: 'Periodo siguiente',
                  onPressed: () => navigate(1),
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, box) {
              final dates = span == 'Mes' ? period : week;
              final gap = box.maxWidth < 480 ? 4.0 : 8.0;
              final width = (box.maxWidth - 6 * gap) / 7;
              return Wrap(
                spacing: gap,
                runSpacing: 8,
                children: [
                  if (dates.isNotEmpty && dates.first.weekday != 1)
                    SizedBox(
                      width: (dates.first.weekday - 1) * (width + gap) - gap,
                    ),
                  for (final d in dates)
                    SizedBox(
                      width: width - .01,
                      child: DragTarget<MealKind>(
                        onWillAcceptWithDetails: (x) => canMove(x.data, d),
                        onAcceptWithDetails: (x) => move(x.data, d),
                        builder: (ctx, over, rejected) => ChoiceChip(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          labelPadding: EdgeInsets.zero,
                          tooltip:
                              '${_weekdayNames[d.weekday - 1]} ${_shortDate(d)}',
                          showCheckmark: false,
                          selectedColor: over.isEmpty
                              ? null
                              : _colors(context).tertiaryContainer,
                          label: Center(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    [
                                      'L',
                                      'M',
                                      'X',
                                      'J',
                                      'V',
                                      'S',
                                      'D',
                                    ][d.weekday - 1],
                                  ),
                                  Text(
                                    '${d.day}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          selected: _dayKey(d) == _dayKey(selected),
                          onSelected: (_) => setState(() => selected = d),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: 16),
          Text(
            '${_weekdayNames[selected.weekday - 1]}, ${_shortDate(selected)}',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          Wrap(
            spacing: 8,
            children: [
              TextButton.icon(
                onPressed: () => household(day),
                icon: const Icon(Icons.people_outline),
                label: Text(
                  '${count(selected, day)} ${count(selected, day) == 1 ? "comensal" : "comensales"}',
                ),
              ),
              FilterChip(
                label: const Text('Comemos fuera'),
                selected: day.outside,
                onSelected: (v) {
                  days[_dayKey(selected)] = day;
                  day.outside = v;
                  commit();
                },
              ),
              PopupMenuButton<MealKind>(
                tooltip: 'Añadir comida manualmente',
                onSelected: (k) => chooseRecipe(k, day),
                enabled: !day.outside,
                itemBuilder: (_) => [
                  for (final k in MealKind.values.where(
                    (k) => !day.locks.contains(k.name),
                  ))
                    PopupMenuItem(value: k, child: Text(k.label)),
                ],
                child: const Padding(
                  padding: EdgeInsets.all(12),
                  child: Text('+ Añadir comida'),
                ),
              ),
            ],
          ),
          if (day.guests.isNotEmpty)
            Text('Invitados · ${day.guests.join(", ")}'),
          if (day.outside)
            const ListTile(
              leading: Icon(Icons.restaurant),
              title: Text('Hoy comemos fuera'),
            )
          else if (selectedKinds.isEmpty)
            const ListTile(
              title: Text('Este día está libre'),
              subtitle: Text('Añade una comida o genera tu menú.'),
            )
          else
            for (final k in selectedKinds) dish(k, day),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                onPressed: () {
                  generate(period);
                  commit();
                },
                icon: const Icon(Icons.refresh),
                label: const Text('Regenerar menú'),
              ),
              OutlinedButton.icon(
                onPressed: configure,
                icon: const Icon(Icons.tune),
                label: const Text('Elegir días y comidas'),
              ),
              IconButton(
                tooltip: 'Copiar semana anterior o favorita',
                onPressed: copyWeek,
                icon: const Icon(Icons.copy_outlined),
              ),
              IconButton(
                tooltip: 'Guardar semana favorita',
                onPressed: () {
                  favorites[weekKey] = snapshot(monday);
                  commit();
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Semana guardada en favoritas'),
                    ),
                  );
                },
                icon: Icon(
                  favorites.containsKey(weekKey)
                      ? Icons.star
                      : Icons.star_border,
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          shopping(),
        ],
      ),
    );
  }
}
