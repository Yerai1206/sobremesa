part of 'main.dart';

const _mercadonaCategories = [112, 118, 121, 72, 60];
final _mercadonaMatches = <String, (String, String, RegExp)>{
  'aceite-oliva-virgen-extra': (
    'Aceite de oliva virgen extra',
    'L',
    RegExp(r'^aceite de oliva virgen extra'),
  ),
  'leche-entera': ('Leche entera', 'L', RegExp(r'^leche entera ')),
  'leche-semidesnatada': (
    'Leche semidesnatada',
    'L',
    RegExp(r'^leche semidesnatada '),
  ),
  'garbanzos-secos': (
    'Garbanzos secos',
    'kg',
    RegExp(r'^garbanzos? (pedrosillano|lechoso)'),
  ),
  'lentejas': ('Lentejas', 'kg', RegExp(r'^lentejas? (pardina|castellana)')),
  'arroz': ('Arroz', 'kg', RegExp(r'^arroz redondo ')),
  'pan-molde': ('Pan de molde', 'kg', RegExp(r'^pan de molde blanco')),
};

bool get _canRefreshRetail =>
    !kIsWeb || (Uri.base.host == '127.0.0.1' && Uri.base.port == 41785);

Future<Map<String, double>> _loadMercadonaPrices() async {
  final client = http.Client();
  try {
    final responses = await Future.wait(
      _mercadonaCategories.map((id) async {
        final path = '/api/categories/$id/';
        final url = kIsWeb
            ? Uri.base.resolve('/__sobremesa/mercadona/$id')
            : Uri.https('tienda.mercadona.es', path);
        try {
          final response = await client
              .get(url)
              .timeout(const Duration(seconds: 10));
          if (response.statusCode != 200 ||
              response.bodyBytes.length > 2000000) {
            return null;
          }
          return jsonDecode(utf8.decode(response.bodyBytes))
              as Map<String, dynamic>;
        } catch (_) {
          return null;
        }
      }),
    );
    final prices = <String, double>{};
    for (final group in responses.whereType<Map<String, dynamic>>()) {
      for (final category in (group['categories'] as List? ?? const [])) {
        for (final item in (category['products'] as List? ?? const [])) {
          if (item['published'] != true || item['unavailable_from'] != null) {
            continue;
          }
          final label = _normalize(item['display_name'] as String? ?? '');
          final info = item['price_instructions'] as Map?;
          final price = _decimal(info?['reference_price']?.toString() ?? '');
          if (price == null || !price.isFinite || price <= 0) continue;
          for (final entry in _mercadonaMatches.entries) {
            if (entry.value.$3.hasMatch(label) &&
                info?['reference_format'] == entry.value.$2 &&
                (prices[entry.key] == null || price < prices[entry.key]!)) {
              prices[entry.key] = price;
            }
          }
        }
      }
    }
    return prices;
  } finally {
    client.close();
  }
}
