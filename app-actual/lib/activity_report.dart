part of 'main.dart';

class _Report {
  int spend = 0,
      measuredMeals = 0,
      portions = 0,
      mealCost = 0,
      shared = 0,
      homeMeals = 0,
      minutes = 0,
      rescuedCount = 0,
      wasteEvents = 0;
  double rescuedGrams = 0, wasteGrams = 0;
  final dishes = <String, int>{},
      groceries = <String, int>{},
      variety = <String>{};
  _Report(List<_Activity> all, DateTime first, DateTime last) {
    final from = _dayKey(first), to = _dayKey(last);
    for (final a in all) {
      if (a.day.compareTo(from) < 0 || a.day.compareTo(to) > 0) continue;
      final d = a.details;
      if (a.kind == 'Gasto') spend += (d['cents'] as int);
      if (a.kind == 'Compra') {
        spend += (d['cents'] as num).round();
        for (final r in d['rows'] ?? []) {
          final name = r['name'] as String;
          groceries.update(name, (n) => n + 1, ifAbsent: () => 1);
        }
      }
      if (a.kind == 'Desperdicio') {
        wasteEvents++;
        final amount = RegExp(r'^([\d.,]+)\s*(kg|g)$')
            .firstMatch('${d['amount']}');
        if (amount != null)
          wasteGrams +=
              (_decimal(amount[1]!) ?? 0) * (amount[2] == 'kg' ? 1000 : 1);
      }
      if (a.kind == 'Diario' ||
          a.kind == 'Receta cocinada' ||
          a.kind == 'Comida') {
        for (final i in a.recipe?.ingredients ?? <Ingredient>[]) {
          variety.add(_normalize(i.name));
        }
      }
      final cooked = a.kind == 'Receta cocinada';
      if (!cooked && a.kind != 'Comida') continue;
      final diners = cooked
          ? (int.tryParse('${d['amount']}'.split(' ').first) ?? 1)
          : (d['n'] as int? ?? 1);
      if (diners > 1) shared++;
      if (cooked || d['mode'] == 'Cocinar en casa') {
        homeMeals++;
        dishes.update(a.title, (n) => n + 1, ifAbsent: () => 1);
        minutes += a.recipe?.minutes ?? 0;
      }
      for (final grams in (d['rescued'] as Map? ?? {}).values) {
        rescuedCount++;
        rescuedGrams += grams;
      }
      if (!cooked) spend += d['spent'] as int? ?? 0;
      if ((cooked && d['incomplete'] == false) ||
          (!cooked && (d['spent'] ?? 0) > 0)) {
        measuredMeals++;
        portions += cooked ? (d['portions'] as int? ?? diners) : diners;
        mealCost += (cooked ? d['cents'] : d['spent']) as int;
      }
    }
  }
  String top(Map<String, int> values) {
    final entries = values.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return entries.isEmpty
        ? 'Sin registros'
        : entries.take(3).map((e) => '${e.key} (${e.value})').join(', ');
  }

  Map<String, String> get metrics => {
    'Gasto fechado en alimentación': _euros(spend),
    'Coste medio por comida con coste conocido': measuredMeals == 0
        ? 'Sin datos'
        : _euros(mealCost / measuredMeals),
    'Coste medio por ración con coste conocido': portions == 0
        ? 'Sin datos'
        : _euros(mealCost / portions),
    'Alimentos en riesgo aprovechados': '${_number(rescuedGrams / 1000)} kg',
    'Desperdicio registrado':
        '$wasteEvents registros · ${_number(wasteGrams / 1000)} kg con peso conocido',
    'Comidas caseras': '$homeMeals',
    'Comidas compartidas': '$shared',
    'Recetas más cocinadas': top(dishes),
    'Productos más frecuentes en tickets': top(groceries),
    'Ingredientes distintos en recetas': '${variety.length}',
    'Tiempo de cocina estimado por receta': '$minutes min',
  };
  String get tip => wasteEvents > 0
      ? 'Revisa los productos con fecha próxima antes de preparar la próxima compra.'
      : measuredMeals == 0
      ? 'Registra precios para poder comparar el coste por ración.'
      : shared == 0
      ? 'Puedes invitar a tu hogar a la próxima comida del calendario.'
      : 'Consulta las sobras disponibles antes de planificar la próxima comida.';
}

class _ReportPage extends StatefulWidget {
  const _ReportPage(this.home);
  final HomePage home;
  @override
  State<_ReportPage> createState() => _ReportState();
}

class _ReportState extends State<_ReportPage> {
  bool monthly = true;
  int offset = 0;
  @override
  Widget build(BuildContext context) {
    final all = _householdActivity(widget.home),
        now = DateUtils.dateOnly(DateTime.now());
    DateTime start(int i) => monthly
        ? DateTime(now.year, now.month + i)
        : DateUtils.addDaysToDate(now, 1 - now.weekday + 7 * i);
    final first = start(offset),
        last = offset == 0
            ? now
            : DateUtils.addDaysToDate(start(offset + 1), -1);
    final prev = start(offset - 1);
    final equivalent = DateUtils.addDaysToDate(
      prev,
      DateTime.utc(
        last.year,
        last.month,
        last.day,
      ).difference(DateTime.utc(first.year, first.month, first.day)).inDays,
    );
    final previousEnd = equivalent.isBefore(first)
        ? equivalent
        : DateUtils.addDaysToDate(first, -1);
    final report = _Report(all, first, last),
        previous = _Report(all, prev, previousEnd);
    final j = widget.home.journal;
    final configuredMonthly = j.kitchenProfile['period'] == 'Mensual';
    final budget = configuredMonthly == monthly && offset == 0
        ? _decimal(j.kitchenProfile['amount'] ?? '')
        : null;
    final metrics = {
      'Periodo': '${_dayKey(first)} – ${_dayKey(last)}',
      ...report.metrics,
      'Gasto comparable anterior': _euros(previous.spend),
      'Diferencia': _euros(report.spend - previous.spend),
      if (budget != null)
        'Saldo sobre gasto fechado': _euros(budget * 100 - report.spend),
      'Sugerencia': report.tip,
    };
    final trend = [
      for (int i = offset - 5; i <= offset; i++)
        _Report(
          all,
          start(i),
          i == 0 ? now : DateUtils.addDaysToDate(start(i + 1), -1),
        ).spend,
    ];
    final peak = trend.fold(1, (a, b) => a > b ? a : b);
    String targetAt(int i) {
      final end = i == 0 ? now : DateUtils.addDaysToDate(start(i + 1), -1);
      final keys =
          j.budgetHistory.keys
              .where((k) => k.compareTo(_dayKey(end)) <= 0)
              .toList()
            ..sort();
      final snapshot = keys.isEmpty
          ? (i == 0 ? j.kitchenProfile : null)
          : j.budgetHistory[keys.last];
      if (snapshot == null || (snapshot['period'] == 'Mensual') != monthly)
        return '';
      final target = _decimal(snapshot['amount'] ?? '');
      return target == null ? '' : ' / ${_euros(target * 100)}';
    }

    return _SectionPage(
      maxWidth: 960,
      appBar: AppBar(title: const Text('Estadísticas e informes')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: false, label: Text('Semana')),
              ButtonSegment(value: true, label: Text('Mes')),
            ],
            selected: {monthly},
            onSelectionChanged: (v) => setState(() {
              monthly = v.first;
              offset = 0;
            }),
          ),
          ListTile(
            title: Text(metrics['Periodo']!),
            leading: IconButton(
              onPressed: () => setState(() => offset--),
              icon: const Icon(Icons.chevron_left),
            ),
            trailing: IconButton(
              onPressed: offset < 0 ? () => setState(() => offset++) : null,
              icon: const Icon(Icons.chevron_right),
            ),
          ),
          Text(
            'Evolución del gasto',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          for (final (i, value) in trend.indexed)
            ListTile(
              title: Text(_dayKey(start(offset - 5 + i))),
              subtitle: LinearProgressIndicator(value: value / peak),
              trailing: Text('${_euros(value)}${targetAt(offset - 5 + i)}'),
            ),
          for (final e in metrics.entries.skip(1))
            ListTile(title: Text(e.key), subtitle: Text(e.value)),
          TextButton(
            onPressed: () async {
              final text = const JsonEncoder.withIndent('  ').convert(metrics);
              if (kIsWeb) {
                downloadText(
                  text,
                  'informe-${_dayKey(first)}.json',
                  'application/json',
                );
              } else {
                await Clipboard.setData(ClipboardData(text: text));
                if (context.mounted)
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Informe copiado')),
                  );
              }
            },
            child: const Text('Exportar informe'),
          ),
        ],
      ),
    );
  }
}
