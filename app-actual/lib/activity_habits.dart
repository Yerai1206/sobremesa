part of 'main.dart';

class _HabitPage extends StatefulWidget {
  const _HabitPage(this.home);
  final HomePage home;
  @override
  State<_HabitPage> createState() => _HabitState();
}

class _HabitState extends State<_HabitPage> {
  ProfilePreferences get prefs => widget.home.journal._preferences!;
  static const prefix = 'sobremesa.habits.';
  late bool enabled = prefs.getBool('${prefix}enabled') ?? true;
  int year = DateTime.now().year;
  Future<void> flag(String key, bool v) async {
    await prefs.setBool('$prefix$key', v);
    if (mounted) setState(() {});
  }

  Future<void> stamp() async {
    final name = await _foodInput(
      context,
      title: 'Cocina que has probado',
      label: 'Por ejemplo, italiana',
      initial: '',
      validator: _requiredText,
    );
    if (name == null) return;
    final stamps = prefs.getStringList('${prefix}passport') ?? [];
    if (stamps.any((s) => _normalize(s.substring(11)) == _normalize(name)))
      return;
    await prefs.setStringList('${prefix}passport', [
      ...stamps,
      '${_dayKey(DateTime.now())} $name',
    ]);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final all = _householdActivity(widget.home),
        now = DateUtils.dateOnly(DateTime.now()),
        monday = DateUtils.addDaysToDate(now, 1 - now.weekday);
    final report = _Report(all, DateTime(1900), now),
        annual = _Report(all, DateTime(year), DateTime(year, 12, 31)),
        week = _Report(all, monday, now);
    final passport = prefs.getStringList('${prefix}passport') ?? [];
    final plan = widget.home.calendar?.call();
    final weeks = <String>{
      for (final entry in (plan?.days ?? <String, _MenuDay>{}).entries)
        if (entry.value.dishes.isNotEmpty && !entry.value.outside)
          _dayKey(_firstDay(DateTime.parse(entry.key))),
    };
    final savings = prefs.getInt('${prefix}savings') ?? 0;
    final challenge = 'challenge.${_dayKey(monday)}';
    final years = {
      now.year,
      year,
      ...all.map((a) => DateTime.parse(a.day).year),
      ...passport.map((s) => int.parse(s.substring(0, 4))),
    }.toList()..sort((a, b) => b.compareTo(a));
    return _SectionPage(
      appBar: AppBar(title: const Text('Hábitos y resumen anual')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SwitchListTile(
            title: const Text('Activar logros y retos'),
            value: enabled,
            onChanged: (v) async {
              await flag('enabled', v);
              if (mounted) setState(() => enabled = v);
            },
          ),
          if (enabled) ...[
            for (final goal in <(String, int, int, String)>[
              (
                'Cero desperdicio',
                report.rescuedCount,
                10,
                'alimentos en riesgo aprovechados',
              ),
              ('Gran ahorrador', savings, 5000, 'céntimos de ahorro anotados'),
              ('Pequeño chef', report.homeMeals, 25, 'recetas cocinadas'),
              ('En familia', report.shared, 20, 'comidas compartidas'),
              ('Explorador', passport.length, 5, 'cocinas probadas'),
              ('Organizado', weeks.length, 4, 'semanas planificadas'),
            ])
              ListTile(
                leading: Icon(
                  goal.$2 >= goal.$3
                      ? Icons.stars
                      : Icons.radio_button_unchecked,
                ),
                title: Text(goal.$1),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      goal.$1 == 'Gran ahorrador'
                          ? '${_euros(savings)} de 50 € anotados'
                          : '${goal.$2} de ${goal.$3} ${goal.$4}',
                    ),
                    LinearProgressIndicator(
                      value: (goal.$2 / goal.$3).clamp(0, 1),
                    ),
                  ],
                ),
              ),
            TextButton(
              onPressed: () async {
                final entry = await _foodInput(
                  context,
                  title: 'Ahorro al comparar compras',
                  label: 'Ahorro que has comprobado (€)',
                  initial: '',
                  validator: (v) => _validDecimal(v, min: 0.01, max: 10000),
                );
                if (entry != null) {
                  final before = prefs.getInt('${prefix}savings') ?? 0,
                      after = before + (_decimal(entry)! * 100).round();
                  await prefs.setInt('${prefix}savings', after);
                  if (mounted) {
                    setState(() {});
                    if (before < 5000 && after >= 5000)
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('★ Gran ahorrador conseguido'),
                        ),
                      );
                  }
                }
              },
              child: const Text('Anotar ahorro comprobado'),
            ),
            SwitchListTile(
              title: const Text('Reto semanal · Cocina en casa dos veces'),
              subtitle: Text(
                '${_dayKey(monday)} · ${week.homeMeals} comidas caseras',
              ),
              value: prefs.getBool('$prefix$challenge') ?? false,
              onChanged: (v) => flag(challenge, v),
            ),
            if (prefs.getBool('$prefix$challenge') == true &&
                week.homeMeals >= 2)
              const Text('★ Reto semanal conseguido'),
            Text(
              'Pasaporte gastronómico',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            Wrap(
              spacing: 6,
              children: [
                for (final s in passport) Chip(label: Text(s.substring(11))),
              ],
            ),
            TextButton(
              onPressed: stamp,
              child: const Text('Añadir cocina probada'),
            ),
          ],
          ListTile(
            title: const Text('Tu año en Sobremesa'),
            trailing: DropdownButton<int>(
              menuMaxHeight: 360,
              borderRadius: const BorderRadius.all(Radius.circular(16)),
              value: year,
              items: [
                for (final y in years)
                  DropdownMenuItem(value: y, child: Text('$y')),
              ],
              onChanged: (v) => setState(() => year = v!),
            ),
          ),
          Text(
            '${annual.homeMeals} comidas caseras · ${annual.shared} comidas compartidas\n${annual.variety.length} ingredientes distintos · ${_number(annual.rescuedGrams / 1000)} kg aprovechados\nTus recetas más cocinadas: ${annual.top(annual.dishes)}',
          ),
        ],
      ),
    );
  }
}
