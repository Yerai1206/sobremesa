part of 'main.dart';

const _retailAsset = 'assets/tu-tandem-cesta-diaria.csv';
final _retailCredit = Uri.https('tutandem.es', '/datos');
const _retailStores = {
  'mercadona': 'Mercadona',
  'dia': 'Dia',
  'consum': 'Consum',
  'carrefour': 'Carrefour',
  'family-cash': 'Family Cash',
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

  static Future<_RetailCatalog> loadBundled() async {
    final bytes = await rootBundle.load(_retailAsset);
    return _RetailCatalog.parse(utf8.decode(
      bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
    ));
  }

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

typedef _RetailQuote = ({double unitPrice, String date, bool saved});

class RetailPricesPage extends StatefulWidget {
  const RetailPricesPage({
    super.key,
    required this.journal,
    this.embedded = false, this.onShopping,
    this.showRecommendations = false,
  });
  final FoodJournal journal;
  final bool embedded;
  final VoidCallback? onShopping;
  final bool showRecommendations;

  @override
  State<RetailPricesPage> createState() => _RetailPricesPageState();
}

class _RetailPricesPageState extends State<RetailPricesPage> {
  _RetailCatalog? _catalog;
  final _search = TextEditingController();
  final _scroll = ScrollController();
  String _query = '';
  int _productPage = 0;
  static const _pageSize = 32;
  final _importedProducts = <String,_RetailProduct>{};
  final _importedRows = <String,Map<String,dynamic>>{};
  final _productStores = <String,Set<String>>{};
  final _searchIndex = <String,String>{};
  void _indexStoreProducts(Map<String,List<Map<String,dynamic>>> catalog) {
    for(final entry in catalog.entries){
      final label = _retailStores[entry.key]!.split(' · ').first;
      for(final row in entry.value){
        final id = row['barcode'] == null ? 'mercadona-${row['id']}' : 'ean-${row['barcode']}';
        final item = _RetailProduct(id,row['name'],'ud');
        _importedProducts[id] = item;
        _importedRows[id] = row;
        (_productStores[id] ??= {}).add(label);
        _searchIndex[id] = _normalize([item.name,row['category'],row['brand'],..._productStores[id]!].whereType<String>().join(' '));
      }
    }
  }
  late String? _productTag = widget.showRecommendations ? 'Para mi etapa' : null;
  String? _productStore;
  EatingPlan? _recommendationStage;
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
      final bundled = await _RetailCatalog.loadBundled();
      _indexStoreProducts(await _loadStoreProducts());
      _RetailCatalog catalog = bundled;
      try {
        final prefs = await ProfilePreferences.getInstance();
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
            'Consulta terminada. Se han incorporado los precios encontrados.';
      });
    } catch (_) {
      if (mounted) {
        setState(
          () => _updateStatus = 'No se pudo actualizar. Se conservan los últimos precios disponibles.',
        );
      }
    } finally {
      if (mounted) setState(() => _updating = false);
    }
  }

  Future<void> _addImported(_RetailProduct product, {double? quantity}) async {
    final hit = _importedRows[product.id]!;
    final price = double.tryParse(hit['price']?.toString() ?? '');
    final basis = hit['basisLabel'];
    final offer = price != null && price > 0 && (basis == '/ud.' || basis == '/pack')
        ? RetailOffer('CSV Mercadona · ${hit['format']}', 1, (100*price).round(), hit['priceDate'], const [])
        : null;
    final saved = await _saveFoodData(context, () => widget.journal._addRetailProduct(product, offer: offer, quantity: quantity, store: hit['store'] ?? 'mercadona'));
    if(saved && mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${product.name} en tu cesta')));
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
      if (_importedRows.containsKey(product.id)) { await _addImported(product, quantity: value); return; }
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
        final wide = viewport.maxWidth >= 860;
        return _SectionPage(
          maxWidth: _TableStyle.page,
          appBar: AppBar(
            titleSpacing: viewport.maxWidth<480 ? 12 : widget.embedded ? 24 : 16,
            automaticallyImplyLeading: !widget.embedded,
            title: Text('Supermercados',style:Theme.of(context).textTheme.headlineSmall?.copyWith(fontSize:viewport.maxWidth<480?18:widget.embedded?32:24)),
            actions: [
              IconButton(
                tooltip: 'Comparar mi cesta',
                icon: const Icon(Icons.storefront_outlined),
                onPressed: () => _compareCurrentBasket(),
              ),
              if (!wide && viewport.maxWidth < 360)
                IconButton(tooltip:_mobileBasket?'Productos':'Cesta (${basket.length})',
                  onPressed:()=>_switchMobilePanel(!_mobileBasket),
                  icon:Icon(_mobileBasket?Icons.list:Icons.shopping_basket_outlined))
              else if (!wide)
                Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: TextButton.icon(
                    style:TextButton.styleFrom(padding:const EdgeInsets.symmetric(horizontal:8)),
                    onPressed: () => _switchMobilePanel(!_mobileBasket),
                    icon: const Icon(Icons.shopping_basket_outlined),
                    label: Text(
                      _mobileBasket ? 'Productos' : 'Cesta (${basket.length})',
                    ),
                  ),
                ),
            ],
          ),
          body: Column(children:[if(widget.onShopping!=null) Card(margin:EdgeInsets.symmetric(horizontal:viewport.maxWidth<480?16:24,vertical:8),child:ListTile(leading:const Icon(Icons.checklist), title:const Text('Listas y presupuesto'), trailing:const Icon(Icons.arrow_forward), onTap:widget.onShopping)), Expanded(child: SafeArea(
            child: _body(
              context,
              wide: wide,
              narrow: viewport.maxWidth < 480,
            ),
          ))]),
        );
      },
    ),
  );

  Widget _body(
    BuildContext context, {
    required bool wide,
    required bool narrow,
  }) {
    final (basket, products, selected, stores, totals) = _basketPricing();
    final complete = totals.where((store) => store.complete).toList();
    final best = selected.isEmpty ? null : complete.firstOrNull;
    final catalogProducts = [
      ...products.where((p)=>!_importedProducts.containsKey(p.id)),
      ..._importedProducts.values,
    ];
    final catalogSection = _productCatalog(context, [
      for (final product in catalogProducts)
        if (_productStore == null ||
            _packsById[product.id]?.store == _productStore || (_productStores[product.id]?.contains(_productStore) ?? false))
          product,
    ]);
    final basketSection = Material(
      color: _colors(context).surfaceContainerLow,
      shape: _TableStyle.panel.copyWith(side:BorderSide(color:_colors(context).outlineVariant)),
      child: Padding(
        padding: EdgeInsets.all(narrow ? 16 : 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.shopping_basket_outlined, color: _colors(context).primary),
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
            for (final item in selected) ...[
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: _ProductPhoto(item.id, size: 42),
                title: Text(item.name),
                subtitle: Text(_productAmount(item, basket[item.id]!)),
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
              Align(alignment:Alignment.centerLeft,child:_productNutrition(item)),
              const Divider(height:24),
            ],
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
                  'No hay precios disponibles para estos alimentos.',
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
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: ListView(
            controller: _scroll,
            padding: EdgeInsets.fromLTRB(
              narrow ? 16 : 24,
              8,
              narrow ? 16 : 24,
              30,
            ),
            children: [
              if (_loading || _updating) const LinearProgressIndicator(),
              if (_loadFailed) const Text('No se pudo abrir el catálogo de precios.'),
              if (_canRefreshRetail || selected.isNotEmpty)
                Wrap(alignment: WrapAlignment.end, crossAxisAlignment: WrapCrossAlignment.center, spacing: 8, children: [
                  if (_canRefreshRetail) Tooltip(message: _updateStatus ?? 'Consultar precios disponibles', child: TextButton.icon(
                    onPressed: _loading || _updating ? null : _refresh,
                    icon: const Icon(Icons.refresh, size:18), label: const Text('Actualizar precios'))),
                  if (selected.isNotEmpty && (wide || !_mobileBasket)) OutlinedButton.icon(
                    onPressed: _showBasket, icon: const Icon(Icons.shopping_basket_outlined, size:18),
                    label: Text(best == null ? 'Ver comparación' : '${best.store} · ${_euros(best.subtotal)}')),
                ]),
              if (_updateStatus != null && (_updating || _updateStatus!.contains('No se'))) Text(_updateStatus!),
              if (!wide && _mobileBasket) basketSection else catalogSection,
              const SizedBox(height: 16),
              const Text(
                'Importes orientativos calculados para las cantidades indicadas; el coste real puede ser mayor si compras envases completos. Los precios pueden estar desactualizados o variar por zona. Abre cada supermercado para consultar la fecha y el origen. Una comparación parcial no incluye los productos sin precio.',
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
              Link(uri: Uri.https('world.openfoodfacts.org', '/terms-of-use'),
                builder: (_, open) => TextButton(onPressed: open, child: const Text('Productos · Open Food Facts (ODbL)'))),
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
              )),
              if (wide)
                SizedBox(
                  width: 384,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(0, 8, 24, 8),
                    child: SingleChildScrollView(
                      primary: false,
                      child: basketSection,
                    ),
                  ),
                ),
            ],
          ),
        ),
        Material(
          color: _colors(context).primaryContainer,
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
                menuMaxHeight: 360,
                borderRadius: const BorderRadius.all(Radius.circular(16)),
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

  (
    Map<String, double>,
    List<_RetailProduct>,
    List<_RetailProduct>,
    Map<String, Map<String, _RetailQuote>>,
    List<_RetailTotal>,
  ) _basketPricing() {
    final catalog = _catalog;
    final basket = widget.journal.retailBasket;
    final published = catalog?.products ?? const <_RetailProduct>[];
    final products =
        {
            for (final item in _extraRetailProducts) item.id: item,
            for (final item in published) item.id: item,
            for (final entry in _packsById.entries)
              entry.key: _RetailProduct(entry.key, entry.value.name, 'ud'),
            for (final item in widget.journal._customRetailProducts.values)
              item.id: item,
          }.values.toList()
          ..sort((a, b) {
            final packOrder = (_packsById.containsKey(b.id) ? 1 : 0)
                .compareTo(_packsById.containsKey(a.id) ? 1 : 0);
            return packOrder == 0
                ? _normalize(a.name).compareTo(_normalize(b.name))
                : packOrder;
          });
    final selected = products
        .where((item) => basket.containsKey(item.id))
        .toList();
    final stores = <String, Map<String, _RetailQuote>>{};
    if (catalog != null) {
      for (final date in catalog.dates) {
        for (final store in catalog.prices[date]!.entries) {
          final quotes = stores.putIfAbsent(store.key, () => {});
          for (final item in store.value.entries) {
            if (!basket.containsKey(item.key)) continue;
            quotes.putIfAbsent(item.key, () => (
              unitPrice: item.value, date: date, saved: false,
            ));
          }
        }
      }
    }
    for (final store in _retailStores.keys) {
      final quotes = stores.putIfAbsent(store, () => {});
      for (final item in selected) {
        final offer = widget.journal.retailOffers['$store/${item.id}'];
        if (offer == null || !offer.packageSize.isFinite ||
            offer.packageSize <= 0 || offer.cents <= 0) continue;
        final published = quotes[item.id];
        if (published == null || offer.date.compareTo(published.date) >= 0) {
          quotes[item.id] = (
            unitPrice: offer.cents / (100 * offer.packageSize),
            date: offer.date,
            saved: true,
          );
        }
      }
    }
    final totals =
        [
          for (final store in _retailStores.entries)
            _RetailTotal(store.value, {
              for (final item in selected)
                item: _packsById.containsKey(item.id)
                    ? _packQuote(item.id, store.key, basket[item.id]!)?.cents
                    : stores[store.key]?[item.id] == null
                    ? null
                    : (stores[store.key]![item.id]!.unitPrice * basket[item.id]! * 100)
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
    return (basket, products, selected, stores, totals);
  }

  void _compareCurrentBasket() {
    final (basket, _, selected, prices, totals) = _basketPricing();
    final best = totals.where((total) => total.complete).firstOrNull;
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Comparar mi cesta'),
        content: SizedBox(
          width: 650,
          child: selected.isEmpty
              ? const Text('Añade productos a la cesta para ver la comparación.')
              : SingleChildScrollView(
                  child: Column(children: [
                    const Text('Incluye solo los productos seleccionados. Las alternativas pueden tener otra marca o formato.'),
                    for (final total in totals)
                      _storeCard(total, prices, basket, best: total == best),
                  ]),
                ),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cerrar'))],
      ),
    );
  }

  Widget _productCatalog(BuildContext context, List<_RetailProduct> products) {
    String category(_RetailProduct p) => _importedRows.containsKey(p.id) ? (_importedRows[p.id]!['category'] as String?)?.split(' > ').first ?? 'Otros productos' : _retailTag(p);
    final tags = products.map(category).toSet().toList()..sort();
    final search = _normalize(_query.trim());
    final stage = _recommendationStage ?? widget.journal.eatingPlan;
    final stageView = _productTag == 'Para mi etapa';
    final topView = _productTag == 'A+';
    final recommendations = <String, ({double score, String detail})>{};
    final visible = products.where((product) {
      final pack = _packsById[product.id];
      final tag = category(product);
      if (!(_searchIndex[product.id] ?? _normalize('${product.name} ${pack?.store ?? ''} $tag')).contains(search)) {
        return false;
      }
      if (topView) return pack != null && _packGrade(pack).$1 == 'A+';
      if (stageView) {
        if (pack == null) return false;
        final recommendation = _stageRecommendation(pack, stage);
        if (recommendation == null) return false;
        recommendations[product.id] = recommendation;
        return true;
      }
      return _productTag == null || _productTag == tag;
    }).toList();
    if (search.isEmpty && !stageView && !topView && visible.length > _pageSize) {
      final imported = visible.where((p)=>_importedRows.containsKey(p.id)).toList();
      final other = visible.where((p)=>!_importedRows.containsKey(p.id)).toList();
      visible.clear();
      for(var i=0;i<imported.length || i<other.length;i++){
        if(i<imported.length) visible.add(imported[i]);
        if(i<other.length) visible.add(other[i]);
      }
    }
    if(search.isNotEmpty){
      final exact = visible.where((p)=>_normalize(p.name)==search).toList();
      visible.removeWhere((p)=>_normalize(p.name)==search);
      visible.insertAll(0,exact);
    }
    final lastPage = visible.isEmpty ? 0 : (visible.length-1) ~/ _pageSize;
    final page = _productPage.clamp(0,lastPage);
    if (stageView) {
      visible.sort((a, b) => recommendations[b.id]!.score
          .compareTo(recommendations[a.id]!.score));
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text('Productos', style: Theme.of(context).textTheme.titleLarge),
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
          onChanged: (value) => setState(() { _query = value; _productPage = 0; }),
          decoration: InputDecoration(
            labelText: 'Buscar producto',
            suffixIcon: _query.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Borrar búsqueda',
                    onPressed: () {
                      _search.clear();
                      setState(() { _query = ''; _productPage = 0; });
                    },
                    icon: const Icon(Icons.close),
                  ),
            prefixIcon: const Icon(Icons.search),
            filled: true,
            fillColor: _colors(context).surfaceContainerLow,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
          ),
        ),
        const SizedBox(height: 12),
        LayoutBuilder(builder: (context, space) {
          final columns = space.maxWidth < 560 ? 1 : stageView && space.maxWidth >= 820 ? 3 : 2;
          final width = (space.maxWidth - 12 * (columns - 1)) / columns;
          Widget field(String label, String? value, List<String> options, String all, ValueChanged<String?> select) => SizedBox(width:width,
            child:DropdownButtonFormField<String>(
              menuMaxHeight: 360,
              borderRadius: const BorderRadius.all(Radius.circular(16)),
              key:ValueKey('$label/$value'),initialValue:value ?? '',isExpanded:true,
              decoration:InputDecoration(labelText:label,isDense:true,border:const OutlineInputBorder()),
              items:[DropdownMenuItem(value:'',child:Text(all)),for(final option in options) DropdownMenuItem(value:option,child:Text(option=='Para mi etapa'?'Recomendados para mi etapa':option,overflow:TextOverflow.ellipsis))],
              onChanged:(v)=>setState((){select(v==''?null:v);_productPage=0;})));
          return Wrap(spacing:12,runSpacing:12,children:[
            field('Supermercado',_productStore,['Mercadona','Consum','Masymas','Family Cash','Carrefour'],'Todos los supermercados',(v){
              _productStore=v;if(!stageView && !topView)_productTag=null;
            }),
            field('Categoría',_productTag,['A+','Para mi etapa',...tags],'Todas las categorías',(v)=>_productTag=v),
            if(stageView) SizedBox(width:width,child:DropdownButtonFormField<EatingPlan>(
              menuMaxHeight: 360,
              borderRadius: const BorderRadius.all(Radius.circular(16)),
              initialValue:stage,isExpanded:true,
              decoration:const InputDecoration(labelText:'Etapa de la recomendación',isDense:true,border:OutlineInputBorder()),
              items:[for(final option in EatingPlan.values) DropdownMenuItem(value:option,child:Text(option.label,overflow:TextOverflow.ellipsis))],
              onChanged:(v)=>setState((){_recommendationStage=v;_productPage=0;}))),
          ]);
        }),
        const SizedBox(height:16),
        Text('${visible.length} productos'),
        const SizedBox(height: 12),
        if (visible.isEmpty)
          Text(stageView
              ? 'No hay productos con datos suficientes para esta etapa y estos filtros. Prueba con Todos los supermercados.'
              : 'Prueba otra etiqueta o búsqueda.'),
        LayoutBuilder(
          builder: (context, space) {
            final columns = ((space.maxWidth + 12) / (180 * MediaQuery.textScalerOf(context).scale(1))).floor().clamp(1, 5);
            final products=visible.skip(page*_pageSize).take(_pageSize).toList();
            return Column(spacing:16,children:[
              for(int i=0;i<products.length;i+=columns)
                IntrinsicHeight(child:Row(spacing:16,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
                  for(final item in products.skip(i).take(columns))
                    Expanded(key:ValueKey(item.id),child:_productCard(context,item,recommendation:recommendations[item.id]?.detail)),
                  if(products.length-i<columns)
                    for(int j=products.length-i;j<columns;j++) const Expanded(child:SizedBox.shrink()),
                ])),
            ]);
          },
        ),
        if(lastPage>0) Row(mainAxisAlignment: MainAxisAlignment.center,children:[
          IconButton(tooltip:'Productos anteriores',onPressed:page==0?null:()=>setState(()=>_productPage=page-1),icon:const Icon(Icons.chevron_left)),
          Text('${page+1} de ${lastPage+1}'),
          IconButton(tooltip:'Más productos',onPressed:page==lastPage?null:()=>setState(()=>_productPage=page+1),icon:const Icon(Icons.chevron_right)),
        ]),      ],
    );
  }

  FoodNutrition? _packReference(_Pack pack) {
    final referenceName = switch (pack.group) {
      'Huevos M' || 'Huevos L' => 'huevo',
      'Arroz basmati' || 'Arroz redondo' => 'arroz',
      'Arroz integral' => 'arroz integral',
      'Almendra natural' => 'almendra',
      'Anacardos crudos' => 'anacardo',
      _ => switch (pack.name) {
        'Yogur natural Consum (4 × 125 g)' ||
        'Yogur natural Danone (8 × 120 g)' => 'yogur natural',
        'Yogur griego natural Danone (4 × 110 g)' => 'yogur griego',
        'Garbanzos cocidos Luengo' => 'garbanzos cocidos',
        'Lentejas pardinas cocidas Luengo' => 'lentejas cocidas',
        _ => null,
      },
    };
    return referenceName == null
        ? null
        : widget.journal.nutritionFor(referenceName, liquid: false);
  }

  ({double score, String detail})? _stageRecommendation(_Pack pack, EatingPlan stage) {
    final grade = _packGrade(pack).$1;
    if (grade == 'C' || grade == 'D') return null;
    final label = (_declaredPackNutrition[pack.name]?.values ?? pack.label ?? '')
        .toLowerCase()
        .replaceAll('í', 'i');
    double? read(RegExp pattern) {
      final value = pattern.firstMatch(label)?.group(1);
      return value == null ? null : double.tryParse(value.replaceAll(',', '.'));
    }
    final reference = _packReference(pack);
    final kcal = read(RegExp(r'(\d+(?:[,.]\d+)?)\s*kcal')) ?? reference?.kcal;
    final protein = read(RegExp(r'(\d+(?:[,.]\d+)?)\s*g\s*(?:de\s+)?proteina')) ?? reference?.protein;
    final fiber = read(RegExp(r'(\d+(?:[,.]\d+)?)\s*g\s*(?:de\s+)?fibra')) ?? reference?.fiber;
    final density = kcal != null && kcal > 0 && protein != null
        ? protein / kcal * 100
        : null;
    return switch (stage) {
      EatingPlan.balanced when grade == 'A+' || grade == 'A' =>
        (score: grade == 'A+' ? 2 : 1, detail: 'Nivel $grade · opción para mantenimiento'),
      EatingPlan.slowBulk when protein != null && protein >= 5 =>
        (score: protein, detail: '${_number(protein)} g de proteína por 100 ${_packIsLiquid(pack) ? 'ml' : 'g'}'),
      EatingPlan.fastBulk when kcal != null && kcal >= 150 =>
        (score: kcal, detail: '${_number(kcal)} kcal por 100 ${_packIsLiquid(pack) ? 'ml' : 'g'}'),
      EatingPlan.definition when density != null && density >= 5 =>
        (score: density, detail: '${_number(density)} g de proteína por 100 kcal'),
      EatingPlan.fatLoss when (density ?? 0) >= 5 || (fiber ?? 0) >= 3 =>
        (score: (density ?? 0) + (fiber ?? 0),
         detail: (fiber ?? 0) >= 3
             ? '${_number(fiber!)} g de fibra por 100 ${_packIsLiquid(pack) ? 'ml' : 'g'}'
             : '${_number(density!)} g de proteína por 100 kcal'),
      _ => null,
    };
  }

  Widget _productNutrition(_RetailProduct item) {
    final pack = _packsById[item.id];
    if (pack == null) {
      return _FoodNutritionTag(item.name, widget.journal,
        liquid: item.unit == 'L', productId: item.id, productUnit: item.unit);
    }
    final declared = _declaredPackNutrition[pack.name];
    final reference = _packReference(pack);
    final exact = declared?.values ?? pack.label;
    final (grade, reason) = _packGrade(pack);
    final estimated = exact == null;
    String format(double value) =>
        value.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '').replaceAll('.', ',');
    final estimate = reference == null ? null : [
      '${format(reference.kcal)} kcal',
      '${format(reference.protein)} g de proteína',
      '${format(reference.fiber)} g de fibra',
      '${format(reference.sugar)} g de azúcares',
      '${format(reference.saturated)} g de grasas saturadas',
      '${format(reference.salt)} g de sal',
    ].join('\n');
    final (background, foreground) = _nutritionColors(grade);
    return TextButton(
      style: TextButton.styleFrom(
        backgroundColor: background,
        foregroundColor: foreground,
        padding: const EdgeInsets.symmetric(horizontal: 8),
      ),
      child: Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(grade, style: const TextStyle(fontWeight: FontWeight.w900)),
          const SizedBox(width: 6),
          const Text('Nutrición'),
          if (estimated) const Padding(
            padding: EdgeInsets.only(left: 4),
            child: Tooltip(
              message: 'Valoración estimada',
              child: Icon(Icons.info_outline, size: 13),
            ),
          ),
        ],
      ),
      onPressed: () => showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(pack.name),
          scrollable: true,
          content: SizedBox(
            width: 420,
            child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Valoración nutricional',
                style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 10),
              Row(
                children: [
                  for (final letter in const ['A+', 'A', 'B', 'C', 'D'])
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: Semantics(
                          selected: letter == grade,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: _nutritionColors(letter).$1,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: letter == grade
                                    ? _nutritionColors(letter).$2
                                    : Colors.transparent,
                                width: 2,
                              ),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 9),
                              child: Text(
                                letter,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontWeight: FontWeight.w900,
                                  color: _nutritionColors(letter).$2,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Text('Nivel $grade · Escala orientativa de Sobremesa',
                style: const TextStyle(fontWeight: FontWeight.w700)),
              Text(reason),
              const Divider(height: 28),
              if (exact != null) ...[
                Text('Datos publicados por 100 ${_packIsLiquid(pack) ? 'ml' : 'g'}',
                  style: const TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
              ] else if (estimate != null) ...[
                const Text('Referencia CIQUAL por 100 g de un alimento similar',
                  style: TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
              ] else
                const Text('No hay valores verificados para este envase. Consulta el etiquetado en la ficha del producto.'),
              if (exact != null || estimate != null)
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    for (final value in (exact?.split(' · ') ?? estimate!.split('\n')))
                      Chip(label: Text(value)),
                  ],
                ),
              const SizedBox(height: 12),
              TextButton(
                onPressed: () => launchUrl(Uri.parse(declared?.source ?? pack.url),
                    mode: LaunchMode.externalApplication),
                child: Text(exact == null ? 'Ver ficha del producto' : 'Ver fuente nutricional'),
              ),
              _FoodNutritionTag(pack.name, widget.journal, store: pack.store,
                liquid: _packIsLiquid(pack)),
            ],
            )),
          actions: [TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cerrar'),
          )],
        ),
      ),
    );
  }

  Widget _productCard(BuildContext context, _RetailProduct item, {String? recommendation}) {
    final quantity = widget.journal.retailBasket[item.id];
    final pack = _packsById[item.id];
    final unit = switch (item.unit) {
      'kg' => 'Por kilo',
      'L' => 'Por litro',
      _ => 'Por unidad',
    };
    return Card(
      margin: EdgeInsets.zero,
      color: _colors(context).surfaceContainerLow,
      clipBehavior: Clip.antiAlias,
      elevation: 0,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: _colors(context).outlineVariant),
        borderRadius: BorderRadius.circular(16),
      ),
      child: InkWell(
        onTap: quantity == null
            ? _importedRows.containsKey(item.id) ? () => _addImported(item) : () => _saveFoodData(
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
                  Center(child: _importedRows.containsKey(item.id) ? SizedBox(height:72,child:Center(child:_marketImage(_importedRows[item.id]!))) : _ProductPhoto(item.id, size: 72)),
                  IconButton(
                    tooltip: 'Elegir cantidad de ${item.name}',
                    onPressed: () => _changeAmount(item),
                    icon: const Icon(Icons.scale_outlined, size: 18),
                    style: IconButton.styleFrom(
                      backgroundColor: _colors(context).primaryContainer,
                      foregroundColor: _colors(context).onSurface,
                    ),
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              ),
              const SizedBox(height: 4),
              SizedBox(
                height: MediaQuery.textScalerOf(context).scale(48),
                child: Center(
                  child: Text(
                    [item.name, _importedRows[item.id]?['format'] ?? _importedRows[item.id]?['brand']].whereType<String>().where((s)=>s.isNotEmpty).join(' · '),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
              if (_productStores[item.id] case final stores?) Text(stores.join(" · "),textAlign: TextAlign.center),
              if (_importedRows[item.id] case final row? when row['priceDate'] != null && row['price'] != '') Text('${row['price']} € ${row['basisLabel']} · ${row['priceDate']}', textAlign: TextAlign.center),
              Text(pack == null
                  ? (item.id == 'huevos' ? 'Por docenas' : unit)
                  : '${pack.store} · ${_packSize(pack)}',
                textAlign: TextAlign.center),
              if (pack != null)
                Text('${_euros(pack.cents)} / envase',
                  style: const TextStyle(fontWeight: FontWeight.w700)),
              if (pack != null)
                TextButton(
                  onPressed: () => launchUrl(Uri.parse(pack.url),
                      mode: LaunchMode.externalApplication),
                  child: const Text('Ver ficha'),
                ),
              _productNutrition(item),
              if (recommendation != null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Text(
                    recommendation,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(color: _colors(context).primary),
                  ),
                ),
              const Spacer(),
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
                  style: TextStyle(
                    color: _colors(context).primary,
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
    Map<String, Map<String, _RetailQuote>> stores,
    Map<String, double> basket, {
    required bool best,
  }) {
    final store = _retailStores.entries
        .firstWhere((entry) => entry.value == total.store)
        .key;
    final prices = stores[store] ?? const <String, _RetailQuote>{};
    return Card(
      color: best ? _colors(context).primaryContainer : _colors(context).surfaceContainerLow,
      child: ExpansionTile(
        leading: Icon(
          best ? Icons.check_circle_outline : Icons.storefront_outlined,
          color: _colors(context).primary,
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
            if (_packsById.containsKey(line.key.id))
              Builder(builder: (context) {
                final offer = _packQuote(line.key.id, store, basket[line.key.id]!);
                return ListTile(
                  title: Text(line.key.name),
                  subtitle: Text(offer == null
                      ? 'Sin envase equivalente con precio'
                      : '${offer.count} × ${offer.pack.name} · ${_packSize(offer.pack)}'
                        '\nNutrición ${_packGrade(offer.pack).$1} · orientativa'
                        '${offer.pack.label == null ? '' : '\nPor 100 ${_packIsLiquid(offer.pack) ? 'ml' : 'g'}: ${offer.pack.label}'}'),
                  trailing: offer == null ? null : Text(_euros(offer.cents)),
                );
              })
            else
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
    _RetailQuote? quote,
    double amount,
  ) {
    return ListTile(
      title: Text(product.name),
      subtitle: Text(
        [
          if (quote == null)
            'Sin precio disponible'
          else ...[
            '${_productAmount(product, amount)} · ${product.id == 'huevos' ? '${_euros(quote.unitPrice * 1200)}/docena' : '${_euros(quote.unitPrice * 100)}/${product.unit}'}',
            '${quote.saved ? 'Precio guardado' : 'Precio publicado'} · ${quote.date}',
          ],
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

typedef _Pack = ({
  String store, String group, String name, int size, int cents,
  String url, String? photo, String? label,
});

const _declaredPackNutrition = <String, ({String values, String source})>{
  'Ositos de Oro Haribo': (
    values: '343 kcal · 6,9 g de proteína · 77 g de hidratos · 46 g de azúcares · menos de 0,5 g de grasas · 0,1 g de saturadas · 0,07 g de sal',
    source: 'https://www.haribo.com/es-es/productos/haribo/ositos-de-oro',
  ),
  'Macarrón XL al bronce Gallo': (
    values: '344 kcal · 12 g de proteína · 68 g de hidratos · 3,5 g de azúcares · 2 g de grasas · 0,5 g de saturadas · 3 g de fibra · 0,03 g de sal',
    source: 'https://www.pastasgallo.es/productos/macarrones-xl/',
  ),
};

const _consumPhotos =
    'https://cdn-consum.aktiosdigitalservices.com/tol/consum/media/product/img/300x300/';

const _packs = <_Pack>[
  (store: 'Masymas', group: 'Bollería', name: 'Magdalenas Alteza', size: 350, cents: 149,
   url: 'https://www.supermasymasonline.com/buscador?q=alteza', photo: 'https://www.supermasymasonline.com/dw/image/v2/BGBS_PRD/on/demandware.static/-/Sites-masymas-master/default/dwc49a026f/images/master/0043008/0043008_1.jpg?sw=250&sh=250', label: null),
  (store: 'Mercadona', group: 'Pasta', name: 'Fideo cabello de ángel Hacendado', size: 500, cents: 85,
   url: 'https://www.nutriinfo.es/categorias/120-pasta-y-fideos', photo: 'https://prod-mercadona.imgix.net/images/66992393aeb518b19a12b4844845ac21.jpg?fit=crop&h=300&w=300', label: '361 kcal · 13 g de proteína · 1,5 g de grasa · 72 g de hidratos'),
  (store: 'Mercadona', group: 'Pasta', name: 'Fideo mediano Hacendado', size: 500, cents: 85,
   url: 'https://www.nutriinfo.es/categorias/120-pasta-y-fideos', photo: 'https://prod-mercadona.imgix.net/images/1af340d1ed092fc1cae6c712c683edfb.jpg?fit=crop&h=300&w=300', label: '361 kcal · 13 g de proteína · 1,5 g de grasa · 72 g de hidratos'),
  (store: 'Mercadona', group: 'Pasta', name: 'Fideuá Hacendado', size: 500, cents: 85,
   url: 'https://www.nutriinfo.es/categorias/120-pasta-y-fideos', photo: 'https://prod-mercadona.imgix.net/images/e5b402647751a7b60f87b4663bdc86e5.jpg?fit=crop&h=300&w=300', label: '361 kcal · 13 g de proteína · 1,5 g de grasa · 72 g de hidratos'),
  (store: 'Mercadona', group: 'Pasta', name: 'Hélices Hacendado', size: 500, cents: 85,
   url: 'https://www.nutriinfo.es/categorias/120-pasta-y-fideos', photo: 'https://prod-mercadona.imgix.net/images/79ed7d7cf622ae6b4798e2d91fcbf5ad.jpg?fit=crop&h=300&w=300', label: '361 kcal · 13 g de proteína · 1,5 g de grasa · 72 g de hidratos'),
  (store: 'Mercadona', group: 'Pasta', name: 'Macarrón fino Hacendado', size: 500, cents: 85,
   url: 'https://www.nutriinfo.es/categorias/120-pasta-y-fideos', photo: 'https://prod-mercadona.imgix.net/images/f846b6d8b9daffa2b61c4c115020d4dd.jpg?fit=crop&h=300&w=300', label: '361 kcal · 13 g de proteína · 1,5 g de grasa · 72 g de hidratos'),
  (store: 'Mercadona', group: 'Pasta', name: 'Macarrón grueso Hacendado', size: 500, cents: 95,
   url: 'https://www.nutriinfo.es/categorias/120-pasta-y-fideos', photo: 'https://prod-mercadona.imgix.net/images/9324831d28eecab4a1081c86a8f65786.jpg?fit=crop&h=300&w=300', label: '351 kcal · 13 g de proteína · 1,4 g de grasa · 70 g de hidratos'),
  (store: 'Mercadona', group: 'Pasta', name: 'Macarrón al huevo Hacendado', size: 500, cents: 150,
   url: 'https://www.nutriinfo.es/categorias/120-pasta-y-fideos', photo: 'https://prod-mercadona.imgix.net/images/a0fc33fa49ff80a6ddca3a72f81d0cc7.jpg?fit=crop&h=300&w=300', label: '357 kcal · 14 g de proteína · 2,7 g de grasa · 67 g de hidratos'),
  (store: 'Mercadona', group: 'Pasta', name: 'Macarrón rayado integral Hacendado', size: 500, cents: 120,
   url: 'https://www.nutriinfo.es/categorias/120-pasta-y-fideos', photo: 'https://prod-mercadona.imgix.net/images/231ef027d5b28f7040b3075da848399f.jpg?fit=crop&h=300&w=300', label: '345 kcal · 13,5 g de proteína · 2,4 g de grasa · 62 g de hidratos'),
  (store: 'Mercadona', group: 'Pasta', name: 'Nidos al huevo Hacendado', size: 500, cents: 150,
   url: 'https://www.nutriinfo.es/categorias/120-pasta-y-fideos', photo: 'https://prod-mercadona.imgix.net/images/8064cce95f23cceacd05a6fbec87ecb3.jpg?fit=crop&h=300&w=300', label: '357 kcal · 14 g de proteína · 2,7 g de grasa · 67 g de hidratos'),
  (store: 'Mercadona', group: 'Pasta', name: 'Noodles de arroz Hacendado', size: 200, cents: 140,
   url: 'https://www.nutriinfo.es/categorias/120-pasta-y-fideos', photo: 'https://prod-mercadona.imgix.net/images/d1fcf8864631d627cdb7218ad91744d1.jpg?fit=crop&h=300&w=300', label: '347 kcal · 5,3 g de proteína · 0,7 g de grasa · 79 g de hidratos'),
  (store: 'Mercadona', group: 'Pasta', name: 'Pajaritas vegetales Hacendado', size: 500, cents: 100,
   url: 'https://www.nutriinfo.es/categorias/120-pasta-y-fideos', photo: 'https://prod-mercadona.imgix.net/images/a6d6601980b0a80c5f5c5f9c1b3573e3.jpg?fit=crop&h=300&w=300', label: '347 kcal · 13 g de proteína · 1,5 g de grasa · 68 g de hidratos'),
  (store: 'Mercadona', group: 'Pasta', name: 'Pappardelle Hacendado', size: 450, cents: 150,
   url: 'https://www.nutriinfo.es/categorias/120-pasta-y-fideos', photo: 'https://prod-mercadona.imgix.net/images/b5b2e33f3970289213afbfe032271f24.jpg?fit=crop&h=300&w=300', label: '361 kcal · 13 g de proteína · 1,5 g de grasa · 72 g de hidratos'),
  (store: 'Mercadona', group: 'Pasta', name: 'Pasta estrellas Hacendado', size: 500, cents: 85,
   url: 'https://www.nutriinfo.es/categorias/120-pasta-y-fideos', photo: 'https://prod-mercadona.imgix.net/images/6c418320c51659907a16ff4f9192a2cf.jpeg?fit=crop&h=300&w=300', label: '361 kcal · 13 g de proteína · 1,5 g de grasa · 72 g de hidratos'),
  (store: 'Mercadona', group: 'Pasta', name: 'Pasta estrellas sin gluten Felicia', size: 500, cents: 205,
   url: 'https://www.nutriinfo.es/categorias/120-pasta-y-fideos', photo: 'https://prod-mercadona.imgix.net/images/46c851a9313511a601d36b186e914943.jpg?fit=crop&h=300&w=300', label: '341 kcal · 6,3 g de proteína · 2 g de grasa · 73 g de hidratos'),
  (store: 'Mercadona', group: 'Pasta', name: 'Hélices con vegetales Hacendado', size: 1000, cents: 160,
   url: 'https://www.nutriinfo.es/categorias/120-pasta-y-fideos', photo: 'https://prod-mercadona.imgix.net/images/f7dbfba2c9e49e650e691a683dddab0e.jpeg?fit=crop&h=300&w=300', label: '346 kcal · 13 g de proteína · 1,5 g de grasa · 68 g de hidratos'),
  (store: 'Mercadona', group: 'Almendra natural', name: 'Almendra natural Hacendado', size: 200, cents: 230,
   url: 'https://www.nutriinfo.es/producto/almendra-natural-hacendado-paquete', photo: 'https://6ohkevqa1oyyyppv.public.blob.vercel-storage.com/productos/34865/b0be61b365cd2b6090deafd0a6ad9e41-grande.jpg', label: '642 kcal · 25,2 g de proteína · 54,8 g de grasa · 5,9 g de hidratos'),
  (store: 'Mercadona', group: 'Frutos secos y semillas', name: 'Almendra tostada sin sal Hacendado con piel', size: 200, cents: 295,
   url: 'https://www.nutriinfo.es/producto/almendra-tostada-hacendado-0-sal-anadida-con-piel-paquete', photo: 'https://6ohkevqa1oyyyppv.public.blob.vercel-storage.com/productos/34014/b19ad0f34a30f8ee44e1ed4eafc7da3c-grande.jpg', label: '662 kcal · 23,1 g de proteína · 60,6 g de grasa'),
  (store: 'Mercadona', group: 'Frutos secos y semillas', name: 'Almendra tostada sin sal Hacendado pelada', size: 200, cents: 290,
   url: 'https://www.nutriinfo.es/producto/almendra-tostada-hacendado-0-sal-anadida-pelada-paquete', photo: 'https://6ohkevqa1oyyyppv.public.blob.vercel-storage.com/productos/17668/7dfed96a41cd56a3bb55376d8180bfdb-grande.jpg', label: '619 kcal · 23 g de proteína · 54 g de grasa · 6,9 g de hidratos'),
  (store: 'Mercadona', group: 'Frutos secos y semillas', name: 'Almendra tostada y salada Hacendado', size: 200, cents: 240,
   url: 'https://www.nutriinfo.es/producto/almendra-tostada-salada-hacendado-con-piel-paquete', photo: 'https://6ohkevqa1oyyyppv.public.blob.vercel-storage.com/productos/11960/43d5b21b2cbc97b548532678e85163c1-grande.jpg', label: '626 kcal · 22 g de proteína · 55 g de grasa · 4,3 g de hidratos'),
  (store: 'Mercadona', group: 'Anacardos crudos', name: 'Anacardo natural Hacendado', size: 200, cents: 270,
   url: 'https://www.nutriinfo.es/producto/anacardo-natural-hacendado-paquete', photo: 'https://6ohkevqa1oyyyppv.public.blob.vercel-storage.com/productos/23365/2ae6ffebda4166b4a4a860bf81c47378-grande.jpg', label: '604 kcal · 21,9 g de proteína · 48,2 g de grasa · 19 g de hidratos'),
  (store: 'Mercadona', group: 'Frutos secos y semillas', name: 'Anacardo tostado sin sal Hacendado', size: 200, cents: 270,
   url: 'https://www.nutriinfo.es/producto/anacardo-tostado-0-sal-anadida-hacendado-paquete', photo: 'https://6ohkevqa1oyyyppv.public.blob.vercel-storage.com/productos/52668/61ada9f5cbd177557f3a80b7f2593163-grande.jpg', label: '601 kcal · 21 g de proteína · 47 g de grasa · 21 g de hidratos'),
  (store: 'Mercadona', group: 'Frutos secos y semillas', name: 'Avellana tostada sin sal Hacendado', size: 200, cents: 385,
   url: 'https://www.nutriinfo.es/producto/avellana-tostada-hacendado-0-sal-anadida-paquete', photo: 'https://6ohkevqa1oyyyppv.public.blob.vercel-storage.com/productos/34025/7db587b3feda51c3ddca45fd3d5bc4d0-grande.jpg', label: '710 kcal · 18 g de proteína · 68 g de grasa · 3 g de hidratos'),
  (store: 'Mercadona', group: 'Frutos secos y semillas', name: 'Cacahuete frito con miel Hacendado', size: 200, cents: 165,
   url: 'https://www.nutriinfo.es/producto/cacahuete-frito-con-miel-hacendado-paquete', photo: 'https://6ohkevqa1oyyyppv.public.blob.vercel-storage.com/productos/34143/20cdbdad2299b5137ae62ab0be42c1d5-grande.jpg', label: '591 kcal · 21 g de proteína · 44 g de grasa · 25 g de hidratos'),
  (store: 'Mercadona', group: 'Frutos secos y semillas', name: 'Cacahuete frito con sal Hacendado', size: 250, cents: 90,
   url: 'https://www.nutriinfo.es/producto/cacahuete-frito-con-sal-hacendado-pelado-paquete', photo: 'https://6ohkevqa1oyyyppv.public.blob.vercel-storage.com/productos/34820/621404b6085cae9938997dd3f360b029-grande.jpg', label: '600 kcal · 23 g de proteína · 48,1 g de grasa · 14 g de hidratos'),
  (store: 'Mercadona', group: 'Frutos secos y semillas', name: 'Mezcla de semillas Hacendado', size: 200, cents: 146,
   url: 'https://www.nutriinfo.es/producto/mezcla-semillas-hacendado-paquete', photo: 'https://6ohkevqa1oyyyppv.public.blob.vercel-storage.com/productos/34963/728570b5546ae595419acbd4213c9f57-grande.jpg', label: '567 kcal · 20 g de proteína · 47 g de grasa · 5,7 g de hidratos'),
  (store: 'Mercadona', group: 'Frutos secos y semillas', name: 'Nuez de Brasil natural Hacendado', size: 200, cents: 350,
   url: 'https://www.nutriinfo.es/producto/nuez-brasil-natural-hacendado-paquete', photo: 'https://6ohkevqa1oyyyppv.public.blob.vercel-storage.com/productos/34236/f73efc85361a05e42008a997e5d62881-grande.jpg', label: '674 kcal · 17 g de proteína · 63 g de grasa · 5,1 g de hidratos'),
  (store: 'Mercadona', group: 'Frutos secos y semillas', name: 'Nuez natural Hacendado', size: 600, cents: 370,
   url: 'https://www.nutriinfo.es/producto/nuez-natural-hacendado-paquete', photo: 'https://6ohkevqa1oyyyppv.public.blob.vercel-storage.com/productos/34606/d1899ae163ff39ebd4f7f1896a0478a7-grande.jpg', label: '716 kcal · 17 g de proteína · 69,6 g de grasa · 2,2 g de hidratos'),
  (store: 'Masymas', group: 'Galletas', name: 'Galletas de chocolate Alteza', size: 500, cents: 130,
   url: 'https://www.supermasymasonline.com/alimentacion/desayuno--galletas-y-dulces/', photo: 'https://www.supermasymasonline.com/dw/image/v2/BGBS_PRD/on/demandware.static/-/Sites-masymas-master/default/dw8c4f1415/images/master/0009395/0009395_1.jpg?sw=250&sh=250', label: null),
  (store: 'Masymas', group: 'Galletas', name: 'Galletas tostadas Alteza (4 × 200 g)', size: 800, cents: 135,
   url: 'https://www.supermasymasonline.com/alimentacion/desayuno--galletas-y-dulces/', photo: 'https://www.supermasymasonline.com/dw/image/v2/BGBS_PRD/on/demandware.static/-/Sites-masymas-master/default/dw02f8e60a/images/master/0009618/0009618_1.jpg?sw=250&sh=250', label: null),
  (store: 'Masymas', group: 'Galletas', name: 'Galletas rellenas de chocolate Lotus Biscoff', size: 154, cents: 189,
   url: 'https://www.supermasymasonline.com/alimentacion/desayuno--galletas-y-dulces/', photo: 'https://www.supermasymasonline.com/dw/image/v2/BGBS_PRD/on/demandware.static/-/Sites-masymas-master/default/dw76b5ec61/images/master/0009047/0009047_1.jpg?sw=250&sh=250', label: null),
  (store: 'Masymas', group: 'Pan', name: 'Pan de molde blanco Bimbo', size: 460, cents: 249,
   url: 'https://www.supermasymasonline.com/alimentacion/desayuno--galletas-y-dulces/', photo: 'https://www.supermasymasonline.com/dw/image/v2/BGBS_PRD/on/demandware.static/-/Sites-masymas-master/default/dw0ee51d39/images/master/0043809/0043809_1.jpg?sw=250&sh=250', label: null),
  (store: 'Masymas', group: 'Pan', name: 'Pan de molde 15 cereales Alteza', size: 675, cents: 150,
   url: 'https://www.supermasymasonline.com/alimentacion/desayuno--galletas-y-dulces/', photo: 'https://www.supermasymasonline.com/dw/image/v2/BGBS_PRD/on/demandware.static/-/Sites-masymas-master/default/dw4ef0fe2e/images/master/0043910/0043910_1.jpg?sw=250&sh=250', label: null),
  (store: 'Masymas', group: 'Pan', name: 'Pan tostado Alteza (30 uds.)', size: 270, cents: 109,
   url: 'https://www.supermasymasonline.com/alimentacion/desayuno--galletas-y-dulces/', photo: 'https://www.supermasymasonline.com/dw/image/v2/BGBS_PRD/on/demandware.static/-/Sites-masymas-master/default/dw7fdeed7c/images/master/0009803/0009803_1.jpg?sw=250&sh=250', label: null),
  (store: 'Masymas', group: 'Chocolate', name: 'Chocolate Valor 82% con almendra', size: 250, cents: 690,
   url: 'https://www.supermasymasonline.com/alimentacion/desayuno--galletas-y-dulces/', photo: 'https://www.supermasymasonline.com/dw/image/v2/BGBS_PRD/on/demandware.static/-/Sites-masymas-master/default/dwfc760d1c/images/master/0008174/0008174_1.jpg?sw=250&sh=250', label: null),
  (store: 'Masymas', group: 'Cereales', name: 'Cereales Frosties Kellogg’s', size: 330, cents: 395,
   url: 'https://www.supermasymasonline.com/alimentacion/desayuno--galletas-y-dulces/', photo: 'https://www.supermasymasonline.com/dw/image/v2/BGBS_PRD/on/demandware.static/-/Sites-masymas-master/default/dw98fae6f6/images/master/0017001/0017001_1.jpg?sw=250&sh=250', label: null),
  (store: 'Masymas', group: 'Pescado', name: 'Colas de langostino al ajillo Aguinamar', size: 105, cents: 299,
   url: 'https://www.supermasymasonline.com/refrigerado-y-congelado/pescados-y-mariscos/', photo: 'https://www.supermasymasonline.com/dw/image/v2/BGBS_PRD/on/demandware.static/-/Sites-masymas-master/default/dw9f16a65e/images/master/0040423/0040423_1.jpg?sw=250&sh=250', label: null),
  (store: 'Masymas', group: 'Pescado', name: 'Boquerón en vinagre Rikisissimo', size: 80, cents: 165,
   url: 'https://www.supermasymasonline.com/refrigerado-y-congelado/pescados-y-mariscos/', photo: 'https://www.supermasymasonline.com/dw/image/v2/BGBS_PRD/on/demandware.static/-/Sites-masymas-master/default/dwb8104a68/images/master/0040477/0040477_1.jpg?sw=250&sh=250', label: null),
  (store: 'Masymas', group: 'Pescado', name: 'Anillos a la romana sin gluten Pescanova', size: 400, cents: 399,
   url: 'https://www.supermasymasonline.com/refrigerado-y-congelado/pescados-y-mariscos/', photo: 'https://www.supermasymasonline.com/dw/image/v2/BGBS_PRD/on/demandware.static/-/Sites-masymas-master/default/dwdeadaa94/images/master/0045272/0045272_1.jpg?sw=250&sh=250', label: null),
  (store: 'Masymas', group: 'Pescado', name: 'Calamar troceado Artiq', size: 350, cents: 395,
   url: 'https://www.supermasymasonline.com/refrigerado-y-congelado/pescados-y-mariscos/', photo: 'https://www.supermasymasonline.com/dw/image/v2/BGBS_PRD/on/demandware.static/-/Sites-masymas-master/default/dw33a9d3af/images/master/0045499/0045499_1.jpg?sw=250&sh=250', label: null),
  (store: 'Masymas', group: 'Pescado', name: 'Salmón ahumado Alteza', size: 100, cents: 370,
   url: 'https://www.supermasymasonline.com/refrigerado-y-congelado/pescados-y-mariscos/', photo: 'https://www.supermasymasonline.com/dw/image/v2/BGBS_PRD/on/demandware.static/-/Sites-masymas-master/default/dwff058028/images/master/0035806/0035806_1.jpg?sw=250&sh=250', label: null),
  (store: 'Masymas', group: 'Pescado', name: 'Palitos de surimi Rikisissimo', size: 300, cents: 169,
   url: 'https://www.supermasymasonline.com/refrigerado-y-congelado/pescados-y-mariscos/', photo: 'https://www.supermasymasonline.com/dw/image/v2/BGBS_PRD/on/demandware.static/-/Sites-masymas-master/default/dw31036c97/images/master/0040431/0040431_1.jpg?sw=250&sh=250', label: null),
  (store: 'Mercadona', group: 'Yogures', name: 'Yogur natural Hacendado', size: 750, cents: 100,
   url: 'https://www.nutriinfo.es/categorias/104-yogures-naturales-y-sabores', photo: 'https://prod-mercadona.imgix.net/images/0689561ce98dba5c0b3ad43e69be0f5f.jpg?w=300', label: '62 kcal · 3,7 g proteína · 3,4 g grasa · 4,1 g hidratos'),
  (store: 'Mercadona', group: 'Yogures', name: 'Yogur natural con azúcar de caña Hacendado', size: 750, cents: 105,
   url: 'https://www.nutriinfo.es/categorias/104-yogures-naturales-y-sabores', photo: 'https://prod-mercadona.imgix.net/images/ead686f6dd51a57d3e03cdde744912d0.jpg?w=300', label: '94 kcal · 3,3 g proteína · 3,8 g grasa · 11,6 g hidratos'),
  (store: 'Mercadona', group: 'Yogures', name: 'Yogur natural de cabra Hacendado', size: 500, cents: 210,
   url: 'https://www.nutriinfo.es/categorias/104-yogures-naturales-y-sabores', photo: 'https://prod-mercadona.imgix.net/images/e843fb916d43295d0796f91e9eaa9338.jpg?w=300', label: '73 kcal · 4,1 g proteína · 4,9 g grasa · 3 g hidratos'),
  (store: 'Mercadona', group: 'Yogures', name: 'Yogur sabor fresa Hacendado', size: 500, cents: 75,
   url: 'https://www.nutriinfo.es/categorias/104-yogures-naturales-y-sabores', photo: 'https://prod-mercadona.imgix.net/images/9fd16b7ce0bf00b78a4d84b44ddd1410.jpg?w=300', label: '76 kcal · 3,5 g proteína · 2,2 g grasa · 10,5 g hidratos'),
  (store: 'Mercadona', group: 'Yogures', name: 'Yogur sabor limón Hacendado', size: 500, cents: 75,
   url: 'https://www.nutriinfo.es/categorias/104-yogures-naturales-y-sabores', photo: 'https://prod-mercadona.imgix.net/images/c0979282d56bcf000db771295b59ab32.jpg?w=300', label: '76 kcal · 3,5 g proteína · 2,2 g grasa · 10,5 g hidratos'),
  (store: 'Mercadona', group: 'Yogures', name: 'Yogur con frutas Hacendado', size: 1000, cents: 200,
   url: 'https://www.nutriinfo.es/categorias/104-yogures-naturales-y-sabores', photo: 'https://prod-mercadona.imgix.net/images/04acf20f1191eb74c8a2e7c15c327e94.jpg?w=300', label: '91 kcal · 3,6 g proteína · 2,7 g grasa · 13,1 g hidratos'),
  (store: 'Mercadona', group: 'Legumbres', name: 'Garbanzo seco Hacendado', size: 1000, cents: 215,
   url: 'https://www.nutriinfo.es/categorias/801-garbanzos', photo: 'https://prod-mercadona.imgix.net/images/b917e6a5deaec485bc558150c129b2a1.jpg?w=300', label: '348 kcal · 18,6 g proteína · 6,1 g grasa · 47,5 g hidratos'),
  (store: 'Mercadona', group: 'Legumbres', name: 'Garbanzo lechoso andaluz Hacendado', size: 1000, cents: 250,
   url: 'https://www.nutriinfo.es/categorias/801-garbanzos', photo: 'https://prod-mercadona.imgix.net/images/2656519be58b65a23ab94cbd25329b3e.jpg?w=300', label: '354 kcal · 18,9 g proteína · 5,3 g grasa · 52 g hidratos'),
  (store: 'Mercadona', group: 'Legumbres', name: 'Garbanzo cocido Pedrosillano Hacendado', size: 400, cents: 90,
   url: 'https://www.nutriinfo.es/categorias/801-garbanzos', photo: 'https://prod-mercadona.imgix.net/images/d3a3751f303595a3ff36d87de9730597.jpg?w=300', label: '90 kcal · 5,5 g proteína · 2,2 g grasa · 9,5 g hidratos'),
  (store: 'Mercadona', group: 'Legumbres', name: 'Lenteja pardina Hacendado', size: 1000, cents: 175,
   url: 'https://www.nutriinfo.es/categorias/803-lentejas-y-otros', photo: 'https://prod-mercadona.imgix.net/images/80c08ddcd236321ea41242268903726b.jpg?w=300', label: '320 kcal · 24,5 g proteína · 1,2 g grasa · 48,1 g hidratos'),
  (store: 'Mercadona', group: 'Platos preparados', name: 'Canelones de carne Hacendado', size: 600, cents: 324,
   url: 'https://www.nutriinfo.es/producto/canelones-carne-hacendado-ultracongelados-caja', photo: 'https://6ohkevqa1oyyyppv.public.blob.vercel-storage.com/productos/86601/ef9d550d315fd697b4c8d117478a0fb0-grande.jpg', label: '144 kcal · 7,3 g proteína · 5,7 g grasa · 15 g hidratos'),
  (store: 'Mercadona', group: 'Platos preparados', name: 'Lasaña boloñesa Hacendado ultracongelada', size: 350, cents: 290,
   url: 'https://www.nutriinfo.es/producto/lasana-bolonesa-hacendado-ultracongelada-caja', photo: 'https://6ohkevqa1oyyyppv.public.blob.vercel-storage.com/productos/86597/48e415b4c7b108dba53576be1917ace9-grande.jpg', label: '154 kcal · 8,2 g proteína · 6,2 g grasa · 16 g hidratos'),
  (store: 'Mercadona', group: 'Platos preparados', name: 'Gnocchi de pollo y verduras Hacendado', size: 500, cents: 300,
   url: 'https://www.nutriinfo.es/producto/gnocchi-pollo-verduras-hacendado-ultracongelados-paquete', photo: 'https://6ohkevqa1oyyyppv.public.blob.vercel-storage.com/productos/61354/7bdda45e3b804697c2450020bbbda640-grande.jpg', label: '145 kcal · 9,8 g proteína · 4,4 g grasa · 15 g hidratos'),
  (store: 'Masymas', group: 'Pasta', name: 'Fideuá Alteza', size: 500, cents: 85,
   url: 'https://www.supermasymasonline.com/alimentacion/arroz--legumbres-y-pasta/', photo: 'https://www.supermasymasonline.com/dw/image/v2/BGBS_PRD/on/demandware.static/-/Sites-masymas-master/default/dwd827d711/images/master/0019024/0019024_1.jpg?sw=250&sh=250', label: null),
  (store: 'Masymas', group: 'Pasta', name: 'Macarrón rayado Alteza', size: 500, cents: 83,
   url: 'https://www.supermasymasonline.com/alimentacion/arroz--legumbres-y-pasta/', photo: 'https://www.supermasymasonline.com/dw/image/v2/BGBS_PRD/on/demandware.static/-/Sites-masymas-master/default/dw71cf75ed/images/master/0019221/0019221_1.jpg?sw=250&sh=250', label: null),
  (store: 'Masymas', group: 'Pasta', name: 'Plumas nº 6 Gallo', size: 400, cents: 100,
   url: 'https://www.supermasymasonline.com/alimentacion/arroz--legumbres-y-pasta/', photo: 'https://www.supermasymasonline.com/dw/image/v2/BGBS_PRD/on/demandware.static/-/Sites-masymas-master/default/dwf8c6795d/images/master/0019205/0019205_1.jpg?sw=250&sh=250', label: null),
  (store: 'Masymas', group: 'Pasta', name: 'Fideo cabellín Alteza', size: 500, cents: 85,
   url: 'https://www.supermasymasonline.com/alimentacion/arroz--legumbres-y-pasta/', photo: 'https://www.supermasymasonline.com/dw/image/v2/BGBS_PRD/on/demandware.static/-/Sites-masymas-master/default/dwd609e2f2/images/master/0019019/0019019_1.jpg?sw=250&sh=250', label: null),
  (store: 'Masymas', group: 'Pasta', name: 'Tallarín Alteza', size: 500, cents: 85,
   url: 'https://www.supermasymasonline.com/alimentacion/arroz--legumbres-y-pasta/', photo: 'https://www.supermasymasonline.com/dw/image/v2/BGBS_PRD/on/demandware.static/-/Sites-masymas-master/default/dwbcee73bb/images/master/0019317/0019317_1.jpg?sw=250&sh=250', label: null),
  (store: 'Masymas', group: 'Pasta', name: 'Pajaritas vegetales Gallo', size: 450, cents: 159,
   url: 'https://www.supermasymasonline.com/alimentacion/arroz--legumbres-y-pasta/', photo: 'https://www.supermasymasonline.com/dw/image/v2/BGBS_PRD/on/demandware.static/-/Sites-masymas-master/default/dw6712df14/images/master/0019433/0019433_1.jpg?sw=250&sh=250', label: null),
  (store: 'Masymas', group: 'Pasta', name: 'Espaguetis finos Gallo', size: 400, cents: 139,
   url: 'https://www.supermasymasonline.com/alimentacion/arroz--legumbres-y-pasta/', photo: 'https://www.supermasymasonline.com/dw/image/v2/BGBS_PRD/on/demandware.static/-/Sites-masymas-master/default/dw7c8944cc/images/master/0019323/0019323_1.jpg?sw=250&sh=250', label: null),
  (store: 'Masymas', group: 'Pasta', name: 'Espaguetis integrales Alteza', size: 500, cents: 120,
   url: 'https://www.supermasymasonline.com/alimentacion/arroz--legumbres-y-pasta/', photo: 'https://www.supermasymasonline.com/dw/image/v2/BGBS_PRD/on/demandware.static/-/Sites-masymas-master/default/dwa6210a1c/images/master/0019329/0019329_1.jpg?sw=250&sh=250', label: null),
  (store: 'Masymas', group: 'Legumbres', name: 'Lenteja pardina La Asturiana', size: 1000, cents: 489,
   url: 'https://www.supermasymasonline.com/alimentacion/arroz--legumbres-y-pasta/', photo: 'https://www.supermasymasonline.com/dw/image/v2/BGBS_PRD/on/demandware.static/-/Sites-masymas-master/default/dw4d264890/images/master/0013401/0013401_1.jpg?sw=250&sh=250', label: null),
  (store: 'Masymas', group: 'Legumbres', name: 'Frijol negro El Maragato', size: 1000, cents: 245,
   url: 'https://www.supermasymasonline.com/alimentacion/arroz--legumbres-y-pasta/', photo: 'https://www.supermasymasonline.com/dw/image/v2/BGBS_PRD/on/demandware.static/-/Sites-masymas-master/default/dwca5f83e4/images/master/0013112/0013112_1.jpg?sw=250&sh=250', label: null),
  (store: 'Masymas', group: 'Arroz redondo', name: 'Arroz redondo SOS', size: 1000, cents: 187,
   url: 'https://www.supermasymasonline.com/alimentacion/arroz--legumbres-y-pasta/', photo: 'https://www.supermasymasonline.com/dw/image/v2/BGBS_PRD/on/demandware.static/-/Sites-masymas-master/default/dwb5a9b333/images/master/0013707/0013707_1.jpg?sw=250&sh=250', label: null),
  (store: 'Masymas', group: 'Arroz vaporizado', name: 'Arroz vaporizado Alteza', size: 1000, cents: 155,
   url: 'https://www.supermasymasonline.com/alimentacion/arroz--legumbres-y-pasta/', photo: 'https://www.supermasymasonline.com/dw/image/v2/BGBS_PRD/on/demandware.static/-/Sites-masymas-master/default/dwbd172739/images/master/0013816/0013816_1.jpg?sw=250&sh=250', label: null),
  (store: 'Masymas', group: 'Arroz largo', name: 'Arroz largo Alteza', size: 1000, cents: 120,
   url: 'https://www.supermasymasonline.com/alimentacion/arroz--legumbres-y-pasta/', photo: 'https://www.supermasymasonline.com/dw/image/v2/BGBS_PRD/on/demandware.static/-/Sites-masymas-master/default/dwf3a08b4f/images/master/0013808/0013808_1.jpg?sw=250&sh=250', label: null),
  (store: 'Masymas', group: 'Galletas', name: 'Digestive Alteza', size: 400, cents: 99,
   url: 'https://www.supermasymasonline.com/buscador?q=alteza', photo: 'https://www.supermasymasonline.com/dw/image/v2/BGBS_PRD/on/demandware.static/-/Sites-masymas-master/default/dwf0b3ff49/images/master/0009243/0009243_1.jpg?sw=250&sh=250', label: null),
  (store: 'Masymas', group: 'Golosinas', name: 'Nubes Alteza', size: 150, cents: 100,
   url: 'https://www.supermasymasonline.com/buscador?q=alteza', photo: 'https://www.supermasymasonline.com/dw/image/v2/BGBS_PRD/on/demandware.static/-/Sites-masymas-master/default/dw7fb22e63/images/master/0011306/0011306_1.jpg?sw=250&sh=250', label: null),
  (store: 'Masymas', group: 'Pan', name: 'Colines Alteza', size: 250, cents: 80,
   url: 'https://www.supermasymasonline.com/buscador?q=alteza', photo: 'https://www.supermasymasonline.com/dw/image/v2/BGBS_PRD/on/demandware.static/-/Sites-masymas-master/default/dwe285c659/images/master/0009915/0009915_1.jpg?sw=250&sh=250', label: null),
  (store: 'Masymas', group: 'Platos preparados', name: 'Fabada Alteza', size: 430, cents: 145,
   url: 'https://www.supermasymasonline.com/buscador?q=alteza', photo: 'https://www.supermasymasonline.com/dw/image/v2/BGBS_PRD/on/demandware.static/-/Sites-masymas-master/default/dw766fcca1/images/master/0012404/0012404_1.jpg?sw=250&sh=250', label: null),
  (store: 'Masymas', group: 'Leche', name: 'Leche entera Alteza', size: 1000, cents: 98,
   url: 'https://www.supermasymasonline.com/leche-alteza-entera-1l/0028302.html', photo: 'https://www.supermasymasonline.com/dw/image/v2/BGBS_PRD/on/demandware.static/-/Sites-masymas-master/default/dwd9db6578/images/master/0028302/0028302_1.jpg?sh=500&sw=500', label: '63 kcal · 3 g proteína · 3,6 g grasa · 2,5 g saturadas · 4,7 g azúcares · 0,1 g sal'),
  (store: 'Masymas', group: 'Leche', name: 'Leche semidesnatada Alteza', size: 1000, cents: 86,
   url: 'https://www.supermasymasonline.com/leche-alteza-semidesnatada-1l/0028303.html', photo: 'https://www.supermasymasonline.com/dw/image/v2/BGBS_PRD/on/demandware.static/-/Sites-masymas-master/default/dw18ba5411/images/master/0028303/0028303_1.jpg?sh=500&sw=500', label: null),
  (store: 'Masymas', group: 'Leche', name: 'Leche desnatada Alteza', size: 1000, cents: 84,
   url: 'https://www.supermasymasonline.com/leche-alteza-desnatada-1l/0028304.html', photo: 'https://www.supermasymasonline.com/dw/image/v2/BGBS_PRD/on/demandware.static/-/Sites-masymas-master/default/dw0111d6db/images/master/0028304/0028304_1.jpg?sh=500&sw=500', label: null),
  (store: 'Consum', group: 'Aceites y vinagres', name: 'Aceite de girasol Koipesol', size: 1000, cents: 295,
   url: 'https://tienda.consum.es/es/brand/koipesol', photo: '${_consumPhotos}7371680_001.jpg', label: null),
  (store: 'Consum', group: 'Aceites y vinagres', name: 'Aceite de girasol para fritos Koipesol', size: 1000, cents: 325,
   url: 'https://tienda.consum.es/es/brand/koipesol', photo: '${_consumPhotos}7454267_001.jpg', label: null),
  (store: 'Consum', group: 'Aceites y vinagres', name: 'Vinagre de manzana ecológico Consum', size: 500, cents: 199,
   url: 'https://tienda.consum.es/es/c/despensa/conservas-aceites-y-condimentos/aceite-vinagre/1526?page=2', photo: '${_consumPhotos}7322191_001.jpg', label: null),
  (store: 'Consum', group: 'Aceites y vinagres', name: 'Vinagre balsámico de Módena Borges', size: 250, cents: 239,
   url: 'https://tienda.consum.es/es/c/despensa/conservas-aceites-y-condimentos/aceite-vinagre/1526?page=2', photo: '${_consumPhotos}7359651_001.jpg', label: null),
  (store: 'Consum', group: 'Aceites y vinagres', name: 'Aceite de aguacate Albert', size: 250, cents: 235,
   url: 'https://tienda.consum.es/es/c/despensa/conservas-aceites-y-condimentos/aceite-vinagre/1526?page=2', photo: '${_consumPhotos}7327146_001.jpg', label: null),
  (store: 'Consum', group: 'Pasta', name: 'Espaguetis finos Gallo', size: 400, cents: 139,
   url: 'https://tienda.consum.es/es/brand/gallo', photo: '${_consumPhotos}7212483_001.jpg', label: null),
  (store: 'Consum', group: 'Pasta', name: 'Maccheroni al huevo Gallo', size: 450, cents: 189,
   url: 'https://tienda.consum.es/es/brand/gallo', photo: '${_consumPhotos}361873_001.jpg', label: null),
  (store: 'Consum', group: 'Pasta', name: 'Spaghettini al huevo Gallo', size: 450, cents: 189,
   url: 'https://tienda.consum.es/es/brand/gallo', photo: '${_consumPhotos}361832_001.jpg', label: null),
  (store: 'Consum', group: 'Pasta', name: 'Plumas de pasta fina Gallo', size: 400, cents: 139,
   url: 'https://tienda.consum.es/es/brand/gallo', photo: '${_consumPhotos}7246622_001.jpg', label: null),
  (store: 'Consum', group: 'Pasta', name: 'Hélices con vegetales Gallo', size: 400, cents: 159,
   url: 'https://tienda.consum.es/es/brand/gallo', photo: '${_consumPhotos}7217198_001.jpg', label: null),
  (store: 'Consum', group: 'Pasta', name: 'Pajaritas vegetales Gallo', size: 450, cents: 159,
   url: 'https://tienda.consum.es/es/brand/gallo', photo: '${_consumPhotos}7217193_001.jpg', label: null),
  (store: 'Consum', group: 'Pasta', name: 'Cuscús mediano Gallo', size: 500, cents: 200,
   url: 'https://tienda.consum.es/es/brand/gallo', photo: '${_consumPhotos}5535125_001.jpg', label: null),
  (store: 'Consum', group: 'Pasta', name: 'Macarrón XL al bronce Gallo', size: 450, cents: 140,
   url: 'https://tienda.consum.es/es/brand/gallo?page=3&showProducts=true', photo: '${_consumPhotos}7456197_001.jpg', label: null),
  (store: 'Consum', group: 'Pasta', name: 'Fideos nº 1 Gallo', size: 400, cents: 115,
   url: 'https://tienda.consum.es/es/brand/gallo?page=3&showProducts=true', photo: '${_consumPhotos}7472157_001.jpg', label: null),
  (store: 'Consum', group: 'Pasta', name: 'Espaguetis nº 3 Gallo', size: 1000, cents: 199,
   url: 'https://tienda.consum.es/es/brand/gallo?page=3&showProducts=true', photo: '${_consumPhotos}7471527_001.jpg', label: null),
  (store: 'Consum', group: 'Pasta', name: 'Tallarines Gallo', size: 400, cents: 115,
   url: 'https://tienda.consum.es/es/brand/gallo?page=3&showProducts=true', photo: '${_consumPhotos}7472173_001.jpg', label: null),
  (store: 'Consum', group: 'Harinas', name: 'Harina de trigo Gallo', size: 1000, cents: 145,
   url: 'https://tienda.consum.es/es/brand/gallo', photo: '${_consumPhotos}170316_001.jpg', label: null),
  (store: 'Consum', group: 'Harinas', name: 'Harina de fuerza Gallo', size: 1000, cents: 185,
   url: 'https://tienda.consum.es/es/brand/gallo', photo: '${_consumPhotos}7243723_001.jpg', label: null),
  (store: 'Consum', group: 'Harinas', name: 'Harina integral Gallo', size: 1000, cents: 170,
   url: 'https://tienda.consum.es/es/brand/gallo', photo: '${_consumPhotos}7310613_001.jpg', label: null),
  (store: 'Consum', group: 'Harinas', name: 'Harina sin gluten Gallo', size: 500, cents: 305,
   url: 'https://tienda.consum.es/es/brand/gallo', photo: '${_consumPhotos}7231355_001.jpg', label: null),
  (store: 'Consum', group: 'Legumbres', name: 'Garbanzos cocidos Luengo', size: 400, cents: 130,
   url: 'https://tienda.consum.es/es/brand/luengo', photo: '${_consumPhotos}7042364_001.jpg', label: null),
  (store: 'Consum', group: 'Legumbres', name: 'Garbanzos cocidos Luengo', size: 200, cents: 89,
   url: 'https://tienda.consum.es/es/brand/luengo', photo: '${_consumPhotos}7466436_001.jpg', label: null),
  (store: 'Consum', group: 'Legumbres', name: 'Lentejas pardinas cocidas Luengo', size: 400, cents: 130,
   url: 'https://tienda.consum.es/es/brand/luengo', photo: '${_consumPhotos}7042000_001.jpg', label: null),
  (store: 'Consum', group: 'Legumbres', name: 'Lentejas pardinas secas Luengo', size: 500, cents: 205,
   url: 'https://tienda.consum.es/es/brand/luengo', photo: '${_consumPhotos}7022460_001.jpg', label: null),
  (store: 'Consum', group: 'Legumbres', name: 'Alubias blancas cocidas Luengo', size: 400, cents: 130,
   url: 'https://tienda.consum.es/es/brand/luengo', photo: '${_consumPhotos}7042369_001.jpg', label: null),
  (store: 'Consum', group: 'Legumbres', name: 'Alubias pintas cocidas Luengo', size: 400, cents: 159,
   url: 'https://tienda.consum.es/es/brand/luengo', photo: '${_consumPhotos}7012565_001.jpg', label: null),
  (store: 'Consum', group: 'Legumbres', name: 'Alubias rojas cocidas Luengo', size: 400, cents: 159,
   url: 'https://tienda.consum.es/es/brand/luengo', photo: '${_consumPhotos}7022473_001.jpg', label: null),
  (store: 'Consum', group: 'Legumbres', name: 'Alubias negras secas Luengo', size: 500, cents: 155,
   url: 'https://tienda.consum.es/es/brand/luengo', photo: '${_consumPhotos}7419141_001.jpg', label: null),
  (store: 'Consum', group: 'Verduras congeladas', name: 'Cebolla troceada congelada Consum', size: 400, cents: 102,
   url: 'https://tienda.consum.es/es/c/congelados/frutas-verduras/2514?showProducts=true', photo: '${_consumPhotos}7219491_001.jpg', label: null),
  (store: 'Consum', group: 'Verduras congeladas', name: 'Alcachofas troceadas congeladas Consum', size: 400, cents: 265,
   url: 'https://tienda.consum.es/es/c/congelados/frutas-verduras/2514?showProducts=true', photo: '${_consumPhotos}7219504_001.jpg', label: null),
  (store: 'Consum', group: 'Verduras congeladas', name: 'Guisantes finos congelados Consum', size: 1000, cents: 178,
   url: 'https://tienda.consum.es/es/c/congelados/frutas-verduras/2514?showProducts=true', photo: '${_consumPhotos}7219512_001.jpg', label: null),
  (store: 'Consum', group: 'Verduras congeladas', name: 'Judías verdes planas congeladas Consum', size: 1000, cents: 149,
   url: 'https://tienda.consum.es/es/c/congelados/frutas-verduras/2514?showProducts=true', photo: '${_consumPhotos}7220643_001.jpg', label: null),
  (store: 'Consum', group: 'Verduras congeladas', name: 'Judías verdes finas congeladas Consum', size: 1000, cents: 149,
   url: 'https://tienda.consum.es/es/c/congelados/frutas-verduras/2514?showProducts=true', photo: '${_consumPhotos}7220648_001.jpg', label: null),
  (store: 'Consum', group: 'Verduras congeladas', name: 'Espinacas cortadas congeladas Consum', size: 400, cents: 105,
   url: 'https://tienda.consum.es/es/c/congelados/frutas-verduras/2514?showProducts=true', photo: '${_consumPhotos}7220650_001.jpg', label: null),
  (store: 'Consum', group: 'Golosinas', name: 'Ositos de Oro Haribo', size: 100, cents: 119,
   url: 'https://tienda.consum.es/es/brand/haribo', photo: '${_consumPhotos}7357879_001.jpg', label: null),
  (store: 'Consum', group: 'Golosinas', name: 'Favoritos Azúcar Haribo', size: 90, cents: 119,
   url: 'https://tienda.consum.es/es/brand/haribo', photo: '${_consumPhotos}7357882_001.jpg', label: null),
  (store: 'Consum', group: 'Golosinas', name: 'Regaliz Red & White Haribo', size: 90, cents: 119,
   url: 'https://tienda.consum.es/es/brand/haribo', photo: '${_consumPhotos}7357895_001.jpg', label: null),
  (store: 'Consum', group: 'Golosinas', name: 'Favoritos Pica Haribo', size: 90, cents: 119,
   url: 'https://tienda.consum.es/es/brand/haribo', photo: '${_consumPhotos}7357908_001.jpg', label: null),
  (store: 'Consum', group: 'Golosinas', name: 'Fresones Haribo', size: 100, cents: 119,
   url: 'https://tienda.consum.es/es/brand/haribo', photo: '${_consumPhotos}7357924_001.jpg', label: null),
  (store: 'Consum', group: 'Golosinas', name: 'Happy Cherries Haribo', size: 100, cents: 119,
   url: 'https://tienda.consum.es/es/brand/haribo', photo: '${_consumPhotos}7357999_001.jpg', label: null),
  (store: 'Consum', group: 'Golosinas', name: 'Tropifrutti Haribo', size: 100, cents: 119,
   url: 'https://tienda.consum.es/es/brand/haribo', photo: '${_consumPhotos}7358013_001.jpg', label: null),
  (store: 'Consum', group: 'Golosinas', name: 'Favoritos Azúcar Haribo', size: 500, cents: 499,
   url: 'https://tienda.consum.es/es/brand/haribo', photo: '${_consumPhotos}7358039_001.jpg', label: null),
  (store: 'Consum', group: 'Golosinas', name: 'Mega-Roulette Haribo', size: 45, cents: 95,
   url: 'https://tienda.consum.es/es/brand/haribo', photo: '${_consumPhotos}7434389_001.jpg', label: null),
  (store: 'Consum', group: 'Golosinas', name: 'Ositos Pica de Oro Haribo', size: 100, cents: 119,
   url: 'https://tienda.consum.es/es/brand/haribo', photo: '${_consumPhotos}7471084_001.jpg', label: null),
  (store: 'Consum', group: 'Galletas', name: 'Flakes La Leche Cuétara', size: 480, cents: 389,
   url: 'https://tienda.consum.es/es/brand/cuetara', photo: '${_consumPhotos}7467389_001.jpg', label: null),
  (store: 'Consum', group: 'Galletas', name: 'Flakes Kikiriki Cuétara', size: 575, cents: 389,
   url: 'https://tienda.consum.es/es/brand/cuetara', photo: '${_consumPhotos}7489248_001.jpg', label: null),
  (store: 'Consum', group: 'Galletas', name: 'Choco Flakes Cuétara', size: 520, cents: 389,
   url: 'https://tienda.consum.es/es/brand/cuetara', photo: '${_consumPhotos}7204431_001.jpg', label: null),
  (store: 'Consum', group: 'Galletas', name: 'Tosta Rica Cuétara', size: 570, cents: 295,
   url: 'https://tienda.consum.es/es/brand/cuetara', photo: '${_consumPhotos}7220809_001.jpg', label: null),
  (store: 'Consum', group: 'Galletas', name: 'Campurrianas Cuétara', size: 466, cents: 299,
   url: 'https://tienda.consum.es/es/brand/cuetara', photo: '${_consumPhotos}7216435_001.jpg', label: null),
  (store: 'Consum', group: 'Galletas', name: 'Surtido de galletas Cuétara', size: 420, cents: 560,
   url: 'https://tienda.consum.es/es/brand/cuetara', photo: '${_consumPhotos}7296148_001.jpg', label: null),
  (store: 'Consum', group: 'Galletas', name: 'Tosta Rica Cuétara', size: 760, cents: 399,
   url: 'https://tienda.consum.es/es/brand/cuetara', photo: '${_consumPhotos}7417376_001.jpg', label: null),
  (store: 'Consum', group: 'Galletas', name: 'Tosta Rica Oceanix Cuétara', size: 400, cents: 399,
   url: 'https://tienda.consum.es/es/brand/cuetara', photo: '${_consumPhotos}7417780_001.jpg', label: null),
  (store: 'Consum', group: 'Galletas', name: 'Napolitanas Cuétara', size: 426, cents: 279,
   url: 'https://tienda.consum.es/es/brand/cuetara', photo: '${_consumPhotos}7423168_001.jpg', label: null),
  (store: 'Consum', group: 'Galletas', name: 'María Oro Cuétara', size: 600, cents: 339,
   url: 'https://tienda.consum.es/es/brand/cuetara', photo: '${_consumPhotos}7448496_001.jpg', label: null),
  (store: 'Consum', group: 'Galletas', name: 'Galletas saladas Krit Cuétara', size: 200, cents: 195,
   url: 'https://tienda.consum.es/es/brand/cuetara', photo: '${_consumPhotos}7443679_001.jpg', label: null),
  (store: 'Consum', group: 'Yogures', name: 'Yogur griego natural Danone (4 × 110 g)', size: 440, cents: 149,
   url: 'https://tienda.consum.es/es/brand/danone', photo: '${_consumPhotos}7443963_001.jpg', label: null),
  (store: 'Consum', group: 'Yogures', name: 'Yogur limón Danone (4 × 120 g)', size: 480, cents: 100,
   url: 'https://tienda.consum.es/es/brand/danone', photo: '${_consumPhotos}204230_001.jpg', label: null),
  (store: 'Consum', group: 'Yogures', name: 'Yogur fresa Danone (4 × 120 g)', size: 480, cents: 100,
   url: 'https://tienda.consum.es/es/brand/danone', photo: '${_consumPhotos}204420_001.jpg', label: null),
  (store: 'Consum', group: 'Yogures', name: 'Yogur natural Danone (8 × 120 g)', size: 960, cents: 199,
   url: 'https://tienda.consum.es/es/brand/danone', photo: '${_consumPhotos}227652_001.jpg', label: null),
  (store: 'Consum', group: 'Yogures', name: 'Yogur natural azucarado Danone (8 × 120 g)', size: 960, cents: 199,
   url: 'https://tienda.consum.es/es/brand/danone', photo: '${_consumPhotos}230920_001.jpg', label: null),
  (store: 'Consum', group: 'Yogures', name: 'Vitalínea limón Danone (4 × 120 g)', size: 480, cents: 249,
   url: 'https://tienda.consum.es/es/brand/danone', photo: '${_consumPhotos}227793_001.jpg', label: null),
  (store: 'Consum', group: 'Pescado', name: 'Peskitos de merluza Pescanova', size: 400, cents: 439,
   url: 'https://tienda.consum.es/es/brand/pescanova', photo: '${_consumPhotos}229724_001.jpg', label: null),
  (store: 'Consum', group: 'Pescado', name: 'Filetes de merluza del Cabo baby Pescanova', size: 400, cents: 659,
   url: 'https://tienda.consum.es/es/brand/pescanova', photo: '${_consumPhotos}7003346_001.jpg', label: null),
  (store: 'Consum', group: 'Pescado', name: 'Merluza empanada Pescanova', size: 340, cents: 479,
   url: 'https://tienda.consum.es/es/brand/pescanova', photo: '${_consumPhotos}7109973_001.jpg', label: null),
  (store: 'Consum', group: 'Pescado', name: 'Corazones de merluza sin piel Pescanova', size: 500, cents: 749,
   url: 'https://tienda.consum.es/es/brand/pescanova', photo: '${_consumPhotos}746917_001.jpg', label: null),
  (store: 'Consum', group: 'Pan', name: 'Pan de molde clásico sin corteza Consum', size: 450, cents: 105,
   url: 'https://tienda.consum.es/es/l/Marcas_consum/MMPP?page=67', photo: '${_consumPhotos}7149094_001.jpg', label: null),
  (store: 'Consum', group: 'Pan', name: 'Pan de molde clásico sin gluten Schär', size: 300, cents: 255,
   url: 'https://tienda.consum.es/es/c/despensa/panes-y-tostadas/panes-especiales/5158', photo: '${_consumPhotos}7238470_001.jpg', label: null),
  (store: 'Consum', group: 'Pan', name: 'Pan de molde de avena Dulcesol', size: 460, cents: 199,
   url: 'https://tienda.consum.es/es/c/despensa/panes-y-tostadas/panes-especiales/5158', photo: '${_consumPhotos}7276496_001.jpg', label: null),
  (store: 'Consum', group: 'Yogures', name: 'Yogur natural Consum (4 × 125 g)', size: 500, cents: 75,
   url: 'https://tienda.consum.es/es/p/yogur-natural-pack-de-4-unidades/7340888', photo: '${_consumPhotos}7340888_001.jpg', label: null),
  (store: 'Consum', group: 'Carne', name: 'Preparado de picada de vacuno Consum', size: 400, cents: 439,
   url: 'https://tienda.consum.es/es/brand/consum?page=2&showProducts=true', photo: '${_consumPhotos}922823_001.jpg', label: null),
  (store: 'Consum', group: 'Pescado', name: 'Filete de merluza Consum (bandeja aprox.)', size: 300, cents: 405,
   url: 'https://tienda.consum.es/es/p/filete-merluza/7443310', photo: '${_consumPhotos}7443310_001.jpg', label: null),
  (store: 'Consum', group: 'Platos preparados', name: 'Pizza de jamón y queso Consum', size: 400, cents: 250,
   url: 'https://tienda.consum.es/es/l/Marcas_consum/MMPP?page=67', photo: '${_consumPhotos}7142474_001.jpg', label: null),
  (store: 'Consum', group: 'Platos preparados', name: 'Pizza cuatro quesos Consum', size: 400, cents: 290,
   url: 'https://tienda.consum.es/es/l/Marcas_consum/MMPP?page=67', photo: '${_consumPhotos}7142479_001.jpg', label: null),
  (store: 'Consum', group: 'Cremas dulces', name: 'Crema de cacao dos sabores Consum', size: 500, cents: 195,
   url: 'https://tienda.consum.es/es/l/Marcas_consum/MMPP?page=67', photo: '${_consumPhotos}7144157_001.jpg', label: null),
  (store: 'Consum', group: 'Arroz basmati', name: 'Arroz basmati Tilda', size: 1000, cents: 349,
   url: 'https://tienda.consum.es/es/p/arroz-basmati-paquete/7372589', photo: '${_consumPhotos}7372589_001.jpg', label: null),
  (store: 'Consum', group: 'Arroz integral', name: 'Arroz integral Consum', size: 1000, cents: 169,
   url: 'https://tienda.consum.es/es/p/almendra-natural-piel-doy-pack/7368699', photo: '${_consumPhotos}7413370_001.jpg', label: null),
  (store: 'Consum', group: 'Arroz redondo', name: 'Arroz redondo La Fallera', size: 1000, cents: 169,
   url: 'https://tienda.consum.es/es/c/despensa/arroz-pastas-legumbres/arroz/1640', photo: '${_consumPhotos}302489_001.jpg', label: null),
  (store: 'Consum', group: 'Arroz redondo', name: 'Arroz redondo Dacsa D.O. Valencia', size: 1000, cents: 189,
   url: 'https://tienda.consum.es/es/c/despensa/arroz-pastas-legumbres/arroz/1640', photo: '${_consumPhotos}654459_001.jpg', label: null),
  (store: 'Consum', group: 'Huevos M', name: 'Huevos medianos S/M Monterde', size: 24, cents: 525,
   url: 'https://tienda.consum.es/es/brand/monterde', photo: '${_consumPhotos}7385631_001.jpg', label: null),
  (store: 'Consum', group: 'Anacardos crudos', name: 'Anacardos crudos Consum', size: 200, cents: 270,
   url: 'https://tienda.consum.es/es/p/almendra-natural-piel-doy-pack/7368699', photo: '${_consumPhotos}7442135_001.jpg', label: null),
  (store: 'Consum', group: 'Pipas naturales', name: 'Pipas peladas naturales Consum', size: 200, cents: 115,
   url: 'https://tienda.consum.es/es/p/almendra-natural-piel-doy-pack/7368699', photo: '${_consumPhotos}7449916_001.jpg', label: null),
  (store: 'Consum', group: 'Huevos M', name: 'Huevos medianos Monterde', size: 12, cents: 285,
   url: 'https://tienda.consum.es/es/brand/monterde', photo: '${_consumPhotos}7098382_001.jpg', label: null),
  (store: 'Consum', group: 'Huevos L', name: 'Huevos grandes Monterde', size: 12, cents: 305,
   url: 'https://tienda.consum.es/es/brand/monterde', photo: '${_consumPhotos}7098395_001.jpg', label: null),
  (store: 'Consum', group: 'Huevos L', name: 'Huevos grandes Monterde', size: 6, cents: 180,
   url: 'https://tienda.consum.es/es/brand/monterde', photo: '${_consumPhotos}7098411_001.jpg', label: null),
  (store: 'Consum', group: 'Almendra natural', name: 'Almendra natural con piel Consum', size: 200, cents: 230,
   url: 'https://tienda.consum.es/es/p/almendra-natural-piel-doy-pack/7368699',
   photo: 'https://cdn-consum.aktiosdigitalservices.com/tol/consum/media/product/img/300x300/7368699_001.jpg?t=20250210170001', label: null),
  (store: 'Consum', group: 'Arroz basmati', name: 'Arroz basmati Consum', size: 1000, cents: 210,
   url: 'https://tienda.consum.es/es/c/despensa/arroz-pastas-legumbres/arroz/arroz-basmati/5345', photo: '${_consumPhotos}7095610_001.jpg', label: null),
  (store: 'Consum', group: 'Arroz redondo', name: 'Arroz redondo extra Consum', size: 1000, cents: 115,
   url: 'https://tienda.consum.es/es/brand/consum?page=4&showProducts=true', photo: '${_consumPhotos}7022762_001.jpg', label: null),
  (store: 'Mercadona', group: 'Arroz basmati', name: 'Arroz basmati aromático Hacendado', size: 1000, cents: 210,
   url: 'https://www.nutriinfo.es/producto/arroz-basmati-aromatico-hacendado-paquete',
   photo: 'https://prod-mercadona.imgix.net/images/ff02e0b326c0d33682f76e66cc825dda.jpg?w=300',
   label: '355 kcal · 9 g proteína · 0,6 g grasa'),
  (store: 'Masymas', group: 'Arroz basmati', name: 'Arroz basmati Alteza', size: 1000, cents: 210,
   url: 'https://www.supermasymasonline.com/arroz-basmati-alteza--kg/0013613.html',
   photo: 'https://www.supermasymasonline.com/dw/image/v2/BGBS_PRD/on/demandware.static/-/Sites-masymas-master/default/dw6119f131/images/master/0013613/0013613_1.jpg?sw=250&sh=250',
   label: '344 kcal · 7,6 g proteína · 1 g grasa · 2,1 g fibra'),
];

final _packsById = {
  for (final pack in _packs)
    'envase:${pack.store}:${pack.name}:${pack.size}': pack,
};

bool _packIsLiquid(_Pack pack) =>
    pack.group == 'Aceites y vinagres' || pack.group == 'Leche';

String _packSize(_Pack pack) {
  if (_packIsLiquid(pack)) {
    return pack.size == 1000 ? '1 L' : '${pack.size} ml';
  }
  return '${pack.size} ${pack.group.startsWith('Huevos') ? 'uds.' : 'g'}';
}

String _retailTag(_RetailProduct product) {
  final pack = _packsById[product.id];
  if (pack == null) return 'Mis productos';
  return switch (pack.group) {
    'Arroz basmati' || 'Arroz redondo' || 'Arroz integral' ||
    'Arroz largo' || 'Arroz vaporizado' || 'Pasta' => 'Arroz y pasta',
    'Pan' || 'Bollería' || 'Harinas' => 'Pan y bollería',
    'Huevos M' || 'Huevos L' || 'Leche' || 'Yogures' => 'Lácteos y huevos',
    'Carne' || 'Pescado' => 'Carnes y pescados',
    'Galletas' || 'Chocolate' || 'Golosinas' || 'Cereales' ||
    'Cremas dulces' => 'Desayuno y dulces',
    'Legumbres' || 'Verduras congeladas' => 'Verduras y legumbres',
    'Almendra natural' || 'Anacardos crudos' || 'Pipas naturales' =>
      'Frutos secos y semillas',
    _ => pack.group,
  };
}

(Color, Color) _nutritionColors(String grade) => switch (grade) {
  'A+' => (const Color(0xFFABD7BF), const Color(0xFF154431)),
  'A' => (const Color(0xFFD5E9D7), const Color(0xFF204A35)),
  'B' => (const Color(0xFFE6EAD2), const Color(0xFF424C27)),
  'C' => (const Color(0xFFF5E5C5), const Color(0xFF654723)),
  _ => (const Color(0xFFF0D7D1), const Color(0xFF71372E)),
};

(String, String) _packGrade(_Pack pack) {
  final name = _normalize(pack.name);
  return switch (pack.group) {
    'Golosinas' || 'Cremas dulces' =>
      ('D', 'Producto dulce de consumo ocasional.'),
    'Galletas' || 'Chocolate' || 'Cereales' || 'Bollería' =>
      ('C', 'Valoración por tipo de producto. Comprueba los azúcares, las grasas saturadas y la sal en la etiqueta.'),
    'Verduras congeladas' =>
      ('A+', 'Verdura congelada sin salsa, una de las opciones mejor valoradas de Sobremesa.'),
    'Legumbres' when name.contains('seco') || name.contains('secas') ||
        (name.contains('pardina') && !name.contains('cocida')) =>
      ('A+', 'Legumbre seca, valorada por su aporte de fibra y proteína vegetal.'),
    'Legumbres' || 'Arroz integral' ||
    'Almendra natural' || 'Anacardos crudos' || 'Pipas naturales' =>
      ('A', 'Valoración por tipo de alimento, favorable por su aporte habitual de fibra o nutrientes.'),
    'Yogures' when name.contains('natural') && !name.contains('azucar') =>
      ('A', 'Yogur natural, valorado por su aporte habitual de proteína y calcio.'),
    'Yogures' || 'Platos preparados' =>
      ('C', 'Valoración por tipo de producto. Revisa los azúcares, las grasas saturadas y la sal de la etiqueta.'),
    'Pasta' when name.contains('integral') =>
      ('A', 'Pasta integral, valorada por su aporte habitual de fibra.'),
    'Frutos secos y semillas' when name.contains('natural') ||
        name.contains('sin sal') || name.contains('semillas') =>
      ('A', 'Frutos secos o semillas sin sal añadida, valorados por su aporte habitual de fibra y grasas insaturadas.'),
    'Pescado' when !['empanada', 'peskitos', 'romana', 'surimi', 'ahumado', 'ajillo', 'vinagre']
        .any(name.contains) =>
      ('A', 'Pescado sin rebozado, valorado por su aporte de proteína.'),
    'Pescado' =>
      ('C', 'Pescado preparado o rebozado. La composición depende de la receta.'),
    _ => ('B', 'Valoración orientativa según el tipo de alimento.'),
  };
}

String? _packComparisonGroup(_Pack pack) {
  if (pack.name == 'Espaguetis finos Gallo' ||
      pack.name == 'Pajaritas vegetales Gallo') return pack.name;
  final name = _normalize(pack.name);
  if (pack.group == 'Legumbres' && name.contains('garbanzo') &&
      name.contains('cocido')) return 'Garbanzo cocido';
  if (pack.group == 'Yogures' && name.startsWith('yogur natural') &&
      !name.contains('azucar') && !name.contains('cabra')) return 'Yogur natural';
  return switch (pack.group) {
    'Arroz basmati' || 'Arroz redondo' || 'Arroz integral' || 'Huevos M' ||
    'Huevos L' || 'Almendra natural' || 'Anacardos crudos' || 'Pipas naturales' =>
      pack.group,
    _ => null,
  };
}

({ _Pack pack, int count, int cents })? _packQuote(
  String id, String store, double quantity,
) {
  final original = _packsById[id]!;
  if (!quantity.isFinite || quantity <= 0) return null;
  final sameStore = original.store.toLowerCase() == store;
  final group = _packComparisonGroup(original);
  if (!sameStore && group == null) return null;
  final target = original.size * quantity.ceil();
  ({ _Pack pack, int count, int cents })? best;
  for (final pack in _packs) {
    if (pack.store.toLowerCase() != store) continue;
    if (sameStore ? pack != original : _packComparisonGroup(pack) != group) continue;
    final count = (target / pack.size).ceil();
    final cents = pack.cents * count;
    if (best == null || cents < best.cents) {
      best = (pack: pack, count: count, cents: cents);
    }
  }
  return best;
}

class _ProductPhoto extends StatelessWidget {
  const _ProductPhoto(this.product, {required this.size});

  final String product;
  final double size;

  @override
  Widget build(BuildContext context) {
    final pack = _packsById[product];
    if (pack != null) {
      final photo = pack.photo;
      final fallback = SizedBox.square(
        dimension: size,
        child: Icon(Icons.inventory_2_outlined, color: _colors(context).primary),
      );
      if (photo == null) return fallback;
      return _ProductThumbnail(photo,size,fallback,key:ValueKey(photo),label:pack.name);
    }
    final fresh = _freshPhotoCells[product];
    final cell = fresh ?? _photoCells[product];
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox.square(
        dimension: size,
        child: cell == null
            ? ColoredBox(
                color: _colors(context).primaryContainer,
                child: Icon(Icons.shopping_basket_outlined, color: _colors(context).primary),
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
