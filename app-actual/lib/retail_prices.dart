part of 'main.dart';

const _retailAsset = 'assets/tu-tandem-cesta-diaria.csv';
final _retailCredit = Uri.https('tutandem.es', '/datos');
const _retailStores = {
  'mercadona': 'Mercadona',
  'dia': 'Dia',
  'consum': 'Consum',
  'bonarea': 'bonÀrea',
  'hiperdino': 'HiperDino',
  'gadis': 'Gadis · Galicia',
  'masymas': 'Masymas · tienda online',
  'lidl': 'Lidl',
};

class _RetailProduct {
  const _RetailProduct(this.id, this.name, this.unit);
  final String id, name, unit;

  Map<String, String> toJson() => {'id': id, 'name': name, 'unit': unit};

  factory _RetailProduct.fromJson(Map<String, dynamic> json) => _RetailProduct(
    json['id'] as String,
    json['name'] as String,
    json['unit'] as String,
  );
}

class _RetailCatalog {
  _RetailCatalog(this.products, this.prices);

  final List<_RetailProduct> products;
  final Map<String, Map<String, Map<String, double>>> prices;

  static _RetailCatalog parse(String csv) {
    final eol = csv.contains('\r\n') ? '\r\n' : '\n';
    final rows = CsvToListConverter(
      eol: eol,
      shouldParseNumbers: false,
    ).convert(csv.replaceFirst('\uFEFF', ''));
    if (rows.isEmpty ||
        rows.first.join(',') !=
            'fecha,producto,nombre,grupo,unidad,cadena,precio_por_unidad_eur') {
      throw const FormatException('Formato de precios desconocido');
    }
    final products = <String, _RetailProduct>{};
    final prices = <String, Map<String, Map<String, double>>>{};
    for (final row in rows.skip(1)) {
      if (row.length != 7) continue;
      final date = row[0].toString();
      final id = row[1].toString();
      final name = row[2].toString();
      final unit = row[4].toString();
      final store = row[5].toString();
      final amount = double.tryParse(row[6].toString());
      if (date.length != 10 ||
          DateTime.tryParse(date) == null ||
          id.isEmpty ||
          name.isEmpty ||
          !['kg', 'L', 'ud'].contains(unit) ||
          !_retailStores.containsKey(store) ||
          amount == null ||
          !amount.isFinite ||
          amount <= 0) {
        continue;
      }
      if (products.containsKey(id) && products[id]!.unit != unit) continue;
      products[id] = _RetailProduct(id, name, unit);
      prices.putIfAbsent(date, () => {}).putIfAbsent(store, () => {})[id] =
          amount;
    }
    if (prices.isEmpty) throw const FormatException('El catálogo está vacío');
    final sorted = products.values.toList()
      ..sort((a, b) => _normalize(a.name).compareTo(_normalize(b.name)));
    return _RetailCatalog(sorted, prices);
  }

  List<String> get dates =>
      prices.keys.toList()..sort((a, b) => b.compareTo(a));
}

class _RetailTotal {
  _RetailTotal(this.store, this.lines)
    : subtotal = lines.values.whereType<int>().fold(0, (a, b) => a + b);

  final String store;
  final Map<_RetailProduct, int?> lines;
  final int subtotal;
  int get covered => lines.values.whereType<int>().length;
  bool get complete => covered == lines.length;
}

class RetailPricesPage extends StatefulWidget {
  const RetailPricesPage({super.key, required this.journal});
  final FoodJournal journal;

  @override
  State<RetailPricesPage> createState() => _RetailPricesPageState();
}

class _RetailPricesPageState extends State<RetailPricesPage> {
  _RetailCatalog? _catalog;
  final _search = TextEditingController();
  final _scroll = ScrollController();
  String _query = '';
  bool _mobileBasket = false;

  void _showBasket() => _switchMobilePanel(true);

  void _switchMobilePanel(bool basket) {
    if (_scroll.hasClients) _scroll.jumpTo(0);
    setState(() => _mobileBasket = basket);
  }

  @override
  void dispose() {
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  bool _loading = true;
  bool _updating = false;
  bool _loadFailed = false;
  String? _updateStatus;

  @override
  void initState() {
    super.initState();
    _loadCatalog();
  }

  Future<void> _loadCatalog() async {
    try {
      final bytes = await rootBundle.load(_retailAsset);
      final bundled = _RetailCatalog.parse(
        utf8.decode(
          bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
        ),
      );
      _RetailCatalog catalog = bundled;
      try {
        final prefs = await SharedPreferences.getInstance();
        final local = prefs.getString('sobremesa.retail-catalog.v1');
        if (local != null) {
          final cached = _RetailCatalog.parse(local);
          if (cached.dates.first.compareTo(bundled.dates.first) >= 0) {
            catalog = cached;
          }
        }
      } catch (_) {
        // The bundled catalog is available if the cache is missing or invalid.
      }
      if (mounted) {
        setState(() {
          _catalog = catalog;
          _loading = false;
        });
        if (kReleaseMode && _canRefreshRetail) unawaited(_refresh());
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _loadFailed = true;
          _loading = false;
        });
      }
    }
  }

  Future<void> _refresh() async {
    if (!_canRefreshRetail || _updating || _catalog == null) return;
    setState(() {
      _updating = true;
      _updateStatus = null;
    });
    try {
      Future<_RetailCatalog?> multiStore() async {
        try {
          final url = kIsWeb
              ? Uri.base.resolve('/__sobremesa/precios')
              : Uri.https('tutandem.es', '/datos/cesta-diaria.csv');
          final res = await http.get(url).timeout(const Duration(seconds: 10));
          if (res.statusCode == 200) {
            return _RetailCatalog.parse(utf8.decode(res.bodyBytes));
          }
        } catch (_) {
          /* Keep existing dated prices. */
        }
        return null;
      }

      final (prices, feed) = await (_loadMercadonaPrices(), multiStore()).wait;
      if (!mounted) return;
      if (prices.isEmpty &&
          (feed?.prices[_dayKey(DateTime.now())]?.isEmpty ?? true)) {
        throw const FormatException('Catálogo sin resultados');
      }
      final catalog = _catalog!;
      final date = _dayKey(DateTime.now());
      final current =
          catalog.prices[date] ?? const <String, Map<String, double>>{};
      setState(() {
        _catalog = _RetailCatalog(
          {
            for (final p in [...catalog.products, ...?feed?.products]) p.id: p,
          }.values.toList(),
          {
            ...catalog.prices,
            date: {
              ...current,
              ...?feed?.prices[date],
              'mercadona': {
                ...?current['mercadona'],
                ...?feed?.prices[date]?['mercadona'],
                ...prices,
              },
            },
          },
        );
        _updateStatus =
            'Consulta terminada. Se muestran los precios publicados hoy.';
      });
    } catch (_) {
      if (mounted) {
        setState(
          () => _updateStatus = 'No se pudo consultar la tienda. Solo se muestran precios comprobados hoy.',
        );
      }
    } finally {
      if (mounted) setState(() => _updating = false);
    }
  }

  Future<void> _changeAmount(_RetailProduct product) async {
    final value = await showDialog<double>(
      context: context,
      builder: (_) => _WeighProductDialog(
        product,
        widget.journal.retailBasket[product.id] ??
            (product.id == 'huevos' ? 6 : 1),
      ),
    );
    if (value != null && mounted) {
      await _saveFoodData(
        context,
        () => widget.journal.setRetailQuantity(product.id, value),
      );
    }
  }

  void _editOffer(_RetailProduct product) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => _RetailOfferPage(product, widget.journal),
    ),
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.journal,
    builder: (context, _) => LayoutBuilder(
      builder: (context, viewport) {
        final basket = widget.journal.retailBasket;
        final wide = viewport.maxWidth >= 1000;
        return Scaffold(
          appBar: AppBar(
            title: const Text('Comparador'),
            actions: [
              if (!wide)
                Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: TextButton.icon(
                    onPressed: _catalog == null
                        ? null
                        : () => _switchMobilePanel(!_mobileBasket),
                    icon: const Icon(Icons.shopping_basket_outlined),
                    label: Text(
                      _mobileBasket ? 'Productos' : 'Cesta (${basket.length})',
                    ),
                  ),
                ),
            ],
          ),
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1370),
                child: _body(
                  context,
                  wide: wide,
                  narrow: viewport.maxWidth < 480,
                ),
              ),
            ),
          ),
        );
      },
    ),
  );

  Widget _body(
    BuildContext context, {
    required bool wide,
    required bool narrow,
  }) {
    final catalog = _catalog;
    final basket = widget.journal.retailBasket;
    final published = catalog?.products ?? const <_RetailProduct>[];
    final products =
        {
            for (final item in _extraRetailProducts) item.id: item,
            for (final item in published) item.id: item,
            for (final item in widget.journal._customRetailProducts.values)
              item.id: item,
          }.values.toList()
          ..sort((a, b) => _normalize(a.name).compareTo(_normalize(b.name)));
    final selected = products
        .where((item) => basket.containsKey(item.id))
        .toList();
    final today = _dayKey(DateTime.now());
    final publishedPrices =
        catalog?.prices[today] ?? const <String, Map<String, double>>{};
    final stores = publishedPrices;
    final totals =
        [
          for (final store in _retailStores.entries)
            _RetailTotal(store.value, {
              for (final item in selected)
                item: stores[store.key]?[item.id] == null
                    ? null
                    : (stores[store.key]![item.id]! * basket[item.id]! * 100)
                          .round(),
            }),
        ]..sort((a, b) {
          if (a.complete != b.complete) return a.complete ? -1 : 1;
          if (!a.complete && a.covered != b.covered) {
            return b.covered.compareTo(a.covered);
          }
          if (a.complete && a.subtotal != b.subtotal) {
            return a.subtotal.compareTo(b.subtotal);
          }
          return a.store.compareTo(b.store);
        });
    final complete = totals.where((store) => store.complete).toList();
    final best = selected.isEmpty ? null : complete.firstOrNull;
    final catalogSection = _productCatalog(context, products);
    final basketSection = Material(
      color: const Color(0xFFF0F5ED),
      borderRadius: BorderRadius.circular(24),
      child: Padding(
        padding: EdgeInsets.all(narrow ? 14 : 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.shopping_basket_outlined, color: _sage),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Tu cesta',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                if (selected.isNotEmpty) Text('${selected.length} productos'),
              ],
            ),
            const SizedBox(height: 12),
            if (selected.isEmpty)
              const Text('Añade un producto para comparar precios.'),
            for (final item in selected)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: _ProductPhoto(item.id, size: 42),
                title: Text(item.name),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_productAmount(item, basket[item.id]!)),
                    _FoodNutritionTag(
                      item.name,
                      widget.journal,
                      liquid: item.unit == 'L',
                      productId: item.id,
                      productUnit: item.unit,
                    ),
                  ],
                ),
                onTap: () => _changeAmount(item),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'Editar cantidad de ${item.name}',
                      icon: const Icon(Icons.edit_outlined),
                      onPressed: () => _changeAmount(item),
                    ),
                    PopupMenuButton<bool>(
                      tooltip: 'Opciones de ${item.name}',
                      itemBuilder: (_) => const [
                        PopupMenuItem(
                          value: true,
                          child: Text('Precios y macros por tienda'),
                        ),
                        PopupMenuItem(
                          value: false,
                          child: Text('Quitar de la cesta'),
                        ),
                      ],
                      onSelected: (edit) {
                        if (edit) {
                          _editOffer(item);
                        } else {
                          _saveFoodData(
                            context,
                            () =>
                                widget.journal.setRetailQuantity(item.id, null),
                          );
                        }
                      },
                    ),
                  ],
                ),
              ),
            if (selected.isNotEmpty) ...[
              const Text(
                'Toca la cantidad para pesar. En el menú de cada producto puedes añadir su precio y etiqueta nutricional por tienda.',
              ),
              const SizedBox(height: 12),
              Text(
                'Por supermercado',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 6),
              if (totals.every((s) => s.covered == 0))
                const Text(
                  'No hay precios publicados hoy para estos alimentos.',
                ),
              for (final total in totals)
                _storeCard(total, stores, basket, best: identical(total, best)),
            ],
          ],
        ),
      ),
    );
    final priced = totals.where((s) => s.covered > 0).firstOrNull;
    return Column(
      children: [
        Expanded(
          child: ListView(
            controller: _scroll,
            padding: EdgeInsets.fromLTRB(
              narrow ? 16 : 30,
              8,
              narrow ? 16 : 30,
              30,
            ),
            children: [
              Container(
                padding: EdgeInsets.all(narrow ? 18 : 28),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(26),
                  gradient: const LinearGradient(
                    colors: [Color(0xFF294B3C), Color(0xFF457353)],
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Compara tu cesta',
                            style:
                                (narrow
                                        ? Theme.of(context)
                                              .textTheme
                                              .headlineSmall
                                        : Theme.of(context)
                                              .textTheme
                                              .headlineMedium)
                                    ?.copyWith(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w800,
                                    ),
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'Elige los productos y compara el total en cada supermercado.',
                            style: TextStyle(color: Color(0xFFE2EEE6)),
                          ),
                        ],
                      ),
                    ),
                    if (!narrow)
                      const Padding(
                        padding: EdgeInsets.only(left: 18),
                        child: _ProductPhoto('manzana', size: 74),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 12,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (catalog != null)
                    Chip(
                      avatar: const Icon(Icons.verified_outlined, size: 18),
                      label: Text(
                        publishedPrices.isEmpty
                            ? 'Sin precios verificados hoy'
                            : 'Comprobados el $today',
                      ),
                    ),
                  if (_canRefreshRetail)
                    OutlinedButton.icon(
                      onPressed: _loading || _updating ? null : _refresh,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Actualizar precios'),
                    ),
                ],
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: ActionChip(
                  avatar: const Icon(Icons.flag_outlined, size: 18),
                  label: Text(widget.journal.eatingPlan.label),
                  onPressed: () => showModalBottomSheet<void>(
                    context: context,
                    builder: (sheet) => SafeArea(
                      child: ListenableBuilder(
                        listenable: widget.journal,
                        builder: (_, _) => SingleChildScrollView(
                          padding: const EdgeInsets.all(14),
                          child: _PlanPicker(widget.journal),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              if (_loading || _updating) const LinearProgressIndicator(),
              if (_loadFailed)
                const Text('No se pudo abrir el catálogo de precios.'),
              if (_updateStatus != null) Text(_updateStatus!),
              const SizedBox(height: 16),
              if (catalog != null)
                if (wide)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: catalogSection),
                      const SizedBox(width: 24),
                      SizedBox(width: 365, child: basketSection),
                    ],
                  )
                else if (_mobileBasket)
                  basketSection
                else ...[
                  if (selected.isNotEmpty) ...[
                    Card(
                      color: const Color(0xFFE2EDE5),
                      child: ListTile(
                        leading: const Icon(Icons.shopping_basket_outlined),
                        title: Text(
                          best == null
                              ? 'Ver comparación'
                              : '${best.store} · ${_euros(best.subtotal)}',
                        ),
                        subtitle: Text(
                          best == null
                              ? 'Precios parciales disponibles'
                              : 'Cesta completa más barata',
                        ),
                        onTap: _showBasket,
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  catalogSection,
                ],
              const SizedBox(height: 16),
              const Text(
                'Precios publicados hoy. Pueden variar por zona. Imágenes orientativas.',
              ),
              Link(
                uri: Uri.https('chollosuper.com', '/datos'),
                builder: (_, open) => TextButton(
                  onPressed: open,
                  child: const Text('Ofertas publicadas · CholloSúper'),
                ),
              ),
              Link(
                uri: Uri.https('www.gadis.es', '/', {'centro': 'gadisc'}),
                builder: (_, open) => TextButton(
                  onPressed: open,
                  child: const Text('Ofertas oficiales · Gadis Galicia'),
                ),
              ),
              Link(
                uri: _retailCredit,
                target: LinkTarget.blank,
                builder: (context, followLink) => Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    onPressed: followLink,
                    child: const Text(
                      'Fuente: tuTándem, precios del súper (CC BY 4.0)',
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        Material(
          color: _sageLight,
          child: ListTile(
            leading: const Icon(Icons.shopping_basket_outlined),
            title: Text(
              best != null
                  ? 'Total · ${_euros(best.subtotal)}'
                  : priced != null
                  ? 'Subtotal · ${_euros(priced.subtotal)}'
                  : selected.isEmpty
                  ? 'Cesta vacía'
                  : 'Total pendiente de precios',
            ),
            subtitle: Text(
              priced == null
                  ? '${selected.length} productos'
                  : '${priced.store} · ${priced.covered}/${selected.length} productos con precio',
            ),
            onTap: wide ? null : _showBasket,
          ),
        ),
      ],
    );
  }

  Future<void> _addFood(List<_RetailProduct> products) async {
    final form = GlobalKey<FormState>();
    var name = '';
    var unit = 'kg';
    final food = await showDialog<_RetailProduct>(
      context: context,
      builder: (context) => AlertDialog(
        title: _groceryEditorTitle(
          context,
          'nuevo',
          'Nuevo alimento',
          'Añádelo a tu catálogo y a tu cesta',
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        scrollable: true,
        content: Form(
          key: form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                autofocus: true,
                maxLength: 70,
                decoration: const InputDecoration(
                  labelText: 'Nombre del alimento',
                  prefixIcon: Icon(Icons.edit_outlined),
                  border: OutlineInputBorder(),
                ),
                onChanged: (value) => name = value.trim(),
                validator: (_) {
                  if (_normalize(name).isEmpty) return 'Introduce el nombre';
                  if (products.any(
                    (item) => _normalize(item.name) == _normalize(name),
                  )) {
                    return 'Este alimento ya está en el catálogo';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                initialValue: unit,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Cómo se mide',
                  prefixIcon: Icon(Icons.straighten_outlined),
                  border: OutlineInputBorder(),
                ),
                items: const [
                  DropdownMenuItem(value: 'kg', child: Text('Peso (g o kg)')),
                  DropdownMenuItem(value: 'L', child: Text('Volumen (ml o L)')),
                  DropdownMenuItem(value: 'ud', child: Text('Unidades')),
                ],
                onChanged: (value) => unit = value!,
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
              if (form.currentState!.validate()) {
                Navigator.pop(
                  context,
                  _RetailProduct(
                    'propio-${DateTime.now().microsecondsSinceEpoch}',
                    name,
                    unit,
                  ),
                );
              }
            },
            child: const Text('Guardar alimento'),
          ),
        ],
      ),
    );
    if (food == null || !mounted) return;
    final saved = await _saveFoodData(
      context,
      () => widget.journal._addRetailProduct(food),
    );
    if (saved && mounted) _showBasket();
  }

  Widget _productCatalog(BuildContext context, List<_RetailProduct> products) {
    final visible = products.where(
      (product) => _normalize(product.name).contains(_normalize(_query)),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Productos',
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            TextButton.icon(
              onPressed: () => _addFood(products),
              icon: const Icon(Icons.add),
              label: const Text('Nuevo alimento'),
            ),
          ],
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _search,
          onChanged: (value) => setState(() => _query = value),
          decoration: InputDecoration(
            labelText: 'Buscar producto',
            suffixIcon: _query.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Borrar búsqueda',
                    onPressed: () {
                      _search.clear();
                      setState(() => _query = '');
                    },
                    icon: const Icon(Icons.close),
                  ),
            prefixIcon: const Icon(Icons.search),
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
          ),
        ),
        const SizedBox(height: 12),
        if (visible.isEmpty) const Text('No se encontraron productos.'),
        LayoutBuilder(
          builder: (context, space) {
            final columns = ((space.maxWidth + 12) / 158).floor().clamp(2, 5);
            final width = (space.maxWidth - (columns - 1) * 12) / columns;
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final item in visible)
                  SizedBox(width: width, child: _productCard(context, item)),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _productCard(BuildContext context, _RetailProduct item) {
    final quantity = widget.journal.retailBasket[item.id];
    final unit = switch (item.unit) {
      'kg' => 'Por kilo',
      'L' => 'Por litro',
      _ => 'Por unidad',
    };
    return Card(
      margin: EdgeInsets.zero,
      color: Colors.white,
      clipBehavior: Clip.antiAlias,
      elevation: 0,
      shape: RoundedRectangleBorder(
        side: const BorderSide(color: Color(0xFFDCE7DE)),
        borderRadius: BorderRadius.circular(18),
      ),
      child: InkWell(
        onTap: quantity == null
            ? () => _saveFoodData(
                context,
                () => widget.journal.setRetailQuantity(
                  item.id,
                  item.id == 'huevos' ? 6 : 1,
                ),
              )
            : () => _changeAmount(item),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            children: [
              Stack(
                alignment: Alignment.topRight,
                children: [
                  Center(child: _ProductPhoto(item.id, size: 88)),
                  IconButton(
                    tooltip: 'Elegir cantidad de ${item.name}',
                    onPressed: () => _changeAmount(item),
                    icon: const Icon(Icons.scale_outlined, size: 18),
                    style: IconButton.styleFrom(
                      backgroundColor: _sageLight,
                      foregroundColor: _ink,
                    ),
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              ),
              const SizedBox(height: 4),
              SizedBox(
                height: 46,
                child: Center(
                  child: Text(
                    item.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
              Text(item.id == 'huevos' ? 'Por docenas' : unit),
              _FoodNutritionTag(
                item.name,
                widget.journal,
                liquid: item.unit == 'L',
                productId: item.id,
                productUnit: item.unit,
              ),
              const SizedBox(height: 8),
              if (quantity == null)
                const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.add_circle_outline, size: 18),
                    SizedBox(width: 4),
                    Text('Añadir'),
                  ],
                )
              else
                Text(
                  '${_productAmount(item, quantity)} · Editar',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: _sage,
                    fontWeight: FontWeight.w700,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _storeCard(
    _RetailTotal total,
    Map<String, Map<String, double>> stores,
    Map<String, double> basket, {
    required bool best,
  }) {
    final store = _retailStores.entries
        .firstWhere((entry) => entry.value == total.store)
        .key;
    final prices = stores[store] ?? const <String, double>{};
    return Card(
      color: best ? const Color(0xFFDBEFDF) : Colors.white,
      child: ExpansionTile(
        leading: Icon(
          best ? Icons.check_circle_outline : Icons.storefront_outlined,
          color: _sage,
        ),
        title: Text(
          total.store,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          total.covered == 0
              ? 'Sin precios para esta cesta'
              : total.complete
              ? '${_euros(total.subtotal)} · cesta completa'
              : '${_euros(total.subtotal)} · parcial (${total.covered}/${total.lines.length})',
        ),
        children: [
          for (final line in total.lines.entries)
            _offerLine(
              context,
              line.key,
              line.value,
              prices[line.key.id],
              basket[line.key.id]!,
            ),
        ],
      ),
    );
  }

  Widget _offerLine(
    BuildContext context,
    _RetailProduct product,
    int? cents,
    double? unitPrice,
    double amount,
  ) {
    return ListTile(
      title: Text(product.name),
      subtitle: Text(
        [
          if (unitPrice == null)
            'Sin precio publicado'
          else
            '${_productAmount(product, amount)} · ${product.id == 'huevos' ? '${_euros(unitPrice * 1200)}/docena' : '${_euros(unitPrice * 100)}/${product.unit}'}',
        ].join('\n'),
      ),
      trailing: cents == null ? null : Text(_euros(cents)),
    );
  }
}

const _photoCells = {
  'aceite-girasol': 0,
  'aceite-oliva-virgen-extra': 0,
  'agua-mineral': 1,
  'arroz': 2,
  'atun-lata': 3,
  'cafe-molido': 4,
  'carne-picada': 5,
  'cebolla': 6,
  'galletas-maria': 7,
  'garbanzos-cocidos': 8,
  'jamon-cocido': 9,
  'leche-entera': 10,
  'leche-semidesnatada': 10,
  'lentejas': 11,
  'lomo-cerdo': 12,
  'macarrones': 13,
  'mantequilla': 14,
  'pan-molde': 15,
  'manzana': 16,
  'naranja': 17,
  'papel-higienico': 18,
  'patata': 19,
  'platano': 20,
  'queso': 21,
  'pechuga-pollo': 22,
  'tomate': 23,
  'tomate-frito': 23,
  'yogur-natural': 24,
};

const _freshPhotoCells = {
  'huevos': 0,
  'aguacate': 1,
  'almendras': 2,
  'arandanos': 3,
  'avena': 4,
  'bacalao': 5,
  'batata': 6,
  'bebida-avena': 7,
  'berenjena': 8,
  'brocoli': 9,
  'calabacin': 10,
  'champinones': 11,
  'chocolate-negro': 12,
  'espinacas': 13,
  'fresas': 14,
  'guisantes': 15,
  'hummus': 16,
  'judias-verdes': 17,
  'limon': 18,
  'nueces': 19,
  'salmon': 20,
  'tofu': 21,
  'uvas': 22,
  'zanahoria': 23,
  'zumo-naranja': 24,
};

class _ProductPhoto extends StatelessWidget {
  const _ProductPhoto(this.product, {required this.size});

  final String product;
  final double size;

  @override
  Widget build(BuildContext context) {
    final fresh = _freshPhotoCells[product];
    final cell = fresh ?? _photoCells[product];
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox.square(
        dimension: size,
        child: cell == null
            ? const ColoredBox(
                color: _sageLight,
                child: Icon(Icons.shopping_basket_outlined, color: _sage),
              )
            : OverflowBox(
                alignment: Alignment(cell % 5 / 2 - 1, cell ~/ 5 / 2 - 1),
                minWidth: size * 5,
                minHeight: size * 5,
                maxWidth: size * 5,
                maxHeight: size * 5,
                child: Image.asset(
                  fresh == null
                      ? 'assets/catalogo/productos.png'
                      : 'assets/catalogo/frescos.png',
                  fit: BoxFit.fill,
                  excludeFromSemantics: true,
                ),
              ),
      ),
    );
  }
}
