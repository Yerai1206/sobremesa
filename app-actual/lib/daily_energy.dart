part of 'main.dart';

class DailyEnergyPage extends StatelessWidget {
  const DailyEnergyPage({super.key, required this.journal});
  final FoodJournal journal;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: journal,
    builder: (context, _) {
      final today = DateTime.now();
      final consumed = journal.consumedOn(today);
      final target = journal.target;
      final difference = target == null ? null : target - consumed;
      return _SectionPage(
        maxWidth: 896,
        appBar: AppBar(title: const Text('Mis objetivos')),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1400),
            child: ListView(
              padding: const EdgeInsets.all(24),
              children: [
                Container(padding: const EdgeInsets.all(24), decoration: BoxDecoration(color: _forest, borderRadius: BorderRadius.circular(24)), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Tu equilibrio diario', style: Theme.of(context).textTheme.headlineMedium?.copyWith(color: Colors.white, fontWeight: FontWeight.w800)),
                const SizedBox(height: 12),
                Text(
                  '${consumed.round()} kcal consumidas',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(color: Colors.white),
                ),
                if (target != null) ...[
                  Text('Objetivo diario · $target kcal', style: const TextStyle(color: Colors.white)),
                  const SizedBox(height: 12),
                  LinearProgressIndicator(
                    color: _paper, backgroundColor: const Color(0xFF597366),
                    value: (consumed / target).clamp(0.0, 1.0),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    difference! >= 0
                        ? '${difference.round()} kcal hasta tu objetivo'
                        : '${(-difference).round()} kcal por encima de tu objetivo', style: const TextStyle(color: Colors.white),
                  ),
                ],
                ])),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  children: [
                    OutlinedButton(
                      onPressed: () => _editTarget(context, journal),
                      child: Text(
                        target == null ? 'Fijar objetivo' : 'Cambiar objetivo',
                      ),
                    ),
                    OutlinedButton(
                      onPressed: () async {
                        final estimate = await Navigator.of(context).push<int>(
                          MaterialPageRoute(
                            builder: (_) => const _EnergyEstimatePage(),
                          ),
                        );
                        if (context.mounted && estimate != null) {
                          await _editTarget(
                            context,
                            journal,
                            suggested: estimate,
                          );
                        }
                      },
                      child: const Text('Estimar mantenimiento'),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Align(alignment: Alignment.centerLeft, child: FilledButton.icon(
                  onPressed: () => _openGoalQuiz(context, journal),
                  icon: const Icon(Icons.explore_outlined),
                  label: const Text('Descubrir mi objetivo'),
                )),
                _PlanPicker(journal),
                if (target != null && !journal.profiles.containsKey('self')) _MacroTargets(target),
                const SizedBox(height: 24),
                Text(
                  'Comidas registradas',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                if (journal.entriesOn(today).isEmpty)
                  const Text('Aún no has registrado comidas hoy.'),
                for (final entry in journal.entriesOn(today))
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(entry.name),
                    subtitle: Text('${entry.kcal.round()} kcal'),
                    trailing: IconButton(
                      tooltip: 'Quitar del registro',
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () => _saveFoodData(
                        context,
                        () => journal.removeIntake(entry),
                      ),
                    ),
                  ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: FilledButton.icon(
                    onPressed: () => _recordManual(context, journal),
                    icon: const Icon(Icons.add),
                    label: const Text('Añadir calorías manualmente'),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

Future<String?> _foodInput(
  BuildContext context, {
  required String title,
  required String label,
  required String initial,
  required String? Function(String?) validator,
  TextInputType? keyboard,
  String button = 'Guardar',
}) => showDialog<String>(
  context: context,
  builder: (context) {
    final form = GlobalKey<FormState>();
    var value = initial;
    return AlertDialog(
      title: Text(title),
      content: Form(
        key: form,
        child: TextFormField(
          autofocus: true,
          initialValue: initial,
          keyboardType: keyboard,
          decoration: InputDecoration(labelText: label),
          validator: validator,
          onChanged: (text) => value = text,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () {
            if (form.currentState!.validate()) {
              Navigator.pop(context, value.trim());
            }
          },
          child: Text(button),
        ),
      ],
    );
  },
);

Future<void> _editTarget(
  BuildContext context,
  FoodJournal journal, {
  int? suggested,
}) async {
  final target = await _foodInput(
    context,
    title: suggested == null
        ? 'Objetivo diario'
        : 'Estimación de mantenimiento',
    label: 'Objetivo (kcal/día)',
    initial: (suggested ?? journal.target)?.toString() ?? '',
    validator: (value) => _validWhole(value, 1, 20000),
    keyboard: TextInputType.number,
  );
  if (target == null || !context.mounted) return;
  await _saveFoodData(context, () => journal.setTarget(int.parse(target)));
}

Future<void> _recordRecipe(
  BuildContext context,
  FoodJournal journal,
  Recipe recipe, {
  String? planId,
}) async {
  final servings = await _foodInput(
    context,
    title: 'Registrar comida consumida',
    label: 'Raciones consumidas',
    initial: '1',
    validator: (value) => _validDecimal(value, min: 0.01, max: 999),
    keyboard: const TextInputType.numberWithOptions(decimal: true),
    button: 'Registrar hoy',
  );
  if (servings == null || !context.mounted) return;
  final count = _decimal(servings)!;
  final saved = await _saveFoodData(
    context,
    () => journal.addIntake(
      Intake(
        '${recipe.name} · ${_number(count)} raciones',
        recipe.kcalPerServing * count,
        _dayKey(DateTime.now()),
        planId: planId,
      ),
    ),
  );
  if (saved && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(journal.counting?'Comida registrada en las calorías de hoy':'Comida registrada')),
    );
  }
}

Future<void> _recordManual(BuildContext context, FoodJournal journal) async {
  final form = GlobalKey<FormState>();
  String? name;
  double? kcal;
  final entry = await showDialog<Intake>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Añadir calorías'),
      content: Form(
        key: form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              autofocus: true,
              decoration: const InputDecoration(labelText: 'Comida'),
              validator: _requiredText,
              onSaved: (value) => name = value!.trim(),
            ),
            TextFormField(
              decoration: const InputDecoration(labelText: 'Calorías (kcal)'),
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              validator: (value) => _validDecimal(value, min: 0, max: 20000),
              onSaved: (value) => kcal = _decimal(value!),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () {
            if (!form.currentState!.validate()) return;
            form.currentState!.save();
            Navigator.pop(
              context,
              Intake(name!, kcal!, _dayKey(DateTime.now())),
            );
          },
          child: const Text('Registrar hoy'),
        ),
      ],
    ),
  );
  if (entry != null && context.mounted) {
    await _saveFoodData(context, () => journal.addIntake(entry));
  }
}

final _activity = {
  1.4: 'Paso casi todo el día sentado',
  1.6: 'Camino y me muevo a diario',
  1.8: 'Paso muchas horas en movimiento',
  2.0: 'Trabajo o entreno con gran esfuerzo',
};

class _EnergyEstimatePage extends StatefulWidget {
  const _EnergyEstimatePage({this.onLoss});
  final ValueChanged<bool>? onLoss;

  @override
  State<_EnergyEstimatePage> createState() => _EnergyEstimatePageState();
}

class _EnergyEstimatePageState extends State<_EnergyEstimatePage> {
  final _form = GlobalKey<FormState>();
  late int _age;
  late double _height, _weight;
  int? _coefficient;
  double _factor = 1.6;

  void _estimate() {
    if (!_form.currentState!.validate()) return;
    _form.currentState!.save();
    // Mifflin–St Jeor, PMID 2305711. The activity factor is approximate.
    final resting = 10 * _weight + 6.25 * _height - 5 * _age + _coefficient!;
    final estimate = (resting * _factor).round();
    if (estimate <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Revisa los datos para obtener una estimación válida.'),
        ),
      );
      return;
    }
    widget.onLoss?.call(
      _weight / ((_height / 100) * (_height / 100)) >= 20 && estimate >= 1800,
    );
    Navigator.pop(context, estimate);
  }

  @override
  Widget build(BuildContext context) => _SectionPage(
    maxWidth: 560,
    appBar: AppBar(title: const Text('Estimar calorías diarias')),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: Form(
          key: _form,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Estimación de mantenimiento para adultos de 19 a 78 años. Durante el embarazo o la lactancia, usa un objetivo indicado por un profesional. Solo se guarda el objetivo que confirmes.',
                ),
                TextFormField(
                  decoration: const InputDecoration(labelText: 'Edad (años)'),
                  keyboardType: TextInputType.number,
                  validator: (value) => _validWhole(value, 19, 78),
                  onSaved: (value) => _age = int.parse(value!.trim()),
                ),
                TextFormField(
                  decoration: const InputDecoration(labelText: 'Altura (cm)'),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  validator: (value) =>
                      _validDecimal(value, min: 100, max: 250),
                  onSaved: (value) => _height = _decimal(value!)!,
                ),
                TextFormField(
                  decoration: const InputDecoration(labelText: 'Peso (kg)'),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  validator: (value) => _validDecimal(value, min: 25, max: 350),
                  onSaved: (value) => _weight = _decimal(value!)!,
                ),
                DropdownButtonFormField<int>(
                  menuMaxHeight: 360,
                  borderRadius: const BorderRadius.all(Radius.circular(16)),
                  decoration: const InputDecoration(
                    labelText: 'Sexo de referencia para la estimación',
                  ),
                  items: const [
                    DropdownMenuItem(value: 5, child: Text('Masculino')),
                    DropdownMenuItem(value: -161, child: Text('Femenino')),
                  ],
                  onChanged: (value) => _coefficient = value,
                  validator: (value) =>
                      value == null ? 'Selecciona una opción' : null,
                ),
                DropdownButtonFormField<double>(
                  menuMaxHeight: 360,
                  borderRadius: const BorderRadius.all(Radius.circular(16)),
                  initialValue: _factor,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Actividad habitual',
                  ),
                  items: [
                    for (final activity in _activity.entries)
                      DropdownMenuItem(
                        value: activity.key,
                        child: Text(activity.value),
                      ),
                  ],
                  onChanged: (value) => _factor = value!,
                ),
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: _estimate,
                  child: const Text('Calcular'),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
