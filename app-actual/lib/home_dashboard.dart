part of 'main.dart';

class _HomeDashboard extends StatefulWidget {
  const _HomeDashboard({required this.home, required this.board});
  final HomePage home;
  final Widget board;
  @override
  State<_HomeDashboard> createState() => _HomeDashboardState();
}

class _HomeDashboardState extends State<_HomeDashboard> {
  static const labels = {
    'meal': 'Próxima comida',
    'budget': 'Presupuesto restante',
    'diners': 'Comensales de hoy',
    'ideas': '¿Qué puedo cocinar?',
    'basket': 'Lista de compra',
    'expiry': 'Avisos de la nevera',
    'nutrition': 'Resumen nutricional',
    'board': 'Tablero de recetas',
  };
  HomePage get home => widget.home;
  ProfilePreferences get prefs => home.journal._preferences!;
  static const layoutKey = 'sobremesa.home.layout.v1';
  List<String> get layout => prefs.getStringList(layoutKey) ?? const [];
  List<String> get order => {
    ...layout.map((id) => id.replaceFirst('!', '')).where(labels.containsKey),
    ...labels.keys,
  }.toList();
  Set<String> get hidden => layout
      .where((id) => id.startsWith('!'))
      .map((id) => id.substring(1))
      .toSet();
  late final Timer clock;

  @override
  void initState() {
    super.initState();
    clock = Timer.periodic(const Duration(minutes: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    clock.cancel();
    super.dispose();
  }

  Future<void> save(Future<bool> Function() write) async {
    try {
      if (!await write()) throw StateError('storage');
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No se pudo guardar el cambio. Inténtalo de nuevo.'),
          ),
        );
    }
    if (mounted) setState(() {});
  }

  Future<void> customize() async {
    final ids = order;
    final off = hidden.toSet();
    final apply = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => StatefulBuilder(
        builder: (context, update) => FractionallySizedBox(
          heightFactor: .85,
          child: Column(
            children: [
              ListTile(
                title: const Text('Personalizar inicio'),
                trailing: TextButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: const Text('Guardar'),
                ),
              ),
              Expanded(
                child: ListView(
                  children: [
                    for (var i = 0; i < ids.length; i++)
                      ListTile(
                        leading: Checkbox(
                          semanticLabel: 'Mostrar ${labels[ids[i]]}',
                          value: !off.contains(ids[i]),
                          onChanged: (v) => update(() {
                            if (v == true) {
                              off.remove(ids[i]);
                            } else {
                              off.add(ids[i]);
                            }
                          }),
                        ),
                        title: Text(labels[ids[i]]!),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: 'Subir ${labels[ids[i]]}',
                              onPressed: i == 0
                                  ? null
                                  : () => update(
                                      () => ids.insert(i - 1, ids.removeAt(i)),
                                    ),
                              icon: const Icon(Icons.arrow_upward),
                            ),
                            IconButton(
                              tooltip: 'Bajar ${labels[ids[i]]}',
                              onPressed: i + 1 == ids.length
                                  ? null
                                  : () => update(
                                      () => ids.insert(i + 1, ids.removeAt(i)),
                                    ),
                              icon: const Icon(Icons.arrow_downward),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (apply == true && mounted)
      await save(
        () => prefs.setStringList(layoutKey, [
          for (final id in ids) off.contains(id) ? '!$id' : id,
        ]),
      );
  }

  double? _ingredientCost(Recipe recipe) => _recipeCost(home.journal, recipe);

  Future<void> editSpend(String key) async {
    var amount = _number((prefs.getInt(key) ?? 0) / 100);
    final form = GlobalKey<FormState>();
    final cents = await showDialog<int>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Gasto del periodo aparte de los tickets'),
        content: Form(
          key: form,
          child: TextFormField(
            initialValue: amount,
            autofocus: true,
            decoration: const InputDecoration(labelText: 'Importe gastado (€)'),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onChanged: (v) => amount = v,
            validator: (v) =>
                RegExp(r'^\d{1,8}([,.]\d{1,2})?$').hasMatch(v?.trim() ?? '')
                ? null
                : 'Introduce un importe válido.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              if (form.currentState!.validate())
                Navigator.pop(
                  context,
                  (_decimal(amount.trim())! * 100).round(),
                );
            },
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
    if (mounted && cents != null) await save(() => prefs.setInt(key, cents));
  }

  Future<void> attendance(List<String> names, String key) async {
    final attending = {...?prefs.getStringList(key)};
    final result = await showDialog<List<String>>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, update) => AlertDialog(
          title: const Text('¿Quién come en casa hoy?'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final name in names)
                  CheckboxListTile(
                    title: Text(name),
                    value: attending.contains(name),
                    onChanged: (v) => update(() {
                      if (v == true) {
                        attending.add(name);
                      } else {
                        attending.remove(name);
                      }
                    }),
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
              onPressed: () => Navigator.pop(context, attending.toList()),
              child: const Text('Guardar'),
            ),
          ],
        ),
      ),
    );
    if (mounted && result != null) {
      await save(() => prefs.setStringList(key, result));
      if (mounted) home.journal.refreshDay();
    }
  }

  Widget tile(
    IconData icon,
    String title,
    String detail,
    String action,
    VoidCallback tap,
  ) {
    final colors = _colors(context);
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: tap,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 8,
            children: [
              Row(
                spacing: 12,
                children: [
                  Icon(icon, color: colors.secondary, size: 22),
                  Expanded(
                    child: Text(
                      title,
                      style: Theme.of(context).textTheme.titleMedium,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              Row(
                spacing: 12,
                children: [
                  Expanded(
                    child: Text(
                      detail,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: _HomeStyle.numbers.copyWith(
                        color: colors.onSurfaceVariant,
                        height: 1.4,
                      ),
                    ),
                  ),
                  Text(
                    action,
                    style: TextStyle(
                      color: colors.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget controls(double width) {
    final colors = _colors(context);
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final roomy = width >= 760 * scale;
    final style = TextButton.styleFrom(
      shape: _HomeStyle.control,
      foregroundColor: colors.onSurfaceVariant,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    );
    final setup = OutlinedButton(
      style: style,
      onPressed: home.onPersonalize,
      child: const Text('Configurar menú'),
    );
    final intro = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Personalizar mi mesa',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        Text(
          'Prepara tu primer menú con tus gustos y horarios.',
          style: TextStyle(color: colors.onSurfaceVariant),
        ),
      ],
    );
    final actions = [
      OutlinedButton.icon(
        style: style,
        onPressed: home.onCompare,
        icon: const _TableIcon('super'),
        label: const Text('Comparar supermercados'),
      ),
      if (home.journal.counting)
        TextButton.icon(
          style: style,
          onPressed: home.onQuiz,
          icon: const Icon(Icons.tune, size: 18),
          label: Text(
            home.target == null
                ? 'Descubrir mi objetivo'
                : 'Revisar mi objetivo',
          ),
        ),
      TextButton.icon(
        style: style,
        onPressed: customize,
        icon: const Icon(Icons.dashboard_customize_outlined, size: 18),
        label: const Text('Personalizar inicio'),
      ),
    ];
    final shortcuts = <(String, VoidCallback)>[
      (
        'Mi actividad',
        () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => _ActivityPage(home)),
        ),
      ),
      (
        'Modos de cocina',
        () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => _CookingModes(home, _ingredientCost),
          ),
        ),
      ),
      for (final (index, label) in [
        'Comer ahora',
        'Nuestro hogar',
        'Comidas familiares',
        'Modo sobremesa',
      ].indexed)
        (
          label,
          () async {
            await Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => _TablePage(home, index, _ingredientCost),
              ),
            );
            if (mounted) setState(() {});
          },
        ),
    ];
    final columns = width >= 960 * scale
        ? 6
        : width >= 480 * scale
        ? 3
        : 2;
    return Column(
      spacing: 12,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (home.onPersonalize != null)
          Card(
            margin: EdgeInsets.zero,
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: home.onPersonalize,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  spacing: 16,
                  children: [
                    if (width >= 480)
                      IconTheme(
                        data: IconThemeData(color: colors.secondary),
                        child: const _TableIcon('menu'),
                      ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 12,
                        children: [intro, if (!roomy) setup],
                      ),
                    ),
                    if (roomy) setup,
                  ],
                ),
              ),
            ),
          ),
        if (roomy)
          Row(
            spacing: 8,
            children: [
              Expanded(
                child: Row(
                  spacing: 8,
                  children: [
                    for (final action in actions.take(actions.length - 1))
                      Flexible(child: action),
                  ],
                ),
              ),
              actions.last,
            ],
          )
        else if (width < 480)
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 4,
            children: [
              actions.first,
              Row(
                children: [
                  for (final action in actions.skip(1)) Expanded(child: action),
                ],
              ),
            ],
          )
        else
          Wrap(
            spacing: 8,
            runSpacing: 4,
            alignment: WrapAlignment.spaceBetween,
            children: actions,
          ),
        for (var i = 0; i < shortcuts.length; i += columns)
          IntrinsicHeight(
            child: Row(
              spacing: 8,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (label, open) in shortcuts.skip(i).take(columns))
                  Expanded(
                    flex: 12 ~/ columns,
                    child: TextButton(
                      style: TextButton.styleFrom(
                        foregroundColor: colors.onSurfaceVariant,
                        backgroundColor: colors.surfaceContainerLow,
                        side: BorderSide(color: colors.outlineVariant),
                        shape: _HomeStyle.control,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 8,
                        ),
                      ),
                      onPressed: open,
                      child: Text(label, textAlign: TextAlign.center),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final future =
        home.meals
            .where((m) => m.start != null && !m.start!.isBefore(now))
            .toList()
          ..sort((a, b) => a.start!.compareTo(b.start!));
    final meal = future.firstOrNull;
    final recipe = meal == null
        ? home.suggested
        : home.journal.recipes.where((r) => r.id == meal.recipeId).firstOrNull;
    final urgent =
        home.stock.where((i) => (i.daysToReview ?? 999) <= 3).toList()
          ..sort((a, b) => a.daysToReview!.compareTo(b.daysToReview!));
    final item = urgent.firstOrNull;
    final days = item?.daysToReview;
    final when = days == null
        ? ''
        : days < 0
        ? 'hace ${-days} día(s)'
        : days == 0
        ? 'hoy'
        : days == 1
        ? 'mañana'
        : 'en $days días';
    final profile = home.journal.kitchenProfile;
    final monthly = profile['period'] == 'Mensual';
    final budget = _decimal(profile['amount'] ?? '');
    final period = monthly
        ? DateTime(now.year, now.month)
        : DateTime(now.year, now.month, now.day - now.weekday + 1);
    final spendKey =
        'sobremesa.home.spent.${monthly ? "month" : "week"}.${_dayKey(period)}';
    final spent =
        (prefs.getInt(spendKey) ?? 0) + _receiptSpend(prefs, period, now);
    final names = {
      home.displayName,
      ...home.journal.members,
    }.where((n) => n.trim().isNotEmpty).toList();
    final attendanceKey = 'sobremesa.home.attendance.${_dayKey(now)}';
    final confirmed = names
        .where((n) => prefs.getStringList(attendanceKey)?.contains(n) ?? false)
        .toList();
    final basket = home.journal.retailBasket.length;
    final cost = recipe == null ? null : _ingredientCost(recipe);
    final cards = <String, Widget>{
      'meal': _MealFeature(
        meal == null
            ? 'Para cocinar hoy'
            : 'Próxima comida · ${_eventDate(meal.start!)}',
        meal?.title ?? recipe?.name ?? 'Planifica tu próxima comida',
        recipe,
        cost,
        recipe == null ? () => home.selectPage(3) : () => home.onChef(recipe),
      ),
      'budget': tile(
        Icons.account_balance_wallet_outlined,
        'Presupuesto restante',
        budget == null
            ? 'Sin presupuesto definido'
            : '${_euros((budget * 100).round() - spent)} de ${_euros(budget * 100)} · ${monthly ? "mes" : "semana"}',
        budget == null ? 'Configurar' : 'Revisar',
        home.onBudget ??
            (budget == null ? home.editProfile : () => editSpend(spendKey)),
      ),
      'diners': tile(
        Icons.people_outline,
        'Comensales de hoy',
        '${confirmed.length} de ${names.length} · ${confirmed.isEmpty ? "Pendiente de confirmar" : confirmed.join(", ")}',
        'Confirmar',
        () => attendance(names, attendanceKey),
      ),
      if (item != null)
        'expiry': tile(
          Icons.notification_important_outlined,
          '¡Que no se desperdicie!',
          '${item.name} · ${item.expiry == null ? "Revisión" : "Caducidad"} $when',
          'Revisar',
          () => home.selectPage(1),
        ),
      'ideas': tile(
        Icons.restaurant_menu,
        '¿Qué puedo cocinar?',
        home.suggested?.name ?? 'Explora recetas para tu mesa',
        'Ver recetas',
        () => home.selectPage(2),
      ),
      'basket': tile(
        Icons.shopping_basket_outlined,
        'Lista de compra',
        basket == 0
            ? 'Tu cesta está vacía'
            : '$basket ${basket == 1 ? "producto pendiente" : "productos pendientes"}',
        'Ver lista',
        () => home.selectPage(6),
      ),
      if (home.journal.counting)
        'nutrition': tile(
          Icons.pie_chart_outline,
          'Calorías de hoy',
          '${home.consumed.round()} kcal hoy${home.target == null ? "" : " · Objetivo ${home.target} kcal"}',
          'Ver detalle',
          home.onDaily,
        ),
      'board': widget.board,
    };
    final ids = order
        .where((id) => !hidden.contains(id) && cards.containsKey(id))
        .toList();
    return ListView(
      padding: const EdgeInsets.only(top: 8, bottom: 40),
      children: [
        _HomeFrame(
          child: LayoutBuilder(
            builder: (context, box) {
              final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
              bool full(String id) =>
                  box.maxWidth < 680 * scale || id == 'meal' || id == 'board';
              final rows = <Widget>[];
              for (var i = 0; i < ids.length; i++) {
                final id = ids[i];
                if (full(id) || i + 1 == ids.length || full(ids[i + 1])) {
                  rows.add(cards[id]!);
                } else {
                  rows.add(
                    SizedBox(
                      height: box.maxWidth >= 960 * scale
                          ? 48 + 72 * scale
                          : 48 + 96 * scale,
                      child: Row(
                        spacing: _HomeStyle.gap,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(flex: 6, child: cards[id]!),
                          Expanded(flex: 6, child: cards[ids[++i]]!),
                        ],
                      ),
                    ),
                  );
                }
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _KitchenHeading(home.displayName, now),
                  controls(box.maxWidth),
                  const SizedBox(height: 16),
                  Column(
                    spacing: _HomeStyle.gap,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: rows,
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

class _HomeStyle {
  static const desktop = 1040.0;
  static const gap = 16.0;
  static const control = RoundedRectangleBorder(
    borderRadius: BorderRadius.all(Radius.circular(12)),
  );
  static const numbers = TextStyle(
    fontFeatures: [FontFeature.tabularFigures()],
  );
}

class _HomeFrame extends StatelessWidget {
  const _HomeFrame({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: EdgeInsets.symmetric(
        horizontal: MediaQuery.sizeOf(context).width < 680 ? 16 : 24,
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1120),
        child: child,
      ),
    ),
  );
}

class _MealFeature extends StatelessWidget {
  const _MealFeature(this.label, this.title, this.recipe, this.cost, this.open);
  final String label, title;
  final Recipe? recipe;
  final double? cost;
  final VoidCallback open;

  Widget summary(Recipe dish) => Container(
    decoration: BoxDecoration(
      color: _paper.withValues(alpha: .09),
      borderRadius: _HomeStyle.control.borderRadius,
    ),
    padding: const EdgeInsets.all(20),
    child: DefaultTextStyle(
      style: _HomeStyle.numbers.copyWith(
        color: _paper,
        fontSize: 15,
        height: 1.35,
        fontFamily: 'Sobremesa Sans',
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 8,
        children: [
          Text(
            dish.ingredients.isEmpty ? 'Preparación' : 'Ingredientes clave',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          const Divider(height: 8, color: Colors.white24),
          if (dish.ingredients.isEmpty)
            Text(
              dish.steps.trim().isEmpty ? dish.kind.label : dish.steps,
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
            ),
          for (final ingredient in dish.ingredients.take(4))
            Row(
              spacing: 12,
              children: [
                Expanded(
                  child: Text(
                    ingredient.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Text('${_number(ingredient.grams)} g'),
              ],
            ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final dish = recipe;
    final photo = dish == null ? null : _dishPhoto(dish.id);
    Widget meta(IconData icon, String value) => Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 8,
      children: [
        Icon(icon, color: _paper, size: 18),
        Flexible(
          child: Text(value, style: _HomeStyle.numbers.copyWith(color: _paper)),
        ),
      ],
    );
    final description = Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: Color(0xFFDCECD6),
            fontWeight: FontWeight.w600,
            letterSpacing: .5,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          title,
          style: Theme.of(context).textTheme.headlineMedium
              ?.copyWith(color: _paper),
        ),
        if (dish != null) ...[
          const SizedBox(height: 16),
          Wrap(
            spacing: 20,
            runSpacing: 8,
            children: [
              if (dish.minutes != null)
                meta(Icons.schedule, '${dish.minutes} min'),
              meta(
                Icons.people_outline,
                '${dish.servings} ${dish.servings == 1 ? "ración" : "raciones"}',
              ),
              if (cost != null)
                meta(Icons.payments_outlined, '${_euros(cost!)} aprox.'),
            ],
          ),
        ],
        const SizedBox(height: 24),
        FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: _paper,
            foregroundColor: _forest,
            shape: _HomeStyle.control,
          ),
          onPressed: open,
          icon: const Icon(Icons.arrow_forward, size: 20),
          label: Text(
            dish == null ? 'Abrir planificador' : 'Empezar a cocinar',
          ),
        ),
      ],
    );
    return LayoutBuilder(
      builder: (context, box) {
        final wide = box.maxWidth >= 680;
        final side = dish == null
            ? const Center(
                child: Icon(
                  Icons.calendar_month_outlined,
                  size: 80,
                  color: Colors.white54,
                ),
              )
            : photo == null
            ? summary(dish)
            : ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.asset(
                  photo,
                  fit: BoxFit.cover,
                  excludeFromSemantics: true,
                  errorBuilder: (_, __, ___) => summary(dish),
                ),
              );
        return Material(
          color: _forest,
          borderRadius: BorderRadius.circular(24),
          child: Padding(
            padding: EdgeInsets.all(wide ? 32 : 20),
            child: wide
                ? IntrinsicHeight(
                    child: Row(
                      spacing: 32,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(flex: 7, child: description),
                        Expanded(
                          flex: 5,
                          child: photo == null
                              ? side
                              : Stack(children: [Positioned.fill(child: side)]),
                        ),
                      ],
                    ),
                  )
                : Column(
                    spacing: 20,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      description,
                      if (dish != null)
                        if (photo != null)
                          SizedBox(height: 180, child: side)
                        else
                          side,
                    ],
                  ),
          ),
        );
      },
    );
  }
}

double? _recipeCost(FoodJournal journal, Recipe recipe) {
  if (recipe.ingredients.isEmpty) return null;
  var total = 0.0;
  for (final ingredient in recipe.ingredients) {
    final prices = journal.prices.where(
      (p) => p.ingredient == _normalize(ingredient.name) && p.grams > 0,
    );
    if (prices.isEmpty) return null;
    final unitPrices = prices.map((p) => p.cents / p.grams);
    total += ingredient.grams * unitPrices.reduce((a, b) => a < b ? a : b);
  }
  return total;
}
