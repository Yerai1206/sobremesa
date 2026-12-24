part of 'main.dart';

Future<void> _openGoalQuiz(BuildContext context, FoodJournal journal) =>
    Navigator.of(context)
        .push<void>(MaterialPageRoute(builder: (_) => _GoalQuiz(journal)));

class _GoalQuiz extends StatefulWidget {
  const _GoalQuiz(this.journal);
  final FoodJournal journal;
  @override
  State<_GoalQuiz> createState() => _GoalQuizState();
}

class _GoalQuizState extends State<_GoalQuiz> {
  String? obstacle, routine;
  final answers = <String, String>{};
  static const questions = {
    '¿Qué comida te cuesta organizar?': ['Desayuno', 'Comida', 'Cena'],
    '¿Cuánto tiempo tienes para prepararla?': [
      '15 minutos',
      '30 minutos',
      'Una hora',
    ],
    '¿Para quién cocinas habitualmente?': [
      'Para mí',
      'Para dos',
      'Para toda la familia',
    ],
    '¿Cómo prefieres revisar tu progreso?': [
      'Revisar mis comidas',
      'Revisar mi energía diaria',
      'Revisar mi planificación',
    ],
  };
  String get action => [
    if (answers.containsKey(questions.keys.first))
      'Empieza por preparar tu ${answers[questions.keys.first]!.toLowerCase()}.',
    if (answers.containsKey(questions.keys.elementAt(1)))
      'Reserva ${answers[questions.keys.elementAt(1)]!.toLowerCase()} para cocinar.',
    if (answers.containsKey(questions.keys.elementAt(2)))
      switch (answers[questions.keys.elementAt(2)]) {
        'Para mí' => 'Separa una ración antes de guardar las sobras.',
        'Para dos' => 'Planifica dos raciones de la misma receta.',
        _ => 'Elige una receta familiar y ajusta las raciones al número de personas.',
      },
    if (answers.containsKey(questions.keys.last))
      'Tu revisión semanal: ${answers[questions.keys.last]!.toLowerCase()}.',
    if (obstacle == 'Tiempo para cocinar')
      'Reserva una comida rápida en el planificador.',
    if (obstacle == 'Organizar la compra') 'Elige una receta y revisa sus ingredientes en el almacén antes de comprar.',
    if (obstacle == 'Entender las raciones')
      'Consulta la porción de un alimento habitual y registra una comida.',
    if (routine == 'Horarios variables')
      'Escoge una comida que puedas mover según tu turno.',
    if (routine == 'Entreno con regularidad')
      'Planifica una comida para después de tu próxima sesión.',
    if (routine == 'Horarios regulares')
      'Elige un día y una hora para repetir este hábito.',
  ].join(' ');
  int step = 0;
  String? wish;
  EatingPlan? plan;
  bool saving = false;
  int? maintenance;
  late bool loss = widget.journal.allowLoss;
  late final selectedStores = widget.journal.stores.toSet();
  late String zone = widget.journal.area;
  int? get base => maintenance ?? widget.journal.baseEnergy;
  int? get goal =>
      base == null ? widget.journal.target : _planCalories(base!, plan!, loss);
  String? measure;
  bool get needsChoice =>
      wish == 'Ganar músculo' || wish == 'Reducir grasa corporal';
  final reasons = {
    EatingPlan.balanced: 'Para empezar, registra una comida habitual y mira qué aporta tu ración.',
    EatingPlan.slowBulk: 'Al elegir alimentos, fíjate en la proteína y en la energía que añades a tus comidas.',
    EatingPlan.fastBulk: 'Al comparar dos raciones, verás cuáles aportan más energía. Revisa cómo evoluciona tu peso y tu entrenamiento.',
    EatingPlan.definition: 'Al comparar alimentos, destacaremos la proteína que aporta cada ración en relación con sus calorías.',
    EatingPlan.fatLoss: 'Al comparar raciones, te mostraremos la fibra y la proteína para ayudarte a elegir comidas que te sacien.',
  };

  Widget option(String label, bool selected, VoidCallback select) => Padding(
    padding: const EdgeInsets.only(bottom: 9),
    child: Material(
      color: selected
          ? _colors(context).primaryContainer
          : _colors(context).surfaceContainerLow,
      shape: RoundedRectangleBorder(
        side: BorderSide(
          color: selected
              ? _colors(context).primary
              : _colors(context).outlineVariant,
        ),
        borderRadius: BorderRadius.circular(14),
      ),
      child: ListTile(
        onTap: select,
        title: Text(label),
        trailing: Icon(
          selected ? Icons.check_circle : Icons.radio_button_unchecked,
          color: _colors(context).primary,
        ),
      ),
    ),
  );

  Future<void> next() async {
    if (step == 0 && !needsChoice) {
      setState(() {
        plan = EatingPlan.balanced;
        step = 2;
      });
    } else if (step == 2 && measure == 'estimate') {
      final value = await Navigator.push<int>(
        context,
        MaterialPageRoute(
          builder: (_) => _EnergyEstimatePage(onLoss: (v) => loss = v),
        ),
      );
      if (mounted && value != null) {
        setState(() {
          maintenance = value;
          step = 3;
        });
      }
    } else if (step < 3) {
      setState(() => step++);
    } else {
      setState(() => saving = true);
      final ok = await _saveFoodData(
        context,
        () => widget.journal.applyGoal(
          plan!,
          goal,
          base: maintenance,
          loss: loss,
          selectedStores: selectedStores.toList(),
          zone: zone.trim(),
          firstStep: action,
        ),
      );
      if (!mounted) return;
      if (ok) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Tu plan está listo. Consulta una ración en el Almacén.',
            ),
          ),
        );
      } else {
        setState(() => saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final titles = [
      '¿Qué te gustaría cambiar?',
      wish == 'Ganar músculo'
          ? '¿Cómo prefieres ganar peso?'
          : '¿Qué quieres priorizar?',
      '¿Quieres conocer tu gasto diario?',
      'Tu punto de partida',
    ];
    final allowed = [
      wish != null,
      plan != null,
      measure != null,
      !saving,
    ][step];
    return _SectionPage(
      maxWidth: 960,
      appBar: AppBar(title: const Text('Mi objetivo')),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
          child: Row(
            spacing: 8,
            children: [
              Expanded(
                child: FilledButton(
                  onPressed: allowed ? next : null,
                  child: Text(step == 3 ? 'Guardar mi plan' : 'Continuar'),
                ),
              ),
              if (step > 0)
                TextButton(
                  onPressed: saving
                      ? null
                      : () => setState(() {
                          step = step == 2 && !needsChoice ? 0 : step - 1;
                        }),
                  child: const Text('Atrás'),
                ),
            ],
          ),
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1400),
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              Text(
                step == 3 ? 'Tu resumen' : 'Paso ${step + 1} de 4',
                style: TextStyle(
                  color: _colors(context).primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: LinearProgressIndicator(
                  value: (step + 1) / 4,
                  minHeight: 7,
                  color: _colors(context).primary,
                  backgroundColor: _colors(context).primaryContainer,
                ),
              ),
              const SizedBox(height: 24),
              Text(
                titles[step],
                style: Theme.of(context).textTheme.headlineMedium
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 18),
              if (step == 0)
                LayoutBuilder(
                  builder: (context, constraints) => Wrap(
                    spacing: 12,
                    runSpacing: 4,
                    children: [
                      for (final goal in [
                        'Comer mejor y mantener mi peso',
                        'Ganar músculo',
                        'Reducir grasa corporal',
                        'Todavía no lo tengo claro',
                      ])
                        SizedBox(
                          width: constraints.maxWidth >= 760
                              ? (constraints.maxWidth - 12) / 2
                              : constraints.maxWidth,
                          child: option(
                            goal,
                            wish == goal,
                            () => setState(() {
                              wish = goal;
                              plan = null;
                            }),
                          ),
                        ),
                    ],
                  ),
                ),
              if (step == 1)
                LayoutBuilder(
                  builder: (context, constraints) => Wrap(
                    spacing: 12,
                    children: [
                      for (final entry
                          in (wish == 'Ganar músculo'
                                  ? {
                                      EatingPlan.slowBulk:
                                          'Ganar peso poco a poco',
                                      EatingPlan.fastBulk: 'Priorizar una ganancia de peso más rápida',
                                    }
                                  : {
                                      EatingPlan.definition: 'Mantener músculo mientras entreno fuerza',
                                      EatingPlan.fatLoss: 'Sentirme saciado y reducir grasa poco a poco',
                                    })
                              .entries)
                        SizedBox(
                          width: constraints.maxWidth >= 760
                              ? (constraints.maxWidth - 12) / 2
                              : constraints.maxWidth,
                          child: option(
                            entry.value,
                            plan == entry.key,
                            () => setState(() => plan = entry.key),
                          ),
                        ),
                    ],
                  ),
                ),
              if (step == 2) ...[
                Card(
                  child: ExpansionTile(
                    initiallyExpanded: false,
                    title: const Text('Tu rutina en la cocina (opcional)'),
                    childrenPadding: const EdgeInsets.all(16),
                    children: [
                      for (final entry in questions.entries)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: DropdownButtonFormField<String>(
                            menuMaxHeight: 360,
                            borderRadius: const BorderRadius.all(
                              Radius.circular(16),
                            ),
                            initialValue: answers[entry.key],
                            isExpanded: true,
                            decoration: InputDecoration(labelText: entry.key),
                            items: [
                              for (final choice in entry.value)
                                DropdownMenuItem(
                                  value: choice,
                                  child: Text(choice),
                                ),
                            ],
                            onChanged: (v) =>
                                setState(() => answers[entry.key] = v!),
                          ),
                        ),
                    ],
                  ),
                ),
                for (final question in [
                  (
                    '¿Qué te cuesta más ahora?',
                    [
                      'Tiempo para cocinar',
                      'Organizar la compra',
                      'Entender las raciones',
                    ],
                  ),
                  (
                    '¿Cómo es tu semana?',
                    [
                      'Horarios regulares',
                      'Horarios variables',
                      'Entreno con regularidad',
                    ],
                  ),
                ])
                  DropdownButtonFormField<String>(
                    menuMaxHeight: 360,
                    borderRadius: const BorderRadius.all(Radius.circular(16)),
                    initialValue: question.$1.startsWith('¿Qué')
                        ? obstacle
                        : routine,
                    isExpanded: true,
                    decoration: InputDecoration(labelText: question.$1),
                    items: [
                      for (final value in question.$2)
                        DropdownMenuItem(value: value, child: Text(value)),
                    ],
                    onChanged: (v) => setState(() {
                      if (question.$1.startsWith('¿Qué')) {
                        obstacle = v;
                      } else {
                        routine = v;
                      }
                    }),
                  ),
                const SizedBox(height: 18),
              ],
              if (step == 2) ...[
                const Text(
                  'Podemos estimar cuánta energía utilizas en un día habitual. También puedes empezar solo con la orientación por alimentos.',
                ),
                const SizedBox(height: 14),
                option(
                  'Estimar con mi edad, altura, peso y actividad',
                  measure == 'estimate',
                  () => setState(() => measure = 'estimate'),
                ),
                option(
                  'Continuar sin calcular',
                  measure == 'skip',
                  () => setState(() {
                    measure = 'skip';
                    maintenance = null;
                  }),
                ),
              ],
              if (step == 3) ...[
                Text(
                  '¿Dónde haces la compra?',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final s in _retailStores.entries)
                      FilterChip(
                        label: Text(s.value),
                        selected: selectedStores.contains(s.key),
                        onSelected: (yes) => setState(() {
                          if (yes) {
                            selectedStores.add(s.key);
                          } else {
                            selectedStores.remove(s.key);
                          }
                        }),
                      ),
                  ],
                ),
                if (selectedStores.isNotEmpty) ...[
                  TextFormField(
                    initialValue: zone,
                    decoration: const InputDecoration(
                      labelText: 'Barrio, ciudad o código postal',
                    ),
                    onChanged: (v) => setState(() => zone = v),
                  ),
                  _StoreMaps(selectedStores.toList(), zone),
                ],
                const SizedBox(height: 16),
              ],
              if (step == 3) ...[
                Card(
                  color: _colors(context).primaryContainer,
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          plan!.label,
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                        const SizedBox(height: 10),
                        Text(reasons[plan]!),
                        if (action.isNotEmpty) Text(action),
                        if (base != null) ...[
                          const Divider(height: 30),
                          Text(
                            '≈ $goal kcal al día',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          Text(
                            'Mantenimiento estimado: $base kcal. Objetivo para ${plan!.label}: $goal kcal al día.',
                          ),
                        ],
                        if (goal != null) _MacroTargets(goal!),
                        if (base == null && widget.journal.target != null)
                          Text(
                            'Conservarás tu referencia de ${widget.journal.target} kcal.',
                          ),
                      ],
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }
}

class _StoreMaps extends StatelessWidget {
  const _StoreMaps(this.stores, this.area);
  final List<String> stores;
  final String area;
  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    children: [
      for (final id in stores)
        TextButton.icon(
          icon: const Icon(Icons.map_outlined),
          label: Text('Mapa · ${_retailStores[id]}'),
          onPressed: () => launchUrl(
            Uri.https('www.google.com', '/maps/search/', {
              'api': '1',
              'query':
                  '${_retailStores[id]?.split(' · ').first} supermercado ${area.trim()}',
            }),
            mode: LaunchMode.externalApplication,
          ),
        ),
    ],
  );
}
