part of 'main.dart';

const _extraRetailProducts = [
  _RetailProduct('aguacate', 'Aguacate', 'kg'),
  _RetailProduct('almendras', 'Almendras', 'kg'),
  _RetailProduct('arandanos', 'Arándanos', 'kg'),
  _RetailProduct('avena', 'Copos de avena', 'kg'),
  _RetailProduct('bacalao', 'Bacalao', 'kg'),
  _RetailProduct('batata', 'Boniato', 'kg'),
  _RetailProduct('bebida-avena', 'Bebida de avena', 'L'),
  _RetailProduct('bebida-soja', 'Bebida de soja', 'L'),
  _RetailProduct('berenjena', 'Berenjena', 'kg'),
  _RetailProduct('brocoli', 'Brócoli', 'kg'),
  _RetailProduct('calabacin', 'Calabacín', 'kg'),
  _RetailProduct('champinones', 'Champiñones', 'kg'),
  _RetailProduct('chocolate-negro', 'Chocolate negro', 'kg'),
  _RetailProduct('espinacas', 'Espinacas', 'kg'),
  _RetailProduct('fresas', 'Fresas', 'kg'),
  _RetailProduct('guisantes', 'Guisantes congelados', 'kg'),
  _RetailProduct('huevos', 'Huevos', 'ud'),
  _RetailProduct('hummus', 'Hummus', 'kg'),
  _RetailProduct('judias-verdes', 'Judías verdes', 'kg'),
  _RetailProduct('leche-sin-lactosa', 'Leche sin lactosa', 'L'),
  _RetailProduct('limon', 'Limón', 'kg'),
  _RetailProduct('merluza', 'Merluza', 'kg'),
  _RetailProduct('miel', 'Miel', 'kg'),
  _RetailProduct('mozzarella', 'Mozzarella', 'kg'),
  _RetailProduct('nueces', 'Nueces', 'kg'),
  _RetailProduct('pan-integral', 'Pan integral', 'kg'),
  _RetailProduct('pasta-integral', 'Pasta integral', 'kg'),
  _RetailProduct('pavo', 'Pechuga de pavo', 'kg'),
  _RetailProduct('pepino', 'Pepino', 'kg'),
  _RetailProduct('pera', 'Pera', 'kg'),
  _RetailProduct('pimiento', 'Pimiento', 'kg'),
  _RetailProduct('quinoa', 'Quinoa', 'kg'),
  _RetailProduct('salmon', 'Salmón', 'kg'),
  _RetailProduct('sardinas', 'Sardinas en conserva', 'kg'),
  _RetailProduct('tofu', 'Tofu natural', 'kg'),
  _RetailProduct('tortillas-maiz', 'Tortillas de maíz', 'ud'),
  _RetailProduct('uvas', 'Uvas', 'kg'),
  _RetailProduct('yogur-griego', 'Yogur griego', 'kg'),
  _RetailProduct('zanahoria', 'Zanahoria', 'kg'),
  _RetailProduct('zumo-naranja', 'Zumo de naranja', 'L'),
  _RetailProduct('aceitunas', 'Aceitunas', 'kg'),
  _RetailProduct('alubias-blancas', 'Alubias blancas', 'kg'),
  _RetailProduct('anacardos', 'Anacardos', 'kg'),
  _RetailProduct('apio', 'Apio', 'kg'),
  _RetailProduct('arroz-integral', 'Arroz integral', 'kg'),
  _RetailProduct('barra-de-pan', 'Barra de pan', 'ud'),
  _RetailProduct('batido-de-proteinas', 'Batido de proteínas', 'L'),
  _RetailProduct('bebida-de-almendras', 'Bebida de almendras', 'L'),
  _RetailProduct('cacahuetes', 'Cacahuetes', 'kg'),
  _RetailProduct('calabaza', 'Calabaza', 'kg'),
  _RetailProduct('caldo-de-verduras', 'Caldo de verduras', 'L'),
  _RetailProduct('cereales-de-maiz', 'Cereales de maíz', 'kg'),
  _RetailProduct('ciruelas', 'Ciruelas', 'kg'),
  _RetailProduct('coliflor', 'Coliflor', 'kg'),
  _RetailProduct('cuscus', 'Cuscús', 'kg'),
  _RetailProduct('crema-de-cacahuete', 'Crema de cacahuete', 'kg'),
  _RetailProduct('fideos-de-arroz', 'Fideos de arroz', 'kg'),
  _RetailProduct('frambuesas', 'Frambuesas', 'kg'),
  _RetailProduct('gambas', 'Gambas', 'kg'),
  _RetailProduct('granola', 'Granola', 'kg'),
  _RetailProduct('harina-de-trigo', 'Harina de trigo', 'kg'),
  _RetailProduct('judias-rojas', 'Judías rojas', 'kg'),
  _RetailProduct('kefir', 'Kéfir', 'L'),
  _RetailProduct('kiwi', 'Kiwi', 'kg'),
  _RetailProduct('lechuga', 'Lechuga', 'kg'),
  _RetailProduct('lentejas-cocidas', 'Lentejas cocidas', 'kg'),
  _RetailProduct('maiz-dulce', 'Maíz dulce', 'kg'),
  _RetailProduct('mandarinas', 'Mandarinas', 'kg'),
  _RetailProduct('mango', 'Mango', 'kg'),
  _RetailProduct('mejillones', 'Mejillones', 'kg'),
  _RetailProduct('melon', 'Melón', 'kg'),
  _RetailProduct('mermelada', 'Mermelada', 'kg'),
  _RetailProduct('nata-de-cocinar', 'Nata de cocinar', 'L'),
  _RetailProduct('pistachos', 'Pistachos', 'kg'),
  _RetailProduct('muslos-de-pollo', 'Muslos de pollo', 'kg'),
  _RetailProduct('puerro', 'Puerro', 'kg'),
  _RetailProduct('queso-fresco', 'Queso fresco', 'kg'),
  _RetailProduct('ricotta', 'Ricotta', 'kg'),
  _RetailProduct('sandia', 'Sandía', 'kg'),
  _RetailProduct('seitan', 'Seitán', 'kg'),
  _RetailProduct('salsa-de-soja', 'Salsa de soja', 'L'),
  _RetailProduct('tempeh', 'Tempeh', 'kg'),
  _RetailProduct('tortitas-de-arroz', 'Tortitas de arroz', 'ud'),
  _RetailProduct('trucha', 'Trucha', 'kg'),
  _RetailProduct('verduras-congeladas', 'Verduras congeladas', 'kg'),
  _RetailProduct('vinagre', 'Vinagre', 'L'),
  _RetailProduct('yogur-alto-en-proteina', 'Yogur alto en proteína', 'kg'),
  _RetailProduct('yogur-de-soja', 'Yogur de soja', 'kg'),
];

class RetailOffer {
  const RetailOffer(
    this.label,
    this.packageSize,
    this.cents,
    this.date,
    this.macros,
  );
  final String label, date;
  final double packageSize;
  final int cents;
  final List<double> macros;

  Map<String, Object> toJson() => {
    'label': label,
    'date': date,
    'packageSize': packageSize,
    'cents': cents,
    'macros': macros,
  };

  factory RetailOffer.fromJson(Map<String, dynamic> json) => RetailOffer(
    json['label'] as String,
    (json['packageSize'] as num).toDouble(),
    json['cents'] as int,
    json['date'] as String,
    (json['macros'] as List)
        .cast<num>()
        .map((value) => value.toDouble())
        .toList(),
  );

  String macrosFor(double amount, String unit) {
    final values = macros
        .map((value) => _number(value * (unit == 'ud' ? amount : amount * 10)))
        .toList();
    return '${values[0]} kcal · P ${values[1]} g · HC ${values[2]} g · G ${values[3]} g';
  }
}

String _retailAmount(double amount, String unit) {
  if (unit != 'ud' && amount < 1) {
    return '${_number(amount * 1000)} ${unit == 'kg' ? 'g' : 'ml'}';
  }
  return '${_number(amount)} $unit';
}

const _eggPacks = {
  6: 'Media docena',
  12: '1 docena',
  18: '1½ docenas',
  24: '2 docenas',
};

String _productAmount(_RetailProduct product, double amount) {
  if (product.id != 'huevos') return _retailAmount(amount, product.unit);
  final pack = _eggPacks[amount];
  if (pack != null) return '$pack · ${amount.toInt()} huevos';
  return amount == 1 ? '1 huevo' : '${_number(amount)} huevos';
}

Widget _eggPackPicker(ValueChanged<int> change, {double? selected}) => Wrap(
  spacing: 8,
  runSpacing: 6,
  children: [
    for (final pack in _eggPacks.entries)
      ChoiceChip(
        label: Text('${pack.value} (${pack.key})'),
        selected: selected == pack.key,
        onSelected: (_) => change(pack.key),
      ),
  ],
);

class _WeighProductDialog extends StatefulWidget {
  const _WeighProductDialog(this.product, this.initial);
  final _RetailProduct product;
  final double initial;

  @override
  State<_WeighProductDialog> createState() => _WeighProductDialogState();
}

class _WeighProductDialogState extends State<_WeighProductDialog> {
  final _form = GlobalKey<FormState>();
  late final _amount = TextEditingController(text: _measure(widget.initial));
  final _tare = TextEditingController();
  late String _unit = widget.product.unit;
  bool _useTare = false;

  String _measure(double value) => value
      .toStringAsFixed(4)
      .replaceFirst(RegExp(r'\.?0+$'), '')
      .replaceAll('.', ',');
  double get _factor => _unit == 'g' || _unit == 'ml' ? 1000 : 1;
  double get _net =>
      ((_decimal(_amount.text) ?? 0) -
          (_useTare ? (_decimal(_tare.text) ?? 0) : 0)) /
      _factor;

  @override
  void dispose() {
    _amount.dispose();
    _tare.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final base = widget.product.unit;
    final units = switch (base) {
      'kg' => ['g', 'kg'],
      'L' => ['ml', 'L'],
      _ => ['ud'],
    };
    const keyboard = TextInputType.numberWithOptions(decimal: true);
    return AlertDialog(
      title: _groceryEditorTitle(
        context,
        widget.product.id,
        widget.product.name,
        'Cantidad de compra',
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      scrollable: true,
      content: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (widget.product.id == 'huevos') ...[
              const Text('Formatos habituales'),
              _eggPackPicker(
                (count) => setState(() => _amount.text = '$count'),
                selected: _net,
              ),
              const SizedBox(height: 8),
            ],
            if (base != 'ud' && !_useTare)
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  for (final amount in const [.25, .5, 1.0])
                    ChoiceChip(
                      label: Text(_retailAmount(amount, base)),
                      selected: _net == amount,
                      onSelected: (_) => setState(
                        () => _amount.text = _measure(amount * _factor),
                      ),
                    ),
                ],
              ),
            if (units.length > 1)
              DropdownButtonFormField<String>(
                menuMaxHeight: 360,
                borderRadius: const BorderRadius.all(Radius.circular(16)),
                initialValue: _unit,
                decoration: const InputDecoration(
                  labelText: 'Unidad de medida',
                ),
                items: [
                  for (final unit in units)
                    DropdownMenuItem(value: unit, child: Text(unit)),
                ],
                onChanged: (unit) {
                  final old = _factor;
                  setState(() {
                    _unit = unit!;
                    _amount.text = _measure(
                      (_decimal(_amount.text) ?? 0) / old * _factor,
                    );
                    if (_tare.text.isNotEmpty) {
                      _tare.text = _measure(
                        (_decimal(_tare.text) ?? 0) / old * _factor,
                      );
                    }
                  });
                },
              ),
            TextFormField(
              controller: _amount,
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.scale_outlined),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                labelText: _useTare
                    ? 'Peso con recipiente ($_unit)'
                    : 'Cantidad ($_unit)',
              ),
              keyboardType: keyboard,
              onChanged: (_) => setState(() {}),
              validator: (text) {
                final amount = _decimal(text ?? '');
                if (amount == null ||
                    !amount.isFinite ||
                    !_net.isFinite ||
                    _net <= 0 ||
                    _net > 999) {
                  return 'Introduce una cantidad neta mayor que cero';
                }
                if (base == 'ud' && amount != amount.roundToDouble()) {
                  return 'Usa unidades enteras';
                }
                return null;
              },
            ),
            if (base == 'kg')
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Descontar el recipiente (tara)'),
                value: _useTare,
                onChanged: (value) => setState(() => _useTare = value!),
              ),
            if (_useTare)
              TextFormField(
                controller: _tare,
                decoration: InputDecoration(
                  labelText: 'Peso del recipiente ($_unit)',
                ),
                keyboardType: keyboard,
                onChanged: (_) => setState(() {}),
                validator: (value) =>
                    _validDecimal(value, min: 0, max: 999 * _factor),
              ),
            if (_net.isFinite && _net > 0)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Container(
                  alignment: Alignment.centerLeft,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: _colors(context).primaryContainer,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    'Cantidad neta · ${_productAmount(widget.product, _net)}',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: _colors(context).onSurface,
                    ),
                  ),
                ),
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
            if (_form.currentState!.validate()) Navigator.pop(context, _net);
          },
          child: Text(widget.initial == 0 ? 'Añadir a la cesta' : 'Guardar'),
        ),
      ],
    );
  }
}

class _RetailOfferPage extends StatefulWidget {
  const _RetailOfferPage(this.product, this.journal);
  final _RetailProduct product;
  final FoodJournal journal;

  @override
  State<_RetailOfferPage> createState() => _RetailOfferPageState();
}

class _RetailOfferPageState extends State<_RetailOfferPage> {
  final _form = GlobalKey<FormState>();
  String _store = _retailStores.keys.first;
  final _fields = List.generate(7, (_) => TextEditingController());
  bool _saving = false;
  String get _key => '$_store/${widget.product.id}';
  bool get _pieces => widget.product.unit == 'ud';
  double get _factor => _pieces ? 1 : 1000;
  RetailOffer? get _offer => widget.journal.retailOffers[_key];

  @override
  void initState() {
    super.initState();
    _fill();
  }

  void _fill() {
    final offer = _offer;
    final values = [
      offer?.label ?? '',
      offer == null ? '' : _number(offer.packageSize * _factor),
      offer == null ? '' : _number(offer.cents / 100),
      for (var i = 0; i < 4; i++)
        offer == null || offer.macros.isEmpty ? '' : _number(offer.macros[i]),
    ];
    for (var i = 0; i < _fields.length; i++) {
      _fields[i].text = values[i];
    }
  }

  @override
  void dispose() {
    for (final controller in _fields) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || !_form.currentState!.validate()) return;
    setState(() => _saving = true);
    final offer = RetailOffer(
      _fields[0].text.trim(),
      _decimal(_fields[1].text)! / _factor,
      (_decimal(_fields[2].text)! * 100).round(),
      _dayKey(DateTime.now()),
      _fields
          .skip(3)
          .map((field) => _decimal(field.text))
          .whereType<double>()
          .toList(),
    );
    final ok = await _saveFoodData(
      context,
      () => widget.journal.setRetailOffer(_key, offer),
    );
    if (!mounted) return;
    if (ok) {
      Navigator.pop(context);
    } else {
      setState(() => _saving = false);
    }
  }

  String? _validate(int index, String? text) {
    if (index == 0) return _requiredText(text);
    if (index >= 3 &&
        _fields.skip(3).every((field) => field.text.trim().isEmpty)) {
      return null;
    }
    final maximum = index == 1
        ? 999 * _factor
        : (index >= 4 && !_pieces ? 100.0 : 10000.0);
    final invalid = _validDecimal(
      text,
      min: index == 1 ? .01 : 0,
      max: maximum,
    );
    if (invalid != null) return invalid;
    if (index == 1 && _pieces) {
      final amount = _decimal(text!)!;
      if (amount != amount.roundToDouble()) return 'Usa unidades enteras';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final unit = switch (widget.product.unit) {
      'kg' => 'g',
      'L' => 'ml',
      _ => 'ud',
    };
    final basis = _pieces ? 'por unidad' : 'por 100 $unit';
    final labels = [
      'Marca o variedad',
      'Cantidad del envase ($unit)',
      'Precio del envase (€)',
      'Energía (kcal)',
      'Proteína (g)',
      'Hidratos (g)',
      'Grasa (g)',
    ];
    return _SectionPage(
      maxWidth: 620,
      appBar: AppBar(title: Text(widget.product.name)),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620),
          child: Form(
            key: _form,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Precios y macros por tienda',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  DropdownButtonFormField<String>(
                    menuMaxHeight: 360,
                    borderRadius: const BorderRadius.all(Radius.circular(16)),
                    initialValue: _store,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Supermercado',
                    ),
                    items: [
                      for (final store in _retailStores.entries)
                        DropdownMenuItem(
                          value: store.key,
                          child: Text(store.value),
                        ),
                    ],
                    onChanged: _saving
                        ? null
                        : (value) => setState(() {
                            _store = value!;
                            _fill();
                          }),
                  ),
                  for (var i = 0; i < labels.length; i++) ...[
                    if (i == 1 && widget.product.id == 'huevos') ...[
                      const SizedBox(height: 10),
                      const Text('Formato del envase'),
                      _eggPackPicker(
                        (count) => setState(() => _fields[1].text = '$count'),
                        selected: _decimal(_fields[1].text),
                      ),
                    ],
                    if (i == 3) ...[
                      const SizedBox(height: 18),
                      Text(
                        'Etiqueta $basis',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const Text(
                        'Completa los cuatro valores para calcular los macros de tu cantidad.',
                      ),
                    ],
                    TextFormField(
                      controller: _fields[i],
                      decoration: InputDecoration(labelText: labels[i]),
                      keyboardType: i == 0
                          ? TextInputType.text
                          : const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                      validator: (text) => _validate(i, text),
                    ),
                  ],
                  if (_offer case final offer?) ...[
                    const SizedBox(height: 14),
                    Card(
                      color: _colors(context).primaryContainer,
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Text(
                          [
                            'Tu ficha guardada · ${offer.date}',
                            if (offer.macros.length == 4)
                              offer.macrosFor(
                                widget.journal.retailBasket[widget
                                        .product
                                        .id] ??
                                    1,
                                widget.product.unit,
                              ),
                            '${_euros(offer.cents)} por envase',
                          ].join('\n'),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 20),
                  FilledButton(
                    onPressed: _saving ? null : _save,
                    child: const Text('Guardar ficha de tienda'),
                  ),
                  if (_offer != null)
                    TextButton(
                      onPressed: _saving
                          ? null
                          : () async {
                              setState(() => _saving = true);
                              final ok = await _saveFoodData(
                                context,
                                () => widget.journal.setRetailOffer(_key, null),
                              );
                              if (mounted) {
                                setState(() {
                                  _saving = false;
                                  if (ok) _fill();
                                });
                              }
                            },
                      child: const Text('Quitar ficha de tienda'),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

Widget _groceryEditorTitle(
  BuildContext context,
  String item,
  String title,
  String description,
) => Row(
  children: [
    _ProductPhoto(item, size: 52),
    const SizedBox(width: 12),
    Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: Theme.of(context).textTheme.titleLarge
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 3),
          Text(description, style: Theme.of(context).textTheme.bodyMedium),
        ],
      ),
    ),
  ],
);
