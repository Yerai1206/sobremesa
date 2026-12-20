part of 'main.dart';

enum PantryGroup {
  produce('Fruta y verdura', Icons.eco_outlined),
  meat('Carne y aves', Icons.set_meal_outlined),
  fish('Pescado y marisco', Icons.phishing_outlined),
  dairy('Lácteos', Icons.breakfast_dining_outlined),
  eggs('Huevos', Icons.egg_outlined),
  bakery('Pan y bollería', Icons.bakery_dining_outlined),
  grains('Cereales y legumbres', Icons.grass_outlined),
  canned('Conservas', Icons.takeout_dining_outlined),
  drinks('Bebidas', Icons.local_drink_outlined),
  chilled('Otros refrigerados', Icons.kitchen_outlined),
  frozen('Congelados', Icons.ac_unit),
  staples('Despensa', Icons.inventory_2_outlined),
  other('Otros', Icons.shopping_basket_outlined);

  const PantryGroup(this.label, this.icon);
  final String label;
  final IconData icon;
}

PantryGroup _suggestPantryGroup(String value) {
  final name = _normalize(value);
  final rules = <(String, PantryGroup)>[
    (r'congelad', PantryGroup.frozen),
    (r'conserva|en lata|en bote|en frasco', PantryGroup.canned),
    (r'zumo|refresco|bebida|agua mineral|cerveza|vino', PantryGroup.drinks),
    (
      r'yogur|queso|leche|kefir|mantequilla|nata|ricotta|mozzarella',
      PantryGroup.dairy,
    ),
    (r'\bhuevo', PantryGroup.eggs),
    (r'\bpan\b|baguette|bollo|croissant|tostada', PantryGroup.bakery),
    (
      r'gamba|merluza|bacalao|atun|salmon|sardina|trucha|pescado|marisco|mejillon|pota|calamar',
      PantryGroup.fish,
    ),
    (
      r'pollo|pavo|ternera|cerdo|carne|jamon|lomo|embutido|chorizo',
      PantryGroup.meat,
    ),
    (
      r'arroz|pasta|garbanzo|lenteja|alubia|avena|quinoa|harina|cereal|macarron|fideo|cuscus',
      PantryGroup.grains,
    ),
    (
      r'manzana|pera|platano|naranja|limon|fruta|verdura|espinaca|tomate|aguacate|patata|batata|boniato|zanahoria|fresa|cebolla|uva|brocoli|pepino|mango|kiwi|coliflor|lechuga|calabacin|pimiento|calabaza|arandano|mandarina|guisante|judia verde|berenjena',
      PantryGroup.produce,
    ),
    (
      r'aceite|sal\b|azucar|miel|vinagre|chocolate|cafe|especia|galleta|frutos secos|almendra|nuez|pistacho',
      PantryGroup.staples,
    ),
  ];
  return rules
          .where((rule) => RegExp(rule.$1).hasMatch(name))
          .firstOrNull
          ?.$2 ??
      PantryGroup.other;
}

DateTime? _pantryReview(String label, PantryGroup group, DateTime? bought) {
  if (bought == null) return null;
  final name = _normalize(label);
  final preserved = RegExp(
    r'cocid|asado|ahumad|curad|marinad|congelad|envasad|conserva|lata',
  ).hasMatch(name);
  final raw =
      !preserved &&
      ((group == PantryGroup.meat &&
              RegExp(r'carne picada|pollo|pavo').hasMatch(name)) ||
          (group == PantryGroup.fish &&
              RegExp(r'fresco|salmon|merluza|bacalao').hasMatch(name)));
  final days = raw
      ? 1
      : switch (group) {
          PantryGroup.meat || PantryGroup.fish || PantryGroup.chilled => 1,
          PantryGroup.produce || PantryGroup.bakery => 3,
          PantryGroup.dairy || PantryGroup.eggs => 5,
          PantryGroup.frozen ||
          PantryGroup.canned ||
          PantryGroup.grains ||
          PantryGroup.staples => 30,
          _ => 7,
        };
  return DateTime(bought.year, bought.month, bought.day + days);
}

PantryGroup _storedPantryGroup(Map<String, dynamic> json) {
  final previous = PantryGroup.values
      .where((group) => group.name == json['group'])
      .firstOrNull;
  if (json['categorySet'] == true || previous == PantryGroup.frozen) {
    return previous ?? PantryGroup.other;
  }
  final inferred = _suggestPantryGroup(json['name'] as String);
  return inferred == PantryGroup.other ? previous ?? inferred : inferred;
}

class PantryItem {
  const PantryItem(
    this.name, {
    this.location = 'Despensa',
    this.opened,
    this.bestBefore = false,
    this.minimum,
    this.detail = '',
    this.store = '',
    this.variant = '',
    this.photo = '',
    this.product = const {},
    this.amount,
    this.unit = 'ud',
    this.group = PantryGroup.other,
    this.expiry,
    this.bought,
  });

  final String location;
  final DateTime? opened;
  final bool bestBefore;
  final double? minimum;
  final String name, detail, unit, store, variant, photo;
  final Map<String, dynamic> product;
  final double? amount;
  final PantryGroup group;
  final DateTime? expiry, bought;
  DateTime? get review =>
      expiry == null ? _pantryReview(name, group, bought) : null;

  int? get daysLeft => _daysUntil(expiry);
  int? get daysToReview => _daysUntil(expiry ?? review);

  int? _daysUntil(DateTime? date) {
    if (date == null) return null;
    final now = DateTime.now();
    return DateTime.utc(
      date.year,
      date.month,
      date.day,
    ).difference(DateTime.utc(now.year, now.month, now.day)).inDays;
  }

  String get stock => amount == null
      ? (detail.isEmpty ? 'Cantidad pendiente' : detail)
      : '${_number(amount!)} $unit';

  PantryItem withAmount(double value) => PantryItem(
    name,
    location: location,
    opened: opened,
    bestBefore: bestBefore,
    minimum: minimum,
    detail: detail,
    store: store,
    variant: variant,
    photo: photo,
    product: product,
    amount: value,
    unit: unit,
    group: group,
    expiry: expiry,
    bought: bought,
  );

  Map<String, Object> toJson() => {
    'name': name,
    'location': location,
    'opened': ?opened?.toIso8601String(),
    'bestBefore': bestBefore,
    'minimum': ?minimum,
    if (product.isNotEmpty) 'product': product,
    'detail': detail,
    'store': store,
    'variant': variant,
    if (photo.isNotEmpty) 'photo': photo,
    'amount': ?amount,
    'unit': unit,
    'group': group.name,
    'categorySet': true,
    'bought': ?(bought == null ? null : _dayKey(bought!)),
    'expiry': ?(expiry == null ? null : _dayKey(expiry!)),
  };

  factory PantryItem.fromJson(Map<String, dynamic> json) => PantryItem(
    json['name'] as String,
    location: json['location'] as String? ?? 'Despensa',
    opened: DateTime.tryParse(json['opened'] as String? ?? ''),
    bestBefore: json['bestBefore'] == true,
    minimum: (json['minimum'] as num?)?.toDouble(),
    product: json['product'] as Map<String, dynamic>? ?? {},
    store: json['store'] as String? ?? '',
    variant: json['variant'] as String? ?? '',
    photo: json['photo'] as String? ?? '',
    detail: json['detail'] as String? ?? '',
    amount: (json['amount'] as num?)?.toDouble(),
    unit: json['unit'] as String? ?? 'ud',
    group: _storedPantryGroup(json),
    bought: DateTime.tryParse(json['bought'] as String? ?? ''),
    expiry: DateTime.tryParse(json['expiry'] as String? ?? ''),
  );
}

class PantryPage extends StatefulWidget {
  const PantryPage({
    super.key,
    required this.onChanged,
    required this.journal,
    this.onCook,
  });
  final VoidCallback? onCook;
  final FoodJournal journal;
  final ValueChanged<List<PantryItem>> onChanged;
  @override
  State<PantryPage> createState() => _PantryPageState();
}

class _PantryPageState extends State<PantryPage> {
  static const _storageKey = 'sobremesa.pantry.v1';
  var _items = <PantryItem>[
    const PantryItem(
      'Espinacas frescas',
      amount: 200,
      unit: 'g',
      group: PantryGroup.produce,
    ),
    const PantryItem(
      'Pasta integral',
      amount: 2,
      unit: 'envases',
      group: PantryGroup.grains,
    ),
    const PantryItem('Limones', amount: 4, group: PantryGroup.produce),
    const PantryItem('Yogur natural', amount: 6, group: PantryGroup.dairy),
  ];
  List<PantryItem> _history = [];
  Set<String> _chefReceipts = {};
  List<Map<String, dynamic>> ledger = [];
  Set<String> savedSpaces = {};
  bool _adding = false;
  ProfilePreferences? _preferences;
  bool _loading = true, _saving = false, _expiring = false;
  PantryGroup? _group;
  String? _location;
  Set<String> get spaces => {
    'Nevera',
    'Despensa',
    'Congelador',
    ...savedSpaces,
    ..._items.map((i) => i.location),
    ..._history.map((i) => i.location),
  };
  String _query = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final prefs = await ProfilePreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      final decoded = raw == null ? null : jsonDecode(raw);
      final items = decoded == null
          ? _items
          : ((decoded is Map ? decoded['items'] : decoded) as List)
                .cast<Map<String, dynamic>>()
                .map(PantryItem.fromJson)
                .toList();
      if (!mounted) return;
      setState(() {
        _preferences = prefs;
        _items = items;
        savedSpaces = decoded is Map
            ? Set<String>.from(decoded['spaces'] ?? [])
            : {};
        ledger = decoded is Map
            ? List<Map<String, dynamic>>.from(decoded['ledger'] ?? [])
            : [];
        _chefReceipts = decoded is Map
            ? Set<String>.from(decoded['chefReceipts'] ?? [])
            : {};
        _history = decoded is Map
            ? (decoded['history'] as List)
                  .cast<Map<String, dynamic>>()
                  .map(PantryItem.fromJson)
                  .toList()
            : (raw == null ? [] : items.reversed.toList());
        _loading = false;
      });
      _notifyPantry();
    } catch (_) {
      if (mounted)
        setState(() {
          _loading = false;
          _preferences = null;
        });
    }
  }

  void _notifyPantry() => widget.onChanged([
    for (final item in _items)
      if ((item.daysLeft ?? 0) >= 0) item,
  ]);

  Future<bool> _write(
    List<PantryItem> next, {
    PantryItem? remember,
    String? chefReceipt,
    Map<String, dynamic>? event,
    Set<String>? locations,
  }) async {
    if (_saving || _preferences == null) return false;
    setState(() => _saving = true);
    final nextLedger = [...ledger, ?event];
    final nextSpaces = {
      ...spaces,
      ...?locations,
      ...next.map((i) => i.location),
    };
    final receipts = {..._chefReceipts, ?chefReceipt};
    final history = remember == null
        ? _history
        : [
            remember,
            ..._history.where((i) => !_samePurchase(i, remember)),
          ].take(50).toList();
    final saved = await _saveFoodData(context, () async {
      if (!await _preferences!.setString(
        _storageKey,
        jsonEncode({
          'spaces': nextSpaces.toList(),
          'ledger': nextLedger,
          'items': next,
          'history': history,
          'chefReceipts': receipts.toList(),
        }),
      )) {
        throw StateError('No se pudo guardar el almacén');
      }
    });
    if (!mounted) return false;
    setState(() {
      _saving = false;
      if (saved) {
        _items = next;
        savedSpaces = nextSpaces;
        ledger = nextLedger;
        _chefReceipts = receipts;
        _history = history;
      }
    });
    if (saved) {
      _notifyPantry();
      await _restock(next, history);
    }
    return saved;
  }

  Future<void> _restock(
    List<PantryItem> items,
    List<PantryItem> history,
  ) async {
    for (final habitual in history.where((i) => (i.minimum ?? 0) > 0)) {
      final stock = items.where((i) => _samePurchase(i, habitual));
      if (stock.any((i) => i.amount == null)) continue;
      final quantity = stock.fold<double>(0, (sum, i) => sum + i.amount!);
      if (quantity >= habitual.minimum!) continue;
      final barcode = habitual.product['barcode'];
      final id = barcode == null
          ? 'pantry-${_normalize(habitual.name)}-${habitual.unit}'
          : 'ean-$barcode';
      if (widget.journal.retailBasket.containsKey(id)) continue;
      if (!mounted) return;
      await _saveFoodData(
        context,
        () => widget.journal._addRetailProduct(
          _RetailProduct(id, habitual.name, habitual.unit),
          quantity: habitual.minimum! - quantity,
        ),
      );
    }
  }

  Future<void> _fromStore() async {
    final hit = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => const _StoreCatalogSearch(),
    );
    if (hit == null || !mounted) return;
    await _repeat(
      PantryItem(
        hit['name'] as String,
        store: hit['store'] as String? ?? 'mercadona',
        product: hit,
        group: _suggestPantryGroup(hit['name']),
        amount: 1,
        unit: 'envases',
      ),
    );
  }

  Future<void> _repeat(PantryItem old) async {
    if (_adding || _saving) return;
    setState(() => _adding = true);
    try {
      var product = old.product;
      if (product.isNotEmpty) product = await _checkProduct(product);
      if (!mounted) return;
      final data = old.toJson()
        ..remove('expiry')
        ..remove('opened');
      data['bought'] = _dayKey(DateTime.now());
      if (product.isNotEmpty) {
        data['product'] = product;
        data['name'] = product['name'];
      }
      final item = PantryItem.fromJson(data);
      if (await _write([..._items, item], remember: item) && mounted) {
        ScaffoldMessenger.of(context)
          ..clearSnackBars()
          ..showSnackBar(
            SnackBar(content: Text('${item.name} ya está en tu despensa.')),
          );
      }
    } finally {
      if (mounted) setState(() => _adding = false);
    }
  }

  Future<void> _edit([PantryItem? original]) async {
    var item = await showDialog<PantryItem>(
      context: context,
      builder: (_) => _PantryEditor(original, spaces),
    );
    if (!mounted || item == null) return;
    var product = item.product;
    if (product.isEmpty) {
      final matches = _history
          .where(
            (i) =>
                i.product.isNotEmpty &&
                i.store == item!.store &&
                _normalize(i.name) == _normalize(item.name) &&
                i.variant == item.variant,
          )
          .toList();
      if (matches.length == 1) product = matches.single.product;
    }
    if (product.isEmpty && item.store.isNotEmpty) {
      product = await _identifyPurchase(item);
      if (!mounted) return;
    }
    if (product.isNotEmpty) {
      product = await _checkProduct(product);
      if (!mounted) return;
      item = PantryItem.fromJson({...item.toJson(), 'product': product});
    }
    final savedItem = item;
    final saved = await _write([
      for (final existing in _items)
        if (identical(original, existing)) savedItem else existing,
      if (original == null) savedItem,
    ], remember: savedItem);
    if (saved && mounted) {
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            content: Text(
              original == null
                  ? '${savedItem.name} ya está en tu despensa.'
                  : 'Guardados los cambios de ${savedItem.name}.',
            ),
          ),
        );
    }
  }

  Future<void> _remove(
    PantryItem item,
    String message, {
    Map<String, dynamic>? event,
  }) async {
    if (!await _write(
          _items.where((other) => !identical(other, item)).toList(),
          event: event,
        ) ||
        !mounted) {
      return;
    }
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          action: event != null
              ? null
              : SnackBarAction(
                  label: 'Deshacer',
                  onPressed: () => _write([..._items, item]),
                ),
        ),
      );
  }

  Future<void> _consume(PantryItem item) async {
    final current = item.amount;
    if (current == null) {
      await _remove(item, '${item.name} marcado como consumido');
      return;
    }
    final typed = await _foodInput(
      context,
      title: 'Consumir ${item.name}',
      label: 'Cantidad consumida (${item.unit})',
      initial: _number(current),
      keyboard: const TextInputType.numberWithOptions(decimal: true),
      validator: (value) {
        final consumed = _decimal(value ?? '');
        if (consumed == null ||
            !consumed.isFinite ||
            consumed <= 0 ||
            consumed > current) {
          return 'Introduce una cantidad menor o igual al stock';
        }
        if (['ud', 'envases'].contains(item.unit) &&
            consumed != consumed.roundToDouble()) {
          return 'Introduce una cantidad entera';
        }
        return null;
      },
      button: 'Registrar',
    );
    if (!mounted || typed == null) return;
    final left = double.parse((current - _decimal(typed)!).toStringAsFixed(6));
    final consumed = _decimal(typed)!;
    final paid = item.product['paidUnitCents'];
    final cost = paid is num && item.unit == item.product['paidUnit'] ? paid * consumed : null;
    final event = <String,dynamic>{'type':'cookedCost','name':item.name,'amount':'${_number(consumed)} ${item.unit}','date':_dayKey(DateTime.now()),'cents':cost?.round()??0,'incomplete':cost==null};
    if (left <= 0) {
      await _remove(item, '${item.name} marcado como consumido',event:event);
    } else {
      await _write([
        for (final other in _items)
          if (identical(other, item)) item.withAmount(left) else other,
      ],event:event);
    }
  }

  @override
  Widget build(BuildContext context) {
    final expiring = _items
        .where((item) => (item.daysToReview ?? 99) <= 3)
        .length;
    final results =
        _items
            .where(
              (item) =>
                  (_location == null || item.location == _location) &&
                  (_group == null || item.group == _group) &&
                  (!_expiring || (item.daysToReview ?? 99) <= 3) &&
                  _normalize(item.name).contains(_normalize(_query)),
            )
            .toList()
          ..sort((a, b) {
            final order = (a.daysToReview ?? 999999).compareTo(
              b.daysToReview ?? 999999,
            );
            final age = (a.bought?.toIso8601String() ?? '9999').compareTo(
              b.bought?.toIso8601String() ?? '9999',
            );
            if (order == 0 && age != 0) return age;
            return order == 0
                ? _normalize(a.name).compareTo(_normalize(b.name))
                : order;
          });
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        heroTag: null,
        onPressed: _saving || _preferences == null ? null : () => _edit(),
        icon: const Icon(Icons.add),
        label: const Text('Añadir'),
      ),
      body: ListView(
        key: const ValueKey('pantry-list'),
        padding: const EdgeInsets.only(bottom: 100),
        children: [
          const PageHeader(
            title: 'Mi cocina',
            subtitle: 'Tu despensa, siempre a mano',
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  children: [
                    for (final space in <String?>[null, ...spaces])
                      ChoiceChip(
                        label: Text(space ?? 'Todos'),
                        selected: _location == space,
                        onSelected: (_) => setState(() => _location = space),
                      ),
                  ],
                ),
                _KitchenActions(this),
                if (widget.onCook != null)
                  TextButton.icon(
                    onPressed: widget.onCook,
                    icon: const Icon(Icons.restaurant_menu),
                    label: const Text('¿Qué puedo cocinar con esto?'),
                  ),
                if (_history.isNotEmpty) ...[
                  Text(
                    'Volver a comprar',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final item in _history)
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ActionChip(
                              avatar: const Icon(Icons.add, size: 18),
                              label: Text(
                                [
                                  item.name,
                                  if (item.store.isNotEmpty)
                                    _retailStores[item.store] ?? item.store,
                                  if (item.variant.isNotEmpty) item.variant,
                                  item.stock,
                                ].join(' · '),
                              ),
                              onPressed: _saving || _adding
                                  ? null
                                  : () => _repeat(item),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                OutlinedButton.icon(
                  icon: const Icon(Icons.storefront),
                  label: const Text('Catálogo de supermercados'),
                  onPressed: _saving || _adding || _preferences == null
                      ? null
                      : _fromStore,
                ),
                if (_adding) const LinearProgressIndicator(),
                const SizedBox(height: 8),
                Material(
                  color: _colors(context).primaryContainer,
                  borderRadius: BorderRadius.circular(18),
                  child: ListTile(
                    leading: const Icon(Icons.inventory_2_outlined),
                    title: Text('${_items.length} alimentos en casa'),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          expiring == 0
                              ? 'Sin fechas próximas para revisar'
                              : (expiring == 1
                                    ? '1 alimento necesita tu atención'
                                    : '$expiring alimentos necesitan tu atención'),
                        ),
                        FilterChip(
                          tooltip: 'Mostrar vencidos y fechas de etiqueta o revisión hasta dentro de tres días',
                          label: const Text('Revisar fechas'),
                          selected: _expiring,
                          onSelected: (value) =>
                              setState(() => _expiring = value),
                        ),
                      ],
                    ),
                  ),
                ),
                if (_expiring)
                  const Padding(
                    padding: EdgeInsets.only(top: 10),
                    child: Text(
                      'Incluye fechas vencidas y los próximos 3 días. Las revisiones estimadas aparecen marcadas en cada alimento.',
                    ),
                  ),
                const SizedBox(height: 12),
                TextField(
                  onChanged: (value) => setState(() => _query = value),
                  decoration: InputDecoration(
                    labelText: 'Buscar en el almacén',
                    prefixIcon: const Icon(Icons.search),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 5,
                  children: [
                    ChoiceChip(
                      label: const Text('Todas las categorías'),
                      selected: _group == null,
                      onSelected: (_) => setState(() => _group = null),
                    ),
                    for (final group in PantryGroup.values)
                      ChoiceChip(
                        label: Text(group.label),
                        selected: _group == group,
                        onSelected: (_) => setState(() => _group = group),
                      ),
                  ],
                ),
              ],
            ),
          ),
          if (_loading) const LinearProgressIndicator(),
          if (!_loading && _preferences == null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'No pudimos abrir tu despensa. Vuelve a intentarlo para consultar tus alimentos.',
                  ),
                  TextButton(
                    onPressed: _load,
                    child: const Text('Reintentar cargar el almacén'),
                  ),
                ],
              ),
            ),
          if (!_loading && _preferences != null && results.isEmpty)
            Padding(
              padding: EdgeInsets.all(24),
              child: Column(
                children: [
                  Image.asset(
                    'assets/branding/huerta.png',
                    height: 100,
                    excludeFromSemantics: true,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    _items.isEmpty
                        ? 'Tu despensa empieza aquí'
                        : 'No hay alimentos con estos filtros.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _items.isEmpty
                        ? 'Añade lo que tienes en casa para encontrar ideas para cocinar.'
                        : 'Prueba con otro alimento o revisa los filtros.',
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= 830;
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Wrap(
                  spacing: 12,
                  runSpacing: 10,
                  children: [
                    for (final item in results)
                      SizedBox(
                        width: wide
                            ? (constraints.maxWidth - 60) / 2
                            : constraints.maxWidth - 48,
                        child: _PantryTile(
                          item,
                          journal: widget.journal,
                          onEdit: _saving ? null : () => _edit(item),
                          onConsume: _saving ? null : () => _consume(item),
                          onWaste: _saving
                              ? null
                              : () => _remove(
                                  item,
                                  'Desperdicio registrado · ${item.name}',
                                  event: {
                                    'type': 'waste',
                                    'name': item.name,
                                    'amount': item.stock,
                                    'date': _dayKey(DateTime.now()),
                                  },
                                ),
                          onDelete: _saving
                              ? null
                              : () => _remove(
                                  item,
                                  '${item.name} eliminado del almacén',
                                ),
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _PantryTile extends StatelessWidget {
  const _PantryTile(
    this.item, {
    required this.journal,
    this.onEdit,
    this.onConsume,
    this.onDelete,
    this.onWaste,
  });
  final PantryItem item;
  final VoidCallback? onEdit, onConsume, onDelete, onWaste;
  final FoodJournal journal;

  @override
  Widget build(BuildContext context) {
    final remaining = item.daysLeft;
    final status = item.bestBefore && item.expiry != null
        ? 'Consumo preferente · ${_dayKey(item.expiry!)}'
        : switch (remaining) {
            null => null,
            < 0 => 'Fecha vencida',
            0 => 'Caduca hoy',
            1 => 'Caduca mañana',
            <= 3 => 'Caduca en $remaining días',
            _ => 'Caduca el ${_dayKey(item.expiry!)}',
          };
    return Card(
      margin: EdgeInsets.zero,
      color: _colors(context).surfaceContainerLow,
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        onTap: onEdit,
        leading: item.photo.isEmpty && item.product['image'] != null
            ? _marketImage(item.product)
            : _PurchasePhoto(
                item.name,
                item.store,
                item.photo,
                item.group.icon,
              ),
        title: Text(
          item.name,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 4,
              children: [
                if (item.amount != null || item.detail.isEmpty)
                  Text(_stockDisplay(item)),
                Text('· ${item.location}'),
              ],
            ),
            if (item.store.isNotEmpty || item.variant.isNotEmpty)
              Text(
                [
                  if (item.store.isNotEmpty)
                    _retailStores[item.store] ?? item.store,
                  if (item.variant.isNotEmpty) item.variant,
                ].join(' · '),
              ),
            if (item.minimum != null &&
                item.amount != null &&
                item.amount! < item.minimum!)
              Text(
                'Stock bajo · mínimo ${_number(item.minimum!)} ${item.unit}',
              ),
            if (item.opened != null) Text('Abierto · ${_dayKey(item.opened!)}'),
            if (item.bought != null) Text('Compra · ${_dayKey(item.bought!)}'),
            if (item.review != null)
              Text('Revisión del lote · ${_dayKey(item.review!)} · estimado'),
            if (item.product.isNotEmpty) _MarketLabel(item.product, journal),
            if (item.product['verified'] != true)
              _FoodNutritionTag(
                item.name,
                journal,
                store: item.store,
                variant: item.variant,
                liquid: item.unit == 'ml' || item.unit == 'L',
              ),
            if (status != null)
              Text(
                status,
                style: TextStyle(
                  color: remaining! <= 3
                      ? _colors(context).secondary
                      : _colors(context).primary,
                ),
              ),
            if (item.detail.isNotEmpty) Text(item.detail),
            TextButton(
              onPressed: onWaste,
              child: const Text('Registrar desperdicio'),
            ),
          ],
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              tooltip: 'Consumir',
              onPressed: onConsume,
              icon: const Icon(Icons.restaurant_outlined),
            ),
            IconButton(
              tooltip: 'Eliminar',
              onPressed: onDelete,
              icon: const Icon(Icons.delete_outline),
            ),
          ],
        ),
      ),
    );
  }
}

class _PantryEditor extends StatefulWidget {
  const _PantryEditor(this.item, this.spaces);
  final Set<String> spaces;
  final PantryItem? item;
  @override
  State<_PantryEditor> createState() => _PantryEditorState();
}

class _PantryEditorState extends State<_PantryEditor> {
  final _form = GlobalKey<FormState>();
  late String location = widget.item?.location ?? 'Despensa';
  late bool bestBefore = widget.item?.bestBefore ?? false;
  late DateTime? opened = widget.item?.opened;
  late double? minimum = widget.item?.minimum;
  late String _name = widget.item?.name ?? '';
  late String _amount = widget.item?.amount == null
      ? ''
      : _number(widget.item!.amount!);
  late String _store = widget.item?.store ?? '',
      _variant = widget.item?.variant ?? '',
      _photo = widget.item?.photo ?? '';
  late String _barcode = widget.item?.product['barcode'] as String? ?? '';
  late String _note = widget.item?.detail ?? '';
  late String _unit = widget.item?.unit ?? 'ud';
  late PantryGroup _group = widget.item?.group ?? PantryGroup.other;
  late DateTime? _expiry = widget.item?.expiry;
  late DateTime? _bought = widget.item == null
      ? DateTime.now()
      : widget.item?.bought;
  late bool _groupEdited = widget.item != null;

  Future<void> _pickPurchase() async {
    final today = DateTime.now();
    final value = await showDatePicker(
      context: context,
      initialDate: _bought ?? today,
      firstDate: DateTime(today.year - 10),
      lastDate: today,
    );
    if (mounted && value != null) setState(() => _bought = value);
  }

  Future<void> _pickExpiry() async {
    final now = DateTime.now();
    final value = await showDatePicker(
      context: context,
      initialDate: _expiry ?? now,
      firstDate: DateTime(now.year - 10),
      lastDate: DateTime(now.year + 15),
    );
    if (mounted && value != null) setState(() => _expiry = value);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    icon: const Icon(Icons.kitchen_outlined),
    title: Text(widget.item == null ? 'Añadir al almacén' : 'Editar alimento'),
    scrollable: true,
    content: SizedBox(
      width: 440,
      child: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 14,
          children: [
            TextFormField(
              initialValue: _name,
              autofocus: true,
              onChanged: (value) => setState(() {
                _name = value.trim();
                if (!_groupEdited) _group = _suggestPantryGroup(_name);
              }),
              validator: _requiredText,
              decoration: const InputDecoration(labelText: 'Alimento'),
            ),
            TextFormField(
              initialValue: _barcode,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Código de barras (opcional)',
                helperText: 'Autocompleta los macros del envase.',
              ),
              onChanged: (v) => _barcode = v.trim(),
              validator: (v) =>
                  v == null ||
                      v.trim().isEmpty ||
                      RegExp(r'^([0-9]{8}|[0-9]{12,14})$').hasMatch(v.trim())
                  ? null
                  : 'Comprueba el código del envase',
            ),
            _StoreField(_store, (value) => setState(() => _store = value)),
            TextFormField(
              initialValue: _variant,
              onChanged: (v) => _variant = v.trim(),
              decoration: const InputDecoration(
                labelText: 'Marca o variedad (opcional)',
              ),
            ),
            Row(
              children: [
                _PurchasePhoto(_name, _store, _photo, _group.icon),
                if (kIsWeb)
                  Flexible(
                    child: TextButton.icon(
                      icon: const Icon(Icons.add_a_photo_outlined),
                      label: Text(
                        _photo.isEmpty ? 'Añadir mi foto' : 'Cambiar mi foto',
                      ),
                      onPressed: () async {
                        try {
                          final data = await pickPurchasePhoto();
                          if (mounted && data != null) {
                            setState(() => _photo = data);
                          }
                        } catch (_) {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'No se pudo leer la imagen. Prueba con un archivo JPG o PNG.',
                                ),
                              ),
                            );
                          }
                        }
                      },
                    ),
                  ),
                if (_photo.isNotEmpty)
                  IconButton(
                    tooltip: 'Quitar foto',
                    icon: const Icon(Icons.close),
                    onPressed: () => setState(() => _photo = ''),
                  ),
              ],
            ),
            DropdownButtonFormField<String>(
              menuMaxHeight: 360,
              borderRadius: const BorderRadius.all(Radius.circular(16)),
              key: ValueKey(location),
              initialValue: location,
              decoration: const InputDecoration(labelText: 'Ubicación'),
              items: [
                for (final space in {...widget.spaces, location})
                  DropdownMenuItem(value: space, child: Text(space)),
                const DropdownMenuItem(
                  value: '',
                  child: Text('Crear espacio…'),
                ),
              ],
              onChanged: (v) async {
                if (v == null) return;
                final space = v.isEmpty
                    ? await _foodInput(
                        context,
                        title: 'Crear espacio',
                        label: 'Nombre del espacio',
                        initial: '',
                        validator: _requiredText,
                      )
                    : v;
                if (mounted && space != null && space.trim().isNotEmpty)
                  setState(() => location = space.trim());
              },
            ),
            TextFormField(
              initialValue: minimum?.toString(),
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Cantidad mínima en la unidad del lote',
              ),
              validator: (v) =>
                  v == null ||
                      v.trim().isEmpty ||
                      ((_decimal(v) ?? -1).isFinite && (_decimal(v) ?? -1) >= 0)
                  ? null
                  : 'Introduce una cantidad válida',
              onChanged: (v) => minimum = _decimal(v),
            ),
            DropdownButtonFormField<bool>(
              menuMaxHeight: 360,
              borderRadius: const BorderRadius.all(Radius.circular(16)),
              initialValue: bestBefore,
              decoration: const InputDecoration(
                labelText: 'Tipo de fecha del envase',
              ),
              items: const [
                DropdownMenuItem(value: false, child: Text('Caducidad')),
                DropdownMenuItem(
                  value: true,
                  child: Text('Consumo preferente'),
                ),
              ],
              onChanged: (v) => setState(() => bestBefore = v ?? false),
            ),
            OutlinedButton(
              onPressed: () async {
                final now = DateTime.now();
                final date = await showDatePicker(
                  context: context,
                  initialDate: opened ?? now,
                  firstDate: DateTime(now.year - 10),
                  lastDate: now,
                );
                if (mounted && date != null) setState(() => opened = date);
              },
              child: Text(
                opened == null
                    ? 'Registrar apertura'
                    : 'Abierto · ${_dayKey(opened!)}',
              ),
            ),
            DropdownButtonFormField<PantryGroup>(
              menuMaxHeight: 360,
              borderRadius: const BorderRadius.all(Radius.circular(16)),
              key: ValueKey(_group),
              initialValue: _group,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Categoría'),
              items: [
                for (final group in PantryGroup.values)
                  DropdownMenuItem(value: group, child: Text(group.label)),
              ],
              onChanged: (value) => setState(() {
                _groupEdited = true;
                _group = value!;
              }),
            ),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    initialValue: _amount,
                    onChanged: (value) => _amount = value,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(labelText: 'Cantidad'),
                    validator: (text) {
                      if (text == null || text.trim().isEmpty) return null;
                      final amount = _decimal(text);
                      if (amount == null ||
                          !amount.isFinite ||
                          amount <= 0 ||
                          amount > 1000000) {
                        return 'Cantidad no válida';
                      }
                      if (['ud', 'envases'].contains(_unit) &&
                          amount != amount.roundToDouble()) {
                        return 'Usa unidades enteras';
                      }
                      return null;
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    menuMaxHeight: 360,
                    borderRadius: const BorderRadius.all(Radius.circular(16)),
                    initialValue: _unit,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Unidad'),
                    items: [
                      for (final unit in [
                        'ud',
                        'g',
                        'kg',
                        'ml',
                        'L',
                        'envases',
                        'raciones',
                      ])
                        DropdownMenuItem(value: unit, child: Text(unit)),
                    ],
                    onChanged: (value) => _unit = value!,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                OutlinedButton.icon(
                  onPressed: _pickPurchase,
                  icon: const Icon(Icons.shopping_bag_outlined),
                  label: Text(
                    _bought == null
                        ? 'Fecha de compra'
                        : 'Compra · ${_dayKey(_bought!)}',
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: _pickExpiry,
                  icon: const Icon(Icons.calendar_month_outlined),
                  label: Text(
                    _expiry == null
                        ? (bestBefore
                              ? 'Fecha de consumo preferente'
                              : 'Caducidad de la etiqueta')
                        : _dayKey(_expiry!),
                  ),
                ),
                if (_expiry != null)
                  IconButton(
                    tooltip: 'Quitar caducidad',
                    onPressed: () => setState(() => _expiry = null),
                    icon: const Icon(Icons.close),
                  ),
              ],
            ),
            if (_pantryReview(_name, _group, _bought) case final DateTime review
                when _expiry == null)
              Text(
                'Recordatorio de revisión: ${_dayKey(review)}. La caducidad exacta figura en el envase.',
              ),
            TextFormField(
              initialValue: _note,
              onChanged: (value) => _note = value.trim(),
              decoration: const InputDecoration(labelText: 'Notas (opcional)'),
            ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancelar'),
      ),
      FilledButton(
        onPressed: () {
          if (!_form.currentState!.validate()) return;
          Navigator.pop(
            context,
            PantryItem(
              _name,
              location: location,
              opened: opened,
              bestBefore: bestBefore,
              minimum: minimum,
              detail: _note,
              store: _store,
              variant: _variant,
              photo: _photo,
              product:
                  _barcode.isNotEmpty &&
                      _barcode != widget.item?.product['barcode']
                  ? {'barcode': _barcode, 'name': _name}
                  : _name == widget.item?.name &&
                        _store == widget.item?.store &&
                        _variant == widget.item?.variant
                  ? widget.item!.product
                  : const {},
              amount: _decimal(_amount),
              unit: _unit,
              group: _group,
              expiry: _expiry,
              bought: _bought,
            ),
          );
        },
        child: Text(widget.item == null ? 'Añadir' : 'Guardar'),
      ),
    ],
  );
}
