part of 'main.dart';

bool _samePurchase(PantryItem a, PantryItem b) =>
    a.product['barcode'] == b.product['barcode'] &&
    a.product['id'] == b.product['id'] &&
    _normalize(a.name) == _normalize(b.name) &&
    a.store == b.store &&
    _normalize(a.variant) == _normalize(b.variant) &&
    a.unit == b.unit;

const _checkedLabels = {
  '35777': (
    '1964a14f296899ef1d7f6c4a47651b53.jpg',
    [345, 13.5, 62, 2.4, 10, 3.7, 0.5, 0.01],
  ),
  '22313': (
    'ddfaf80ea1a74b459489906f0816b8ef.jpg',
    [62, 3.7, 4.1, 3.4, null, 4.1, 2.2, 0.1],
  ),
  '5184': (
    '3d867500a3a9d26b7c98d0c24ca3d3ed.jpg',
    [350, 7.6, 72, 2.8, 3.3, 0.5, 0.7, null],
  ),
};

Future<Map<String, dynamic>> _marketFetch(String id, {bool off = false}) async {
  final local =
      kIsWeb && Uri.base.host == '127.0.0.1' && Uri.base.port == 41785;
  final url = local
      ? Uri.base.resolve('/__sobremesa/${off ? 'barcode' : 'product'}/$id')
      : off
      ? Uri.https('world.openfoodfacts.org', '/api/v2/product/$id.json', {
          'fields': 'code,nutriments,nutrition_data_per,last_modified_t,product_name,brands,image_front_small_url,ingredients_text_es,ingredients_text,allergens_tags',
        })
      : Uri.https('tienda.mercadona.es', '/api/products/$id/');
  final res = await http.get(url).timeout(const Duration(seconds: 3));
  if (res.statusCode != 200) throw const FormatException('Ficha no disponible');
  return jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
}

Future<Map<String, dynamic>> _identifyPurchase(PantryItem item) async {
  if (item.store.isEmpty) return {};
  final store = (_retailStores[item.store] ?? item.store).split(' · ').first;
  try {
    final args = {
      'search_terms': item.name,
      'tagtype_0': 'stores',
      'tag_contains_0': 'contains',
      'tag_0': store,
      'search_simple': '1',
      'action': 'process',
      'json': '1',
      'page_size': '6',
      'fields': 'code,product_name,product_name_es,brands_tags,stores_tags',
    };
    final local =
        kIsWeb && Uri.base.host == '127.0.0.1' && Uri.base.port == 41785;
    final uri = local
        ? Uri.base
              .resolve('/__sobremesa/identify')
              .replace(queryParameters: {'name': item.name, 'store': store})
        : Uri.https('world.openfoodfacts.org', '/cgi/search.pl', args);
    final res = await http.get(uri).timeout(const Duration(seconds: 3));
    if (res.statusCode != 200) return {};
    final body = jsonDecode(utf8.decode(res.bodyBytes));
    final rows = (body['products'] as List);
    if (rows.length >= 6) return {};
    final ids = <String>{};
    for (final p in rows) {
      if (![
        p['product_name_es'],
        p['product_name'],
      ].whereType<String>().any((s) => _normalize(s) == _normalize(item.name)))
        continue;
      if (!(p['stores_tags'] as List? ?? []).any(
        (s) => _normalize(s.toString()) == _normalize(store),
      ))
        continue;
      if (item.variant.isNotEmpty &&
          !(p['brands_tags'] as List? ?? []).any(
            (s) => _normalize(s.toString()) == _normalize(item.variant),
          ))
        continue;
      final code = p['code'].toString();
      if (RegExp(r'^[0-9]{8,14}$').hasMatch(code)) ids.add(code);
    }
    if (ids.length == 1) return {'barcode': ids.single, 'name': item.name};
  } catch (_) {
    /* Missing or ambiguous matches keep the purchase unlinked. */
  }
  return {};
}

Future<Map<String, dynamic>> _checkProduct(Map<String, dynamic> old) async {
  final id = old['id'] as String?;
  final day = _dayKey(DateTime.now());
  if (old['checked'] == day && old['values'] != null) return old;
  final result = <String, dynamic>{
    for (final k in [
      'category',
      'description',
      'format',
      'price',
      'basisLabel', 'paidUnitCents', 'paidUnit', 'ingredients', 'allergens',
      'priceDate',
      'store',
      'brand',
    ])
      if (old.containsKey(k)) k: old[k],
    if (id != null) 'id': id,
    if (old.containsKey('barcode')) 'barcode': old['barcode'],
    'name': old['name'],
    'image': old['image'],
  };
  try {
    String barcode = old['barcode'] as String? ?? '';
    if (id != null) {
      final data = await _marketFetch(id);
      if (data['id'].toString() != id) return result;
      result['name'] = data['display_name'] ?? old['name'];
      result['checked'] = day;
      result['image'] = data['thumbnail'] ?? old['image'];
      final photos = (data['photos'] as List? ?? []).whereType<Map>();
      final label =
          photos.where((p) => p['perspective'] == 9).firstOrNull?['regular']
              as String?;
      if (label != null) result['label'] = label;
      final verified = _checkedLabels[id];
      if (verified != null &&
          label != null &&
          Uri.parse(label).pathSegments.last == verified.$1) {
        return {
          ...result,
          'values': verified.$2,
          'source': 'Etiqueta Mercadona',
          'verified': true,
        };
      }
      barcode = data['ean']?.toString() ?? '';
    }
    if (!RegExp(r'^\d{8,14}$').hasMatch(barcode)) return result;
    final off = (await _marketFetch(barcode, off: true))['product'];
    if (off is! Map || off['code'] != barcode) {
      return result;
    }
    result.addAll({
      if (off['product_name'] is String && off['product_name'].trim().isNotEmpty) 'name':off['product_name'],
      if (off['brands'] != null) 'brand':off['brands'],
      if (off['image_front_small_url'] != null) 'image':off['image_front_small_url'],
      'ingredients':off['ingredients_text_es'] ?? off['ingredients_text'],
      'allergens':off['allergens_tags'],
    });
    if (off['nutriments'] is! Map) return result;
    final n = off['nutriments'] as Map;
    final values = [
      for (final key in [
        'energy-kcal',
        'proteins',
        'carbohydrates',
        'fat',
        'fiber',
        'sugars',
        'saturated-fat',
        'salt',
      ])
        n['${key}_100g'],
    ];
    if (values.take(4).every((v) => v is num && v.isFinite && v >= 0) &&
        values
            .skip(1)
            .every((v) => v == null || (v is num && v >= 0 && v <= 100))) {
      result.addAll({
        'checked': day,
        'values': values,
        'source': 'Open Food Facts · $barcode',
        'verified': true,
        'basis': off['nutrition_data_per'] == '100ml' ? 'ml' : 'g',
      });
    }
  } catch (_) {
    if (result['checked'] == null && old['values'] != null) return old;
  }
  return result;
}

Widget _marketImage(Map p) => SizedBox.square(
  dimension: 48,
  child: p['image'] is! String || p['image'].isEmpty
      ? const Icon(Icons.shopping_bag_outlined)
      : Image.network(
          p['image'],
          fit: BoxFit.contain,
          errorBuilder: (_, _, _) => const Icon(Icons.shopping_bag_outlined),
        ),
);

class _MarketLabel extends StatelessWidget {
  const _MarketLabel(this.product, this.journal);
  final Map<String, dynamic> product;
  final FoodJournal journal;
  @override
  Widget build(BuildContext context) {
    final v = product['values'] as List?;
    final nutrition = v != null && [0, 1, 4, 5, 6, 7].every((i) => v[i] is num)
        ? FoodNutrition.fromJson([
            for (final i in [0, 1, 4, 5, 6, 7]) v[i],
          ])
        : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (v != null) ...[
          Text(
            '${v[0]} kcal · proteína ${v[1]} g · hidratos ${v[2]} g · grasas ${v[3]} g por 100 ${product['basis'] ?? 'g'}',
          ),
          Text('${product['source']} · consulta ${product['checked']}'),
          if (nutrition != null)
            Text(
              'Nutrición ${nutrition.grade} · ${journal.eatingPlan.label}\n${_planFit(journal.eatingPlan, nutrition, portion: 100, remaining: journal.target == null ? null : journal.target! - journal.consumedOn(DateTime.now()))}',
            ),
        ] else
          const Text('Macros pendientes de verificar'),
        TextButton(
          onPressed: () => launchUrl(
            product['id'] != null
                ? Uri.https('tienda.mercadona.es', '/product/${product['id']}')
                : Uri.https(
                    'es.openfoodfacts.org',
                    '/producto/${product['barcode']}',
                  ),
            mode: LaunchMode.externalApplication,
          ),
          child: Text(
            product['id'] != null
                ? 'Ver ficha de Mercadona'
                : 'Ver ficha del envase',
          ),
        ),
      ],
    );
  }
}

List<Map<String, dynamic>>? _currentAssortment;
String? _assortmentDay;
Future<List<Map<String, dynamic>>>? _inFlight;
Future<List<Map<String, dynamic>>> _refreshAssortment() async {
  final byId = <String, Map<String, dynamic>>{};
  for (final batch in [
    [27, 28, 29, 120],
    [104, 118, 121, 72],
    [77, 38, 31],
  ]) {
    await Future.wait(
      batch.map((id) async {
        final url =
            kIsWeb && Uri.base.host == '127.0.0.1' && Uri.base.port == 41785
            ? Uri.base.resolve('/__sobremesa/mercadona/$id')
            : Uri.https('tienda.mercadona.es', '/api/categories/$id/');
        final response = await http
            .get(url)
            .timeout(const Duration(seconds: 4));
        if (response.statusCode != 200) {
          throw const FormatException('Catálogo no disponible');
        }
        for (final section in jsonDecode(
          utf8.decode(response.bodyBytes),
        )['categories']) {
          for (final p in section['products']) {
            if (p['published'] == true &&
                p['unavailable_from'] == null &&
                p['thumbnail'] is String &&
                p['display_name'] is String) {
              byId[p['id'].toString()] = {
                'id': p['id'].toString(),
                'name': p['display_name'],
                'image': p['thumbnail'],
              };
            }
          }
        }
      }),
    );
  }
  if (byId.isEmpty) throw const FormatException('Catálogo vacío');
  _assortmentDay = _dayKey(DateTime.now());
  return _currentAssortment = byId.values.toList()
    ..sort((a, b) => (a['name'] as String).compareTo(b['name']));
}

class _StoreCatalogSearch extends StatefulWidget {
  const _StoreCatalogSearch();
  @override
  State<_StoreCatalogSearch> createState() => _StoreCatalogSearchState();
}

  Future<Map<String, List<Map<String, dynamic>>>> _loadStoreProducts() async {
    final catalog = <String, List<Map<String, dynamic>>>{};
    for (final asset in ['mercadona-products', 'openfoodfacts-spain']) {
      final bytes = await rootBundle.load('assets/$asset.json');
      final raw = utf8.decode(
        bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
      );
      final rows = (jsonDecode(raw) as List).cast<Map<String, dynamic>>();
      for (final p in rows) {
        final storeId = asset == 'mercadona-products'
            ? 'mercadona'
            : p['store'] as String;
        (catalog[storeId] ??= []).add(p);
      }
    }
    return catalog;
  }

class _StoreCatalogSearchState extends State<_StoreCatalogSearch> {
  String store = 'mercadona';
  late final products = _loadStoreProducts();
  List<Map<String, dynamic>>? live = _currentAssortment;
  @override
  void initState() {
    super.initState();
    if (_assortmentDay != _dayKey(DateTime.now())) _update();
  }

  Future<void> _update() async {
    try {
      final list = await (_inFlight ??= _refreshAssortment().whenComplete(
        () => _inFlight = null,
      ));
      if (mounted) setState(() => live = list);
    } catch (_) {
      /* The bundled catalogue remains searchable offline. */
    }
  }

  String query = '';
  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Catálogo de supermercados'),
    content: SizedBox(
      width: 460,
      height: 390,
      child: Column(
        children: [
          DropdownButton<String>(
            value: store,
            isExpanded: true,
            items: [
              for (final id in [
                'mercadona',
                'consum',
                'masymas',
                'family-cash',
                'carrefour',
              ])
                DropdownMenuItem(value: id, child: Text(_retailStores[id]!)),
            ],
            onChanged: (id) {
              if (id != null) setState(() => store = id);
            },
          ),
          if (store != 'mercadona')
            TextButton(
              onPressed: () => launchUrl(
                Uri.https('world.openfoodfacts.org', '/terms-of-use'),
                mode: LaunchMode.externalApplication,
              ),
              child: const Text('Open Food Facts · ODbL'),
            ),
          TextField(
            autofocus: true,
            decoration: const InputDecoration(
              labelText: 'Buscar producto',
              prefixIcon: Icon(Icons.search),
            ),
            onChanged: (s) => setState(() => query = _normalize(s)),
          ),
          Expanded(
            child: FutureBuilder(
              future: products,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return const Center(
                    child: Text('No se pudo abrir el catálogo.'),
                  );
                }
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final catalog = <String, Map<String, dynamic>>{
                  for (final p
                      in snapshot.data![store] ??
                          const <Map<String, dynamic>>[])
                    (p['id'] ?? p['barcode']) as String: p,
                };
                if (store == 'mercadona' && live != null) {
                  for (final p in live!) {
                    final id = p['id'] as String;
                    catalog[id] = {...?catalog[id], ...p};
                  }
                }
                final hits =
                    catalog.values
                        .where(
                          (p) => _normalize(
                            [
                              p['name'],
                              p['brand'],
                              p['category'],
                            ].whereType<String>().join(' '),
                          ).contains(query),
                        )
                        .toList()
                      ..sort(
                        (a, b) => (a['name'] as String).compareTo(
                          b['name'] as String,
                        ),
                      );
                if (hits.isEmpty) {
                  return const Center(
                    child: Text('Sin coincidencias. Puedes añadirlo a mano.'),
                  );
                }
                return ListView.builder(
                  itemCount: hits.length,
                  itemBuilder: (_, i) => ListTile(
                    leading: _marketImage(hits[i]),
                    title: Text(hits[i]['name']),
                    subtitle: Text(
                      [
                        hits[i]['brand'],
                        hits[i]['category'],
                        if (hits[i]['priceDate'] != null &&
                            hits[i]['price'] != '')
                          '${hits[i]['price']} € ${hits[i]['basisLabel']} · ${hits[i]['priceDate']}',
                      ].whereType<String>().join(' · '),
                    ),
                    trailing: const Icon(Icons.add),
                    onTap: () => Navigator.pop(context, hits[i]),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cerrar'),
      ),
    ],
  );
}
