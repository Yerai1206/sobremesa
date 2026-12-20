part of 'main.dart';

enum EatingPlan {
  balanced('Mantenimiento', 'Valora la ración frente a tu objetivo diario.'),
  slowBulk(
    'Volumen lento',
    'Prioriza opciones con proteína y ajusta la energía según tu objetivo.',
  ),
  fastBulk(
    'Volumen agresivo',
    'Destaca opciones que aportan más energía. Tú eliges el objetivo diario.',
  ),
  definition(
    'Definición',
    'Destaca el aporte de proteína en relación con las calorías.',
  ),
  fatLoss(
    'Pérdida de grasa',
    'Destaca opciones con proteína o fibra que encajen en la energía restante.',
  );

  const EatingPlan(this.label, this.description);
  final String label, description;
}

int _planCalories(int base, EatingPlan plan, bool allowLoss) {
  final factor = switch (plan) {
    EatingPlan.balanced => 1.0,
    EatingPlan.slowBulk => 1.05,
    EatingPlan.fastBulk => 1.10,
    EatingPlan.definition => allowLoss ? 0.95 : 1.0,
    EatingPlan.fatLoss => allowLoss ? 0.90 : 1.0,
  };
  return (base * factor).round();
}

class _MacroTargets extends StatelessWidget {
  const _MacroTargets(this.target);
  final int target;
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Objetivos de macros diarios',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 12,
            runSpacing: 8,
            children: [
              for (final m in [
                ('Proteína', .20, 4),
                ('Hidratos', .50, 4),
                ('Grasas', .30, 9),
              ])
                Chip(
                  label: Text('${m.$1} · ${(target * m.$2 / m.$3).round()} g'),
                ),
            ],
          ),
          const Text(
            'Reparto orientativo de tu objetivo energético: 20 % proteína, 50 % hidratos y 30 % grasas.',
          ),
        ],
      ),
    ),
  );
}

class FoodNutrition {
  const FoodNutrition(
    this.kcal,
    this.protein,
    this.fiber,
    this.sugar,
    this.saturated,
    this.salt,
  );
  final double kcal, protein, fiber, sugar, saturated, salt;

  List<double> toJson() => [kcal, protein, fiber, sugar, saturated, salt];

  factory FoodNutrition.fromJson(List<dynamic> raw) {
    final a = raw.cast<num>().map((value) => value.toDouble()).toList();
    if (a.length != 6 || a.any((value) => !value.isFinite || value < 0)) {
      throw const FormatException('Información nutricional no válida');
    }
    return FoodNutrition(a[0], a[1], a[2], a[3], a[4], a[5]);
  }

  String get grade {
    int points(double value, List<double> boundaries) =>
        boundaries.where((threshold) => value > threshold).length;
    final negatives =
        points(kcal * 4.184, [
          335,
          670,
          1005,
          1340,
          1675,
          2010,
          2345,
          2680,
          3015,
          3350,
        ]) +
        points(sugar, [4.5, 9, 13.5, 18, 22.5, 27, 31, 36, 40, 45]) +
        points(saturated, [1, 2, 3, 4, 5, 6, 7, 8, 9, 10]) +
        points(salt, [
          .225,
          .45,
          .675,
          .9,
          1.125,
          1.35,
          1.575,
          1.8,
          2.025,
          2.25,
        ]);
    final positives =
        points(fiber, [.9, 1.9, 2.8, 3.7, 4.7]) +
        (negatives >= 11 ? 0 : points(protein, [1.6, 3.2, 4.8, 6.4, 8]));
    return switch (negatives - positives) {
      <= -3 => 'A+',
      <= 0 => 'A',
      <= 4 => 'B',
      <= 9 => 'C',
      _ => 'D',
    };
  }
}

String _planFit(
  EatingPlan plan,
  FoodNutrition food, {
  required double portion,
  required double? remaining,
}) {
  final kcal = food.kcal * portion / 100;
  if (remaining != null && kcal > remaining && kcal > 0) {
    return 'Ajusta la porción: supera las kcal que te quedan.';
  }
  final proteinDensity = food.kcal <= 0 ? 0.0 : food.protein / food.kcal * 100;
  return switch (plan) {
    EatingPlan.balanced =>
      remaining == null
          ? 'Valora esta porción dentro de la comida.'
          : 'La porción cabe en tu objetivo de hoy.',
    EatingPlan.slowBulk =>
      proteinDensity >= 5
          ? 'Aporta proteína para tu plan de volumen lento.'
          : 'Puede encajar. Acompáñalo de una fuente de proteína si te falta.',
    EatingPlan.fastBulk =>
      kcal >= 150 ? 'Esta porción aporta energía para tu objetivo de volumen.' : 'Esta porción aporta poca energía. Puedes combinarla con otros alimentos.',
    EatingPlan.definition =>
      proteinDensity >= 5
          ? 'Buena relación de proteína por caloría para tu plan.'
          : 'Aporta poca proteína por caloría. Valora con qué lo acompañas.',
    EatingPlan.fatLoss =>
      proteinDensity >= 5 || food.fiber * portion / 100 >= 3
          ? 'Aporta proteína o fibra para este tamaño de porción.'
          : 'Revisa la porción y combínala con alimentos ricos en proteína o fibra.',
  };
}

class _PlanPicker extends StatelessWidget {
  const _PlanPicker(this.journal);
  final FoodJournal journal;

  @override
  Widget build(BuildContext context) => Card(
    color: _colors(context).primaryContainer,
    child: Padding(
      padding: const EdgeInsets.all(15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Plan de alimentación',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          DropdownButtonFormField<EatingPlan>(
            menuMaxHeight: 360,
            borderRadius: const BorderRadius.all(Radius.circular(16)),
            initialValue: journal.eatingPlan,
            isExpanded: true,
            items: [
              for (final plan in EatingPlan.values)
                DropdownMenuItem(value: plan, child: Text(plan.label)),
            ],
            onChanged: (value) {
              if (value != null) {
                _saveFoodData(context, () => journal.setEatingPlan(value));
              }
            },
          ),
          const SizedBox(height: 8),
          Text(journal.eatingPlan.description),
          const SizedBox(height: 6),
          const Text(
            'Puedes ajustar tu objetivo diario de calorías. El plan orienta cómo valorar una porción.',
          ),
        ],
      ),
    ),
  );
}

class _FoodNutritionTag extends StatelessWidget {
  const _FoodNutritionTag(
    this.name,
    this.journal, {
    this.liquid = false,
    this.store = '',
    this.variant = '',
    this.productId,
    this.productUnit,
  });
  final String name;
  final FoodJournal journal;
  final String store, variant;
  final String? productId, productUnit;
  final bool liquid;

  @override
  Widget build(BuildContext context) {
    final nutrition = journal.nutritionFor(
      _purchaseKey(name, store, variant),
      liquid: liquid,
    );
    return TextButton(
      onPressed: () => showDialog<void>(
        context: context,
        builder: (_) => _FoodReviewDialog(
          name,
          journal,
          liquid: liquid,
          initialStore: store,
          variant: variant,
          productId: productId,
          productUnit: productUnit,
        ),
      ),
      style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
      child: Text(
        nutrition == null ? 'Valorar alimento' : 'Nutrición ${nutrition.grade}',
      ),
    );
  }
}

class _FoodReviewDialog extends StatefulWidget {
  final String initialStore, variant;
  final String? productId, productUnit;
  const _FoodReviewDialog(
    this.name,
    this.journal, {
    required this.liquid,
    required this.initialStore,
    required this.variant,
    this.productId,
    this.productUnit,
  });
  final String name;
  final FoodJournal journal;
  final bool liquid;

  @override
  State<_FoodReviewDialog> createState() => _FoodReviewDialogState();
}

class _FoodReviewDialogState extends State<_FoodReviewDialog> {
  final _form = GlobalKey<FormState>();
  final _portion = TextEditingController(text: '100');
  late final _values = List.generate(
    6,
    (i) => TextEditingController(
      text: widget.journal
          .nutritionFor(keyName, liquid: widget.liquid)
          ?.toJson()[i]
          .toString(),
    ),
  );
  late String _store = widget.initialStore;
  String get keyName => _purchaseKey(
    widget.name,
    _store,
    _store == widget.initialStore ? widget.variant : '',
  );
  void changeStore(String store) {
    setState(() {
      _store = store;
      final food = widget.journal.nutritionFor(keyName, liquid: widget.liquid);
      for (var i = 0; i < _values.length; i++) {
        _values[i].text = food?.toJson()[i].toString() ?? '';
      }
      _edit = false;
    });
  }

  bool _edit = false;
  bool _saving = false;

  @override
  void dispose() {
    for (final value in _values) {
      value.dispose();
    }
    _portion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final journal = widget.journal;
    final food = journal.nutritionFor(keyName, liquid: widget.liquid);
    final unit = widget.liquid ? 'ml' : 'g';
    final pieces =
        widget.productUnit == 'ud' ||
        (widget.productUnit == null && _purchaseId(widget.name) == 'huevos');
    final portion = _decimal(_portion.text) ?? 0;
    final valid = portion.isFinite && portion > 0 && portion <= 10000;
    final remaining = journal.target == null
        ? null
        : journal.target! - journal.consumedOn(DateTime.now());
    final labels = [
      'Energía (kcal)',
      'Proteína (g)',
      'Fibra (g)',
      'Azúcares (g)',
      'Grasa saturada (g)',
      'Sal (g)',
    ];
    return AlertDialog(
      title: Text(widget.name),
      scrollable: true,
      content: SizedBox(
        width: 455,
        child: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _StoreField(_store, _saving ? null : changeStore),
              if (_store.isNotEmpty &&
                  _store == widget.initialStore &&
                  widget.variant.isNotEmpty)
                Text(widget.variant),
              if (journal
                      .retailOffers['$_store/${widget.productId ?? _purchaseId(widget.name)}']
                  case final offer?
                  when offer.macros.length == 4 &&
                      (widget.variant.isEmpty ||
                          _store != widget.initialStore ||
                          _normalize(widget.variant) ==
                              _normalize(offer.label)))
                Text(
                  'Ficha de tienda · ${offer.label}\n${offer.macrosFor(pieces ? 1 : 0.1, pieces
                      ? 'ud'
                      : widget.liquid
                      ? 'L'
                      : 'kg')} · ${pieces ? 'por unidad' : 'por 100 $unit'}',
                ),
              const SizedBox(height: 12),
              if (food == null)
                const Text(
                  'Completa la etiqueta para calcular la nota y el encaje en tu plan.',
                )
              else ...[
                Text(
                  'Nota ${food.grade} · Perfil nutricional Sobremesa',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Text(
                  journal.hasNutritionLabel(keyName, liquid: widget.liquid)
                      ? 'Datos de la etiqueta que guardaste'
                      : 'Referencia genérica Ciqual · Anses',
                ),
                const SizedBox(height: 12),
                Text(
                  journal.eatingPlan.label,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                TextFormField(
                  controller: _portion,
                  decoration: InputDecoration(
                    labelText: 'Porción para valorar ($unit)',
                  ),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  onChanged: (_) => setState(() {}),
                ),
                if (valid) ...[
                  Text(
                    '${(food.kcal * portion / 100).round()} kcal · ${_number(food.protein * portion / 100)} g de proteína · ${_number(food.fiber * portion / 100)} g de fibra',
                  ),
                  Text(
                    _planFit(
                      journal.eatingPlan,
                      food,
                      portion: portion,
                      remaining: remaining,
                    ),
                  ),
                ],
              ],
              const SizedBox(height: 10),
              if (_edit || food == null) ...[
                Text('Valores por 100 $unit'),
                for (var i = 0; i < labels.length; i++)
                  TextFormField(
                    controller: _values[i],
                    decoration: InputDecoration(labelText: labels[i]),
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    validator: (value) =>
                        _validDecimal(value, min: 0, max: i == 0 ? 1000 : 100),
                  ),
              ] else
                TextButton(
                  onPressed: () => setState(() => _edit = true),
                  child: const Text('Editar datos de la etiqueta'),
                ),
              const SizedBox(height: 8),
              const Text(
                'A+ · A · B · C · D. La nota usa energía, proteína, fibra, azúcares, saturadas y sal.',
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cerrar'),
        ),
        if (_edit || food == null)
          FilledButton(
            onPressed: _saving
                ? null
                : () async {
                    if (!_form.currentState!.validate()) return;
                    setState(() => _saving = true);
                    final saved = await _saveFoodData(
                      context,
                      () => journal.setNutritionLabel(
                        keyName,
                        FoodNutrition.fromJson([
                          for (final v in _values) _decimal(v.text)!,
                        ]),
                        liquid: widget.liquid,
                      ),
                    );
                    if (!mounted) return;
                    setState(() {
                      _saving = false;
                      if (saved) _edit = false;
                    });
                  },
            child: const Text('Guardar etiqueta'),
          ),
      ],
    );
  }
}
