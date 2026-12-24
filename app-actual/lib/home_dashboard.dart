part of 'main.dart';

class _HomeDashboard extends StatefulWidget {
  const _HomeDashboard({
    required this.home,
    required this.header,
    required this.board,
  });
  final HomePage home;
  final Widget header, board;
  @override
  State<_HomeDashboard> createState() => _HomeDashboardState();
}

class _HomeDashboardState extends State<_HomeDashboard> {
  static const labels = {
    'meal': 'Próxima comida',
    'budget': 'Presupuesto restante',
    'diners': 'Comensales de hoy',
    'expiry': 'Avisos de la nevera',
    'ideas': '¿Qué puedo cocinar?',
    'basket': 'Lista de compra',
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
    if (mounted && result != null)
      {await save(() => prefs.setStringList(key, result)); if(mounted) home.journal.refreshDay();}
  }

  Widget tile(IconData icon, String title, String detail, VoidCallback tap) =>
      Card(
        margin: EdgeInsets.zero,
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 20,
            vertical: 8,
          ),
          leading: Icon(icon, color: _colors(context).primary),
          title: Text(title),
          subtitle: Text(detail),
          trailing: const Icon(Icons.chevron_right),
          onTap: tap,
        ),
      );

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
    final spent = (prefs.getInt(spendKey) ?? 0) + _receiptSpend(prefs, period, now);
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
    final photo = recipe == null ? null : _dishPhoto(recipe.id);
    final cards = <String, Widget>{
      'meal': Card(
        margin: EdgeInsets.zero,
        color: _forest,
        clipBehavior: Clip.antiAlias,
        child: LayoutBuilder(builder: (context, box) {
          final picture = photo == null ? null : Image.asset(photo, fit: BoxFit.cover, excludeFromSemantics: true);
          final description = Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    meal == null
                        ? 'Para cocinar hoy'
                        : 'Próxima comida · ${_eventDate(meal.start!)}',
                    style: const TextStyle(color: _paper),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    meal?.title ??
                        recipe?.name ??
                        'Planifica tu próxima comida',
                    style: const TextStyle(
                      fontFamily: 'Young Serif',
                      fontSize: 28,
                      height: 1.15,
                      color: _paper,
                    ),
                  ),
                  if (recipe != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        [
                          if (recipe.minutes != null) '${recipe.minutes} min',
                          '${recipe.servings} raciones',
                          if (cost != null) '${_euros(cost)} aprox.',
                        ].join(' · '),
                        style: const TextStyle(color: _paper),
                      ),
                    ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: _paper,
                      foregroundColor: _forest,
                    ),
                    onPressed: recipe == null
                        ? () => home.selectPage(3)
                        : () => home.onChef(recipe),
                    icon: const Icon(Icons.arrow_forward),
                    label: Text(
                      recipe == null
                          ? 'Abrir planificador'
                          : 'Empezar a cocinar',
                    ),
                  ),
                ],
              ),
            );
          if (picture != null && box.maxWidth >= 630) {
            return IntrinsicHeight(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Expanded(flex: 4, child: Stack(fit: StackFit.expand, children: [Positioned.fill(child: picture)])),
              Expanded(flex: 5, child: description),
            ]));
          }
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (picture != null) SizedBox(height: 154, child: picture),
            description,
          ]);
        }),
      ),
      'budget': tile(
        Icons.account_balance_wallet_outlined,
        'Presupuesto restante',
        budget == null
            ? 'Configura tu presupuesto'
            : '${_euros((budget * 100).round() - spent)} de ${_euros(budget * 100)} · ${monthly ? "mes" : "semana"}',
        home.onBudget ?? (budget == null ? home.editProfile : () => editSpend(spendKey)),
      ),
      'diners': tile(
        Icons.people_outline,
        'Comensales de hoy',
        '${confirmed.length} de ${names.length} · ${confirmed.isEmpty ? "Pendiente de confirmar" : confirmed.join(", ")}',
        () => attendance(names, attendanceKey),
      ),
      if (item != null)
        'expiry': tile(
          Icons.notification_important_outlined,
          '¡Que no se desperdicie!',
          '${item.name} · ${item.expiry == null ? "Revisión" : "Caducidad"} $when',
          () => home.selectPage(1),
        ),
      'ideas': tile(
        Icons.restaurant_menu,
        '¿Qué puedo cocinar?',
        home.suggested?.name ?? 'Explora recetas para tu mesa',
        () => home.selectPage(2),
      ),
      'basket': tile(
        Icons.shopping_basket_outlined,
        'Lista de compra',
        basket == 0
            ? 'Tu cesta está vacía'
            : '$basket ${basket == 1 ? "producto pendiente" : "productos pendientes"}',
        () => home.selectPage(6),
      ),
      if(home.journal.counting) 'nutrition': tile(
        Icons.pie_chart_outline,
        'Calorías de hoy',
        '${home.consumed.round()} kcal hoy${home.target == null ? "" : " · Objetivo ${home.target} kcal"}',
        home.onDaily,
      ),
      'board': widget.board,
    };
    final shortcuts = <Widget>[
          FilledButton.tonal(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => _ActivityPage(home))), child: const Text('Mi actividad')),
          FilledButton.tonal(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => _CookingModes(home, _ingredientCost))), child: const Text('Modos de cocina')),
          for(final (index,label) in ['¡Comer ahora!', 'Nuestro hogar','Comidas familiares','Modo sobremesa'].indexed)
            FilledButton.tonal(onPressed: () async {
              await Navigator.of(context).push(MaterialPageRoute(builder: (_) => _TablePage(home,index,_ingredientCost)));
              if(mounted) setState(() {});
            },child: Text(label)),
    ];
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
      children: [
        LayoutBuilder(builder: (context, box) {
          final wide = box.maxWidth >= MediaQuery.textScalerOf(context).scale(16) * 64;
          final welcome = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _KitchenHeading(home.displayName, now), widget.header,
          ]);
          final kitchen = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Mi cocina', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 12),
            if (wide) LayoutBuilder(builder: (context, space) {
              final width = (space.maxWidth - 24) / 3;
              return Wrap(spacing: 12, runSpacing: 12, children: [
                for (final shortcut in shortcuts) SizedBox(width: width, child: shortcut),
              ]);
            })
            else _ActionStrip(children: shortcuts),
          ]);
          if (wide) return Row(spacing: 32, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: welcome), Expanded(child: kitchen),
          ]);
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            welcome, const SizedBox(height: 16), kitchen,
          ]);
        }),
        const SizedBox(height: 24),
        Row(children: [
          Expanded(child: Text('Hoy en casa', style: Theme.of(context).textTheme.titleLarge)),
          Flexible(flex: 2, child: Align(alignment: Alignment.centerRight, child: TextButton.icon(
            onPressed: customize, icon: const Icon(Icons.dashboard_customize_outlined),
            label: const Text('Personalizar inicio'),
          ))),
        ]),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, box) {
              final ids = order.where((id) => !hidden.contains(id) && cards.containsKey(id)).toList();
              bool full(String id) => box.maxWidth < 718 || id == 'meal' || id == 'board';
              final rows = <Widget>[];
              for (var i = 0; i < ids.length; i++) {
                final id = ids[i];
                if (rows.isNotEmpty) rows.add(const SizedBox(height: 20));
                if (id == 'meal' && box.maxWidth >= 1000 && i + 2 < ids.length &&
                    !full(ids[i + 1]) && !full(ids[i + 2])) {
                  rows.add(Row(spacing: 20, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(flex: 3, child: cards[id]!),
                    Expanded(flex: 2, child: Column(spacing: 16, crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [cards[ids[i + 1]]!, cards[ids[i + 2]]!])),
                  ]));
                  i += 2;
                } else if (full(id)) {
                  rows.add(cards[id]!);
                } else {
                  final paired = i + 1 < ids.length && !full(ids[i + 1]);
                  if (!paired) {
                    rows.add(cards[id]!);
                    continue;
                  }
                  rows.add(IntrinsicHeight(child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: cards[id]!),
                      const SizedBox(width: 20),
                      Expanded(child: cards[ids[++i]]!),
                    ],
                  )));
                }
              }
              return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows);
          },
        ),
      ],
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
