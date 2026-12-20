part of 'main.dart';

String _purchaseKey(String name, String store, String variant) =>
    store.isEmpty && variant.isEmpty ? name : '$name | $store | $variant';

const _purchasePhotos = {
  'espinacas',
  'pasta-integral',
  'limon',
  'yogur-natural',
  'platano',
  'manzana',
  'pera',
  'aguacate',
  'mango',
  'kiwi',
  'arandanos',
  'lechuga',
  'patata',
  'cebolla',
  'tomate',
  'frambuesas',
  'mandarinas',
  'naranja',
  'arroz-integral',
  'uva',
};

String _purchaseId(String name) {
  final slug = _normalize(name).replaceAll(' ', '-');
  const aliases = {
    'espinacas-frescas': 'espinacas',
    'limones': 'limon',
    'platanos': 'platano',
    'patatas': 'patata',
    'cebollas': 'cebolla',
    'tomates': 'tomate',
    'uvas': 'uva',
    'mandarina': 'mandarinas',
    'manzanas': 'manzana',
    'peras': 'pera',
    'naranjas': 'naranja',
  };
  return aliases[slug] ?? slug;
}

class _StoreField extends StatelessWidget {
  const _StoreField(this.store, this.change);
  final String store;
  final ValueChanged<String>? change;
  @override
  Widget build(BuildContext context) => DropdownButtonFormField<String>(
    menuMaxHeight: 360,
    borderRadius: const BorderRadius.all(Radius.circular(16)),
    initialValue: store,
    isExpanded: true,
    decoration: const InputDecoration(labelText: 'Supermercado'),
    items: [
      const DropdownMenuItem(value: '', child: Text('Sin especificar')),
      for (final entry in _retailStores.entries)
        DropdownMenuItem(value: entry.key, child: Text(entry.value)),
    ],
    onChanged: change == null ? null : (v) => change!(v!),
  );
}

class _PurchasePhoto extends StatelessWidget {
  const _PurchasePhoto(this.name, this.store, this.photo, this.icon);
  final String name, store, photo;
  final IconData icon;
  @override
  Widget build(BuildContext context) {
    final id = _purchaseId(name);
    final hasSample =
        _purchasePhotos.contains(id) && (store.isEmpty || store == 'mercadona');
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: SizedBox.square(
        dimension: 54,
        child: photo.isNotEmpty
            ? Image.memory(
                base64Decode(photo),
                fit: BoxFit.cover,
                semanticLabel: 'Mi compra de $name',
              )
            : hasSample
            ? Tooltip(
                message: 'Foto de referencia · catálogo Mercadona',
                child: Image.asset(
                  'assets/compra/$id.jpg',
                  fit: BoxFit.contain,
                  semanticLabel: '$name · foto de referencia de Mercadona',
                ),
              )
            : ColoredBox(
                color: _colors(context).primaryContainer,
                child: Icon(icon, color: _colors(context).primary),
              ),
      ),
    );
  }
}
