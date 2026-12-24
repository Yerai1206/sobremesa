part of 'main.dart';

int _receiptSpend(ProfilePreferences prefs, DateTime first, DateTime last) {
  final raw = prefs.getString(_PantryPageState._storageKey);
  if (raw == null) return 0;
  final data = jsonDecode(raw);
  if (data is! Map) return 0;
  return (data['ledger'] as List? ?? [])
      .whereType<Map>()
      .where(
        (entry) =>
            entry['type'] == 'ticket' &&
            entry['date'].compareTo(_dayKey(first)) >= 0 &&
            entry['date'].compareTo(_dayKey(last)) <= 0,
      )
      .fold<int>(0, (sum, e) => sum + (e['cents'] as int));
}

List<Map<String, dynamic>> _ticketLines(String text) {
  final rows = <Map<String, dynamic>>[];
  final price = RegExp(r'^(.+?)\s+(-?\d+[.,]\d{2})\s*€?\s*$');
  for (final line in text.split('\n')) {
    final hit = price.firstMatch(line.trim());
    if (hit == null) continue;
    var name = hit[1]!.trim();
    if (RegExp(
      r'\b(total|subtotal|iva|tarjeta|efectivo|cambio|base imponible|visa)\b',
      caseSensitive: false,
    ).hasMatch(name))
      continue;
    final units = RegExp(r'^(\d+(?:[.,]\d+)?)\s*(?:[x×]\s*|\s+)(.+)$')
        .firstMatch(name);
    final qty = units == null ? 1.0 : _decimal(units[1]!)!;
    if (units != null) name = units[2]!.trim();
    final cents = (_decimal(hit[2]!)! * 100).round();
    rows.add({'name': name, 'amount': qty, 'cents': cents});
  }
  return rows;
}

class _KitchenActions extends StatefulWidget {
  const _KitchenActions(this.pantry);
  final _PantryPageState pantry;
  @override
  State<_KitchenActions> createState() => _KitchenActionsState();
}

class _KitchenActionsState extends State<_KitchenActions> {
  bool busy = false;
  _PantryPageState get pantry => widget.pantry;
  void notice(String message) =>
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));

  Future<void> run(Future<void> Function() action) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await action();
    } catch (_) {
      if (mounted)
        notice(
          'No se pudo completar la operación. Revisa los datos e inténtalo de nuevo.',
        );
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<String?> readImage(String kind) async {
    final method = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text(kind == 'ticket' ? 'Leer ticket' : 'Leer código de barras'),
        children: [
          for (final option in [
            'Fotografiar',
            'Importar imagen',
            'Introducir a mano',
          ])
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, option),
              child: Text(option),
            ),
        ],
      ),
    );
    if (method == null) return null;
    if (method == 'Introducir a mano') return '';
    try {
      return await scanKitchenImage(kind, method == 'Fotografiar');
    } catch (_) {
      if (mounted)
        notice(
          'No se pudo leer la imagen. Puedes introducir los datos a mano.',
        );
      return '';
    }
  }

  Future<List<Map<String, dynamic>>> catalog() async =>
      List<Map<String, dynamic>>.from(
        jsonDecode(
          await rootBundle.loadString('assets/openfoodfacts-spain.json'),
        ) as List,
      );

  Future<Map<String, dynamic>?> product() async {
    final read = await readImage('barcode');
    if (!mounted || read == null) return null;
    final code = await _foodInput(
      context,
      title: 'Consultar producto',
      label: 'Código de barras',
      initial: read,
      validator: (s) => RegExp(r'^(\d{8}|\d{12,14})$').hasMatch(s?.trim() ?? '')
          ? null
          : 'Comprueba los dígitos del envase',
    );
    if (code == null) return null;
    final local = (await catalog())
        .where((p) => p['barcode'] == code.trim())
        .firstOrNull;
    final data = await _checkProduct({
      ...?local,
      'barcode': code.trim(),
      'name': local?['name'] ?? '',
    });
    if (!mounted) return null;
    if ((data['name'] ?? '').toString().isEmpty) {
      final name = await _foodInput(
        context,
        title: 'Producto sin ficha',
        label: 'Nombre del envase',
        initial: '',
        validator: _requiredText,
      );
      if (name == null) return null;
      data['name'] = name.trim();
    }
    return data;
  }

  Widget facts(Map p) {
    final vals = p['values'] as List? ?? [];
    const names = [
      'Energía',
      'Proteínas',
      'Carbohidratos',
      'Grasas',
      'Fibra',
      'Azúcares',
      'Grasas saturadas',
      'Sal',
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: _marketImage(p),
          title: Text(p['name']),
          subtitle: Text(p['brand'] ?? 'Marca sin registrar'),
        ),
        Text('Por 100 ${p['basis'] ?? 'g'}'),
        for (var i = 0; i < names.length; i++)
          Text(
            '${names[i]} · ${i < vals.length && vals[i] != null ? "${vals[i]} ${i == 0 ? "kcal" : "g"}" : "sin datos"}',
          ),
        Text('Ingredientes · ${p['ingredients'] ?? "sin datos"}'),
        Text(
          'Alérgenos declarados · ${(p['allergens'] as List?)?.isNotEmpty == true ? (p['allergens'] as List).join(", ") : "revisa el envase"}',
        ),
        if (vals.length >= 8 &&
            vals[1] is num &&
            _picks(
              pantry.widget.journal.kitchenProfile,
              'goals',
            ).contains('Ganar músculo'))
          Text(
            'Para tu objetivo de ganar músculo, cuenta los ${vals[1]} g de proteína que aporta esta cantidad.',
          ),
        if (vals.length >= 8 && vals[4] is num && vals[4] > 0)
          Text('Aporta ${vals[4]} g de fibra por 100 ${p['basis'] ?? 'g'}.'),
        if (vals.length >= 8 && vals[7] is num && vals[7] > 0)
          const Text('La sal que consumes depende del tamaño de la ración.'),
        for (final alt in alternatives(p)) Text(alt),
        if (vals.isEmpty)
          const Text('Faltan datos para valorar o comparar este producto.'),
      ],
    );
  }

  Iterable<String> alternatives(Map p) sync* {
    final values = p['values'];
    if (values is! List || values.length < 8) return;
    final group = _suggestPantryGroup(p['name']);
    if (group == PantryGroup.other) return;
    final protein = _picks(
      pantry.widget.journal.kitchenProfile,
      'goals',
    ).contains('Ganar músculo');
    final metric = protein ? 1 : 7;
    if (values[metric] is! num) return;
    final seen = <String>{};
    for (final item in [...pantry._items, ...pantry._history]) {
      final alt = item.product, other = alt['values'];
      if (alt['verified'] != true ||
          other is! List ||
          other.length <= metric ||
          other[metric] is! num ||
          alt['basis'] != p['basis'] ||
          item.name == p['name'] ||
          item.group != group ||
          !seen.add(item.name))
        continue;
      if (protein
          ? other[metric] > values[metric]
          : other[metric] < values[metric]) {
        yield 'Alternativa de tu cocina: ${item.name} aporta ${other[metric]} g de ${protein ? "proteínas" : "sal"} frente a ${values[metric]} g por la misma cantidad.';
        return;
      }
    }
  }

  Future<void> scan() async {
    final p = await product();
    if (p == null || !mounted) return;
    final action = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Ficha del producto'),
        scrollable: true,
        content: facts(p),
        actions: [
          for (final name in [
            'Comparar',
            'Lista de compra',
            'Guardar frecuente',
            'Registrar consumo',
            'Añadir a mi cocina',
          ])
            TextButton(
              onPressed: () => Navigator.pop(ctx, name),
              child: Text(name),
            ),
        ],
      ),
    );
    if (action == null || !mounted) return;
    final item = PantryItem(
      p['name'],
      product: p,
      amount: 1,
      group: _suggestPantryGroup(p['name']),
      bought: DateTime.now(),
    );
    if (action == 'Comparar') {
      final other = await product();
      if (other == null || !mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Comparar productos'),
          scrollable: true,
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              facts(p),
              const Divider(),
              facts(other),
              ..._differences(p, other).map((text) => Text(text)),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cerrar'),
            ),
          ],
        ),
      );
    } else if (action == 'Lista de compra') {
      await pantry.widget.journal._addRetailProduct(
        _RetailProduct('ean-${p['barcode']}', item.name, 'ud'),
      );
      if (mounted) notice('Añadido a la lista de compra');
    } else if (action == 'Guardar frecuente') {
      await pantry._write([...pantry._items], remember: item);
    } else if (action == 'Registrar consumo') {
      final amount = await _foodInput(
        context,
        title: 'Registrar consumo',
        label: 'Cantidad consumida (g o ml según el envase)',
        initial: '100',
        validator: (s) => (_decimal(s ?? '') ?? 0) > 0
            ? null
            : 'Introduce una cantidad positiva',
      );
      if (amount != null &&
          p['values'] is List &&
          (p['values'] as List).isNotEmpty &&
          p['values'][0] is num) {
        await pantry.widget.journal.addIntake(
          Intake(
            item.name,
            (_decimal(amount)! * p['values'][0] / 100).toDouble(),
            _dayKey(DateTime.now()),
            macros:[for(int i=1;i<=3;i++) if(p['values'].length>i && p['values'][i] is num) (_decimal(amount)!*p['values'][i]/100).toDouble() else null],
          ),
        );
        if (mounted) notice('Consumo registrado en el diario');
      } else if (amount != null)
        await pantry._write(
          [...pantry._items],
          event: {
            'type': 'consumption',
            'name': item.name,
            'amount': amount,
            'date': _dayKey(DateTime.now()),
          },
        );
    } else {
      final lot = await showDialog<PantryItem>(
        context: context,
        builder: (_) => _PantryEditor(item, pantry.spaces),
      );
      if (lot != null)
        await pantry._write([...pantry._items, lot], remember: lot);
    }
  }

  Iterable<String> _differences(Map a, Map b) sync* {
    final x = a['values'], y = b['values'];
    if (x is! List || y is! List || a['basis'] != b['basis']) return;
    for (final metric in [
      (1, 'proteínas'),
      (4, 'fibra'),
      (5, 'azúcares'),
      (7, 'sal'),
    ]) {
      final i = metric.$1;
      if (x.length <= i ||
          y.length <= i ||
          x[i] is! num ||
          y[i] is! num ||
          x[i] == y[i])
        continue;
      final higher = x[i] > y[i] ? a : b, lower = x[i] > y[i] ? b : a;
      yield '${higher['name']} aporta más ${metric.$2} que ${lower['name']} por la misma cantidad.';
    }
  }

  Future<void> ticket() async {
    final raw = await readImage('ticket');
    if (raw == null || !mounted) return;
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => _TicketReview(raw),
    );
    if (result == null || !mounted) return;
    final rows = List<Map<String, dynamic>>.from(result['rows']);
    final products = await catalog();
    final added = <PantryItem>[];
    for (final row in rows.where((r) => r['cents'] >= 0)) {
      final matches = products
          .where((p) => _normalize(p['name']) == _normalize(row['name']))
          .take(2)
          .toList();
      final p = matches.length == 1 ? matches.single : <String, dynamic>{};
      added.add(
        PantryItem(
          row['name'],
          amount: row['amount'],
          bought: DateTime.parse(result['date']),
          group: _suggestPantryGroup(row['name']),
          product: {
            ...p,
            'paidUnitCents': row['cents'] / row['amount'],
            'paidUnit': 'ud',
          },
        ),
      );
    }
    if (!mounted) return;
    if (await pantry._write([...pantry._items, ...added], event: result) &&
        mounted)
      notice('Ticket guardado · ${added.length} lotes añadidos');
  }

  Future<void> history() async {
    final prices = <String, double>{};
    final details = <Widget>[];
    for (final entry in pantry.ledger) {
      if (entry['type'] != 'ticket') {
        details.add(
          ListTile(
            title: Text(entry['name']),
            subtitle: Text(
              "${entry['type'] == 'waste' ? 'Desperdicio' : entry['type']=='cookedCost' ? 'Cocinado' : 'Consumo'} · ${entry['amount']} · ${entry['date']}",
            ),
          ),
        );
        continue;
      }
      final lines = <String>[];
      for (final row in entry['rows']) {
        final price = row['cents'] / row['amount'];
        final key = _normalize(row['name']);
        final before = prices[key];
        lines.add(
          "${row['name']} × ${_number(row['amount'])} · ${_euros(row['cents'])}${before != null && (before - price).abs() >= 1 ? ' (antes ${_euros(before.round())}/ud)' : ''}",
        );
        if (price >= 0) prices[key] = price;
      }
      details.add(
        ExpansionTile(
          title: Text("${entry['store']} · ${_euros(entry['cents'])}"),
          subtitle: Text(entry['date']),
          children: [Text(lines.join('\n'))],
        ),
      );
    }
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Historial de cocina'),
        scrollable: true,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: details.isEmpty
              ? [
                  const Text(
                    'Aquí aparecerán tus tickets, consumos y desperdicios.',
                  ),
                ]
              : details.reversed.toList(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cerrar'),
          ),
        ],
      ),
    );
  }

  Future<void> newSpace() async {
    final name = await _foodInput(
      context,
      title: 'Crear espacio',
      label: 'Nombre del espacio',
      initial: '',
      validator: _requiredText,
    );
    if (name != null && name.trim().isNotEmpty)
      await pantry._write([...pantry._items], locations: {name.trim()});
  }

  String valuation() {
    var cents = 0.0, priced = 0;
    for (final item in pantry._items) {
      final amount = item.amount;
      if (amount == null) continue;
      final unitPrice = item.product['paidUnitCents'];
      if (unitPrice is num && item.unit == item.product['paidUnit']) {
        cents += unitPrice * amount;
        priced++;
        continue;
      }
      final price = double.tryParse(
        item.product['price']?.toString().replaceAll(',', '.') ?? '',
      );
      final basis = item.product['basisLabel'];
      if (price == null) continue;
      final factor = switch ((basis, item.unit)) {
        ('/kg', 'g') || ('/l', 'ml') => 0.001,
        ('/kg', 'kg') ||
        ('/l', 'L') ||
        ('/ud.', 'ud') ||
        ('/pack', 'envases') => 1.0,
        _ => null,
      };
      if (factor != null) {
        cents += 100 * price * amount * factor;
        priced++;
      }
    }
    return priced == 0
        ? 'Valor del inventario · pendiente de precios'
        : 'Valor aproximado · ${_euros(cents.round())} ($priced de ${pantry._items.length} lotes con precio)';
  }

  Future<void> share() async {
    final payload = jsonEncode({
      'format': 'sobremesa-inventario-1',
      'items': pantry._items.map((i) => i.toJson()).toList(),
    });
    var input = '';
    final action = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Compartir con el hogar'),
        scrollable: true,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Copia el inventario y envíalo a tu hogar. Para añadir los lotes de otra persona, pega aquí su copia.',
            ),
            TextField(
              maxLines: 3,
              onChanged: (v) => input = v,
              decoration: const InputDecoration(
                labelText: 'Inventario recibido',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'copy'),
            child: const Text('Copiar mi inventario'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'import'),
            child: const Text('Revisar importación'),
          ),
        ],
      ),
    );
    if (action == 'copy') {
      await Clipboard.setData(ClipboardData(text: payload));
      if (mounted) notice('Inventario copiado');
    }
    if (action != 'import' || !mounted) return;
    final data = jsonDecode(input);
    if (data['format'] != 'sobremesa-inventario-1')
      throw const FormatException();
    final items = (data['items'] as List)
        .map((v) => PantryItem.fromJson(v))
        .toList();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Añadir ${items.length} lotes'),
        scrollable: true,
        content: Text(
          items.map((i) => '${i.name} · ${i.stock} · ${i.location}').join('\n'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Añadir lotes'),
          ),
        ],
      ),
    );
    if (ok == true) await pantry._write([...pantry._items, ...items]);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = !busy && !pantry._saving && pantry._preferences != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,runSpacing: 8,
          children: [
            for (final tool in [
              ('Escanear producto', scan,Icons.qr_code_scanner),
              ('Leer ticket', ticket,Icons.receipt_long_outlined),
              ('Historial', history,Icons.history),
              ('Compartir', share,Icons.ios_share),
              ('Crear espacio', newSpace,Icons.add),
            ])
              ActionChip(
                avatar:Icon(tool.$3,size:18),
                label: Text(tool.$1),
                onPressed: enabled ? () => run(tool.$2) : null,
              ),
          ],
        ),
        const SizedBox(height:12),
        Text(valuation(),style:_TableStyle.numbers.copyWith(color:_colors(context).onSurfaceVariant)),
        for (final item in pantry._items.where(
          (i) => i.name.startsWith('Sobras de ') && (i.daysLeft ?? 0) >= 0,
        ))
          ExpansionTile(
            title: Text('Aprovechar ${item.name.substring(10)}'),
            children: [
              ListTile(
                title: const Text('Plato combinado de aprovechamiento'),
                subtitle: Text(
                  'Usa una ración de ${item.name.substring(10)} como base. Acompáñala con las verduras que tengas y ajusta la cantidad al servir.',
                ),
                trailing: TextButton(
                  onPressed: enabled ? () => pantry._consume(item) : null,
                  child: const Text('Consumir'),
                ),
              ),
            ],
          ),
        if (busy) const Text('Operación en curso…'),
      ],
    );
  }
}

class _TicketReview extends StatefulWidget {
  const _TicketReview(this.raw);
  final String raw;
  @override
  State<_TicketReview> createState() => _TicketReviewState();
}

class _TicketReviewState extends State<_TicketReview> {
  late String store =
      RegExp(
        r'mercadona|carrefour|lidl|aldi|eroski|consum|alcampo|dia\b',
        caseSensitive: false,
      ).firstMatch(widget.raw)?[0] ??
      '';
  late String lines = widget.raw;
  DateTime date = DateTime.now();
  @override
  Widget build(BuildContext context) {
    final rows = _ticketLines(lines);
    final cents = rows.fold<int>(0, (sum, row) => sum + (row['cents'] as int));
    return AlertDialog(
      title: const Text('Revisar ticket'),
      scrollable: true,
      content: SizedBox(
        width: 460,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              initialValue: store,
              onChanged: (v) => setState(() => store = v.trim()),
              decoration: const InputDecoration(labelText: 'Supermercado'),
            ),
            TextButton(
              onPressed: () async {
                final d = await showDatePicker(
                  context: context,
                  initialDate: date,
                  firstDate: DateTime(2000),
                  lastDate: DateTime.now(),
                );
                if (mounted && d != null) setState(() => date = d);
              },
              child: Text(_dayKey(date)),
            ),
            TextFormField(
              initialValue: lines,
              minLines: 4,
              maxLines: 10,
              onChanged: (v) => setState(() => lines = v),
              decoration: const InputDecoration(
                labelText: 'Líneas del ticket',
                helperText: 'Ejemplo: 2 x Yogur 1,80. Usa importes de línea y descuentos negativos.',
                helperMaxLines: 3,
              ),
            ),
            for (final row in rows)
              ListTile(
                dense: true,
                title: Text(row['name']),
                subtitle: Text('Cantidad · ${_number(row['amount'])}'),
                trailing: Text(_euros(row['cents'])),
              ),
            Text('Total · ${_euros(cents)}'),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed:
              store.isEmpty ||
                  rows.isEmpty ||
                  cents < 0 ||
                  rows.any((r) => r['amount'] <= 0)
              ? null
              : () => Navigator.pop(context, {
                  'type': 'ticket',
                  'date': _dayKey(date),
                  'store': store,
                  'rows': rows,
                  'cents': cents,
                }),
          child: const Text('Confirmar compra'),
        ),
      ],
    );
  }
}
