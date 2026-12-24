part of 'main.dart';

class _KitchenAssistant extends StatefulWidget {
  const _KitchenAssistant(this.home, this.cost);
  final HomePage home;
  final double? Function(Recipe) cost;
  @override
  State<_KitchenAssistant> createState() => _KitchenAssistantState();
}

class _KitchenAssistantState extends State<_KitchenAssistant> {
  final input = TextEditingController();
  final scroll = ScrollController();
  final messages = <({String who, String text})>[];
  Timer? microphone;
  int people = 1;
  int? minutes;
  double? budget;
  Set<String> ingredients = {};
  Recipe? last;
  bool working = false;
  FoodJournal get journal => widget.home.journal;
  void stopMic() {
    microphone?.cancel();
    if (microphone != null) chefDevice('off');
    microphone = null;
  }

  @override
  void dispose() {
    stopMic();
    input.dispose();
    scroll.dispose();
    super.dispose();
  }

  void dictate() {
    if (microphone != null) {
      stopMic();
      setState(() {});
      return;
    }
    if (!kIsWeb || chefDevice('mic') == 'unsupported') {
      say(
        'El dictado requiere un navegador compatible y permiso de micrófono.',
      );
      return;
    }
    microphone = Timer.periodic(const Duration(milliseconds: 350), (_) {
      final value = chefDevice('poll');
      if (value.isEmpty) return;
      stopMic();
      if (value.startsWith('!')) {
        say('El navegador no pudo iniciar el dictado.');
      } else {
        setState(() => input.text = value);
      }
    });
    setState(() {});
  }

  void say(String text, [String who = 'Sobremesa']) {
    if (!mounted) return;
    setState(() => messages.add((who: who, text: text)));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (scroll.hasClients) scroll.jumpTo(0);
    });
  }

  Future<bool> confirm(String text) async =>
      await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Confirmar cambio'),
          content: Text(text),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Confirmar'),
            ),
          ],
        ),
      ) ??
      false;
  Future<void> send() async {
    final raw = input.text.trim();
    if (raw.isEmpty || working) return;
    stopMic();
    input.clear();
    say(raw, 'Tú');
    setState(() => working = true);
    try {
      await respond(raw);
    } catch (_) {
      say('No he podido completar la consulta. Puedes volver a intentarlo.');
    } finally {
      if (mounted) setState(() => working = false);
    }
  }

  Future<void> respond(String raw) async {
    final q = _normalize(raw);
    if (q.contains('reinicia') || q.contains('empezar de nuevo')) {
      people = 1;
      budget = null;
      minutes = null;
      ingredients = {};
      last = null;
      say('Empezamos de nuevo.');
      return;
    }
    if (RegExp('^(a[nñ]ade|agrega|apunta|compra) ').hasMatch(q)) {
      final name = q
          .replaceFirst(RegExp('^(a[nñ]ade|agrega|apunta|compra) '), '')
          .replaceAll(RegExp(' (a|en) la lista( de (la )?compra)?'), '')
          .trim();
      if (name.isEmpty) {
        say('¿Qué producto quieres añadir?');
        return;
      }
      final products = (await _RetailCatalog.loadBundled()).products;
      final product =
          products.where((p) => _normalize(p.name) == name).firstOrNull ??
          _RetailProduct('asistente-${name.replaceAll(" ", "-")}', name, 'ud');
      if (!mounted) return;
      if (await confirm(
        'Añadir una unidad de ${product.name} a tu lista de compra.',
      )) {
        await journal._addRetailProduct(product);
        say('Añadido: ${product.name}.');
      } else {
        say('Acción cancelada.');
      }
      return;
    }
    if (q.contains('despensa') ||
        q.contains('que ingredientes') ||
        q.contains('que tengo')) {
      say(
        widget.home.stock.isEmpty
            ? 'La despensa está vacía.'
            : widget.home.stock.map((s) => '${s.name} · ${s.stock}').join('\n'),
      );
      return;
    }
    if (q.contains('presupuesto') && !RegExp(r'\d').hasMatch(q)) {
      final v = _remainingEuros(journal);
      say(
        v == null
            ? 'Todavía no has definido un presupuesto.'
            : 'Te quedan ${_number(v)} € en el periodo actual.',
      );
      return;
    }
    if (q.contains('favorit') || q.contains('guardad')) {
      final names = journal.recipes
          .where((r) => journal.favorites.contains(r.id))
          .map((r) => r.name);
      say(
        names.isEmpty ? 'Aún no tienes recetas favoritas.' : names.join('\n'),
      );
      return;
    }
    if (q.contains('preferenc')) {
      say(
        'Plan: ${journal.eatingPlan.label}. Exclusiones: ${journal.excluded.isEmpty ? "ninguna" : journal.excluded.join(", ")}.',
      );
      return;
    }
    final target = widget.home.boardRecipes
        .where((r) => q.contains(_normalize(r.name)))
        .firstOrNull;
    if (RegExp('nutric|caloria|proteina').hasMatch(q)) {
      final r = target ?? last;
      if (r == null) {
        say('Indica el nombre de una receta del tablero.');
        return;
      }
      say(
        '${r.name}: ${_number(r.kcalPerServing)} kcal por ración, calculadas a partir de las cantidades de la receta.',
      );
      return;
    }
    if (RegExp('sustitu|reemplaz|en vez de').hasMatch(q)) {
      const swaps = {
        'arroz': 'cuscús',
        'pollo': 'pavo',
        'pasta': 'arroz',
        'nata': 'yogur natural',
        'mantequilla': 'aceite de oliva',
      };
      final item = swaps.keys.where((s) => q.contains(s)).firstOrNull;
      say(
        item == null
            ? 'Tengo sustituciones para arroz, pasta, pollo, nata y mantequilla.'
            : 'Puedes probar ${swaps[item]} en lugar de $item. Ajusta la cocción y la cantidad a la receta.',
      );
      return;
    }
    if (q.startsWith('como ') || q.contains('pasos')) {
      final r = target ?? last;
      say(r == null ? 'Indica qué receta quieres preparar.' : r.steps);
      return;
    }
    final p = RegExp(
      r'(?:somos|para) (\d+)|(\d+) (?:personas|comensales|raciones)',
    ).firstMatch(q);
    if (p != null) people = int.parse((p[1] ?? p[2])!).clamp(1, 100);
    final t = RegExp(r'(\d+) min').firstMatch(q);
    if (t != null) minutes = int.parse(t[1]!);
    final b = RegExp(
      r'(\d+(?:[.,]\d+)?)\s*(?:€|euros?)',
      caseSensitive: false,
    ).firstMatch(raw);
    if (b != null) budget = _decimal(b[1]!);
    final available = widget.home.boardRecipes
        .expand((r) => r.ingredients)
        .map((i) => _normalize(i.name))
        .toSet();
    final mentioned = available.where((s) => _matchesName(q, s)).toSet();
    if (mentioned.isNotEmpty) ingredients = mentioned;
    int hits(Recipe r) => r.ingredients
        .where((i) => ingredients.contains(_normalize(i.name)))
        .length;
    final candidates =
        widget.home.boardRecipes
            .where(
              (r) =>
                  (minutes == null || (r.minutes ?? 99999) <= minutes!) &&
                  (budget == null ||
                      (widget.cost(r) ?? double.infinity) *
                              people /
                              r.servings <=
                          budget! * 100),
            )
            .toList()
          ..sort((a, b) => hits(b).compareTo(hits(a)));
    if (candidates.isEmpty) {
      say(
        'No encuentro recetas con tiempo y precio verificables para esos límites. Puedes cambiar los minutos o el importe, o escribir «empezar de nuevo».',
      );
      return;
    }
    final wantsMenu = RegExp('menu|planifica|programa|cambia|modifica')
        .hasMatch(q);
    if (wantsMenu) {
      final calendar = widget.home.calendar?.call();
      if (calendar == null || !calendar.ready || calendar.saving) {
        say('El calendario aún no está disponible.');
        return;
      }
      final kind = q.contains('cena') ? MealKind.cena : MealKind.comida;
      final start = DateUtils.dateOnly(DateTime.now())
          .add(Duration(days: RegExp('ma[nñ]ana').hasMatch(q) ? 1 : 0));
      final count =
          int.tryParse(RegExp(r'(\d+) dias').firstMatch(q)?[1] ?? '') ??
          (q.contains('semana') ? 7 : 1);
      if (count < 1 || count > 7) {
        say('Elige entre uno y siete días.');
        return;
      }
      final plan = <String, Recipe>{};
      for (int i = 0; i < count; i++) {
        final key = _dayKey(DateUtils.addDaysToDate(start, i)),
            day = calendar.days[key];
        if (day?.outside == true || day?.locks.contains(kind.name) == true) {
          say('El día $key está bloqueado o marcado para comer fuera.');
          return;
        }
        if (target != null && !candidates.contains(target)) {
          say('Esa receta queda fuera de los límites actuales.');
          return;
        }
        plan[key] = target ?? candidates[i % candidates.length];
      }
      final preview = plan.entries
          .map((e) => '${e.key} · ${kind.label}: ${e.value.name}')
          .join('\n');
      if (await confirm('Actualizar estas comidas del calendario:\n$preview')) {
        for (final e in plan.entries) {
          calendar.days.putIfAbsent(e.key, _MenuDay.new).dishes[kind.name] =
              e.value.id;
        }
        await calendar.commit();
        say(
          calendar.failed
              ? 'No se ha podido guardar el menú.'
              : 'Menú guardado.\n$preview',
        );
      } else {
        say('Acción cancelada.');
      }
      return;
    }
    if (q.contains('otr') && candidates.length > 1) candidates.remove(last);
    last = candidates.first;
    final r = last!, cents = widget.cost(r);
    say(
      '${r.name}\n$people raciones · ${r.minutes ?? "—"} min · ${cents == null ? "sin precio completo" : _euros(cents * people / r.servings)}\n${r.ingredients.map((i) => "${i.name} · ${_number(i.grams * people / r.servings)} g").join(", ")}\n${enoughStock(r, widget.home.stock, people) ? "Tienes todos los ingredientes en cantidad suficiente." : ""}',
    );
  }

  @override
  Widget build(BuildContext context) => _SectionPage(
    appBar: AppBar(title: const Text('Asistente Sobremesa')),
    body: SafeArea(
      child: Column(
        children: [
          Expanded(
            child: ListView(
              controller: scroll,
              reverse: messages.isNotEmpty,
              shrinkWrap: true,
              padding: const EdgeInsets.all(16),
              children: [
                if (messages.isEmpty)
                  Card(
                    margin: EdgeInsets.zero,
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const BowlLogo(),
                          const SizedBox(height: 16),
                          Text(
                            '¿En qué te ayudo?',
                            style: Theme.of(context).textTheme.headlineMedium,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Cuéntame qué tienes en la nevera, para cuántas personas cocinas y de cuánto tiempo dispones.',
                            style: Theme.of(context).textTheme.bodyLarge,
                          ),
                          const SizedBox(height: 16),
                          for (final prompt in [
                            'Somos 3, tengo pollo y arroz y dispongo de 20 minutos',
                            '¿Qué tengo en la despensa?',
                          ])
                            TextButton.icon(
                              icon: const Icon(Icons.north_west, size: 18),
                              label: Text(prompt),
                              onPressed: () {
                                input.value = TextEditingValue(
                                  text: prompt,
                                  selection: TextSelection.collapsed(
                                    offset: prompt.length,
                                  ),
                                );
                              },
                            ),
                        ],
                      ),
                    ),
                  ),
                for (final m in messages.reversed)
                  Align(
                    alignment: m.who == 'Tú'
                        ? Alignment.centerRight
                        : Alignment.centerLeft,
                    child: Container(
                      constraints: const BoxConstraints(maxWidth: 580),
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: m.who == 'Tú'
                            ? _colors(context).primaryContainer
                            : _colors(context).surfaceContainerLow,
                        border: Border.all(
                          color: _colors(context).outlineVariant,
                        ),
                        borderRadius: _TableStyle.panel.borderRadius,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 4,
                        children: [
                          Text(
                            m.who,
                            style: TextStyle(
                              color: _colors(context).primary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          SelectableText(
                            m.text,
                            style: Theme.of(context).textTheme.bodyLarge,
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 16),
            child: Row(
              spacing: 8,
              children: [
                IconButton(
                  tooltip: 'Dictar consulta',
                  onPressed: working ? null : dictate,
                  icon: Icon(microphone == null ? Icons.mic : Icons.stop),
                ),
                Expanded(
                  child: TextField(
                    controller: input,
                    onSubmitted: (_) => send(),
                    decoration: const InputDecoration(
                      hintText: 'Pregúntame lo que quieras…',
                    ),
                  ),
                ),
                IconButton.filled(
                  tooltip: 'Enviar',
                  onPressed: working ? null : send,
                  icon: const Icon(Icons.send),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
