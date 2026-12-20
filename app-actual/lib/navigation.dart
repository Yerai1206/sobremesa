part of 'main.dart';

const _primaryPages = [0, 2, 1, 6, 5];
const _primaryLinks = [
  ('inicio', 'Inicio'),
  ('menu', 'Menú'),
  ('almacen', 'Nevera'),
  ('super', 'Compra'),
  ('perfil', 'Perfil'),
];
const _menuPages = [(2, 'Recetas'), (3, 'Planificar'), (4, 'Menú semanal')];

class _ActionStrip extends StatelessWidget {
  const _ActionStrip({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Row(spacing: 14, children: children),
  );
}

class _MenuTabs extends StatelessWidget {
  const _MenuTabs(this.index, this.select);
  final int index;
  final ValueChanged<int> select;
  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
    scrollDirection: Axis.horizontal,
    child: Row(
      children: [
        for (final (page, label) in _menuPages)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: ChoiceChip(
              label: Text(label),
              selected: index == page,
              onSelected: (_) => select(page),
            ),
          ),
      ],
    ),
  );
}

class _ReadingPreference extends StatelessWidget {
  const _ReadingPreference();
  @override
  Widget build(BuildContext context) {
    final app = context.findAncestorStateOfType<_SobremesaAppState>();
    if (app == null) return const SizedBox.shrink();
    MediaQuery.textScalerOf(context);
    return SwitchListTile(
      title: const Text('Letra grande'),
      subtitle: const Text('Amplía el texto en toda la aplicación.'),
      value: app.largeText,
      onChanged: (value) => app.setLargeText(context, value),
    );
  }
}

class _ChromeObserver extends NavigatorObserver {
  final visible = ValueNotifier(false);
  @override
  void didChangeTop(Route<dynamic> topRoute, Route<dynamic>? previousTopRoute) {
    final show = topRoute is PageRoute;
    WidgetsBinding.instance.addPostFrameCallback((_) => visible.value = show);
  }
}

class _NavigationTools extends StatelessWidget {
  const _NavigationTools({required this.shell});
  final GlobalKey<_SobremesaShellState> shell;

  Future<void> open(bool search) async {
    final state = shell.currentState;
    if (state == null || !state._journal.ready || state._journal.readFailed)
      return;
    final action = await showModalBottomSheet<VoidCallback>(
      context: state.context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => _KitchenSheet(state: state, search: search),
    );
    if (state.mounted) action?.call();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
    final compact = box.maxWidth < 560;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: compact ? 12 : 24, vertical: 6),
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: _colors(context).outlineVariant))),
      child: Row(children: [
        _BrandLockup(compact: compact),
        SizedBox(width: compact ? 12 : 28),
        Expanded(flex: compact ? 4 : 7, child: OutlinedButton.icon(
          style: OutlinedButton.styleFrom(alignment: Alignment.centerLeft),
          onPressed: () => open(true),
          icon: const Icon(Icons.search),
          label: const Text('Buscar'),
        )),
        const SizedBox(width: 12),
        Expanded(flex: compact ? 6 : 3, child: TextButton.icon(
          onPressed: () => open(false),
          icon: const _TableIcon('consejos'),
          label: const Text('Asistente Sobremesa'),
        )),
      ]),
    );
  });
}

class _KitchenSheet extends StatefulWidget {
  const _KitchenSheet({required this.state, required this.search});
  final _SobremesaShellState state;
  final bool search;
  @override
  State<_KitchenSheet> createState() => _KitchenSheetState();
}

class _KitchenSheetState extends State<_KitchenSheet> {
  String query = '';
  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final term = _normalize(query);
    final items = <(String, String, VoidCallback)>[];
    void page(String title, String detail, int index) =>
        items.add((title, detail, () => state._selectPage(index)));
    if (widget.search) {
      for (var i = 0; i < _primaryLinks.length; i++) {
        page(_primaryLinks[i].$2, 'Apartado', _primaryPages[i]);
      }
      for (final (index, label) in _menuPages) {
        page(label, 'Menú', index);
      }
      page('Consejos', 'Perfil', 7);
      if (term.isNotEmpty) {
        for (final recipe in state._journal.recipes) {
          final ingredients = recipe.ingredients.map((i) => i.name).join(', ');
          if (_normalize('${recipe.name} $ingredients').contains(term)) {
            items.add((
              recipe.name,
              'Receta · $ingredients',
              () => state._openRecipe(recipe),
            ));
          }
        }
        for (final item in state._stock) {
          if (_normalize(item.name).contains(term)) {
            items.add((
              item.name,
              'Nevera · ${item.stock}',
              () {
                state._selectPage(1);
                final pantry = state._pantry.currentState;
                if (pantry != null && !pantry._saving) pantry._edit(item);
              },
            ));
          }
        }
        items.removeWhere(
          (item) => !_normalize('${item.$1} ${item.$2}').contains(term),
        );
      }
    } else {
      page('Qué cocinar hoy', 'Ver recetas según lo que tienes en casa', 2);
      page(
        'Revisar mi nevera',
        state._useSoon.isEmpty
            ? 'Consultar alimentos y fechas'
            : 'Revisar pronto · ${state._useSoon.take(3).join(", ")}',
        1,
      );
      page('Preparar el menú semanal', 'Organizar comidas para la semana', 4);
      page('Comparar la compra', 'Consultar productos y precios', 6);
      page('Ver mis consejos', 'Ideas adaptadas a mi plan', 7);
    }
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: FractionallySizedBox(
          heightFactor: .82,
          child: ListView(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        widget.search
                            ? 'Buscar en Sobremesa'
                            : 'Asistente Sobremesa',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ),
                    const CloseButton(),
                  ],
                ),
              ),
              if (widget.search)
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: TextField(
                    autofocus: true,
                    onChanged: (value) => setState(() => query = value),
                    decoration: const InputDecoration(
                      labelText: 'Apartado, receta o ingrediente',
                      prefixIcon: Icon(Icons.search),
                    ),
                  ),
                ),

              if (!widget.search)
                ListTile(leading: const Icon(Icons.chat_outlined), title: const Text('Conversar con Sobremesa'),
                  onTap: () => Navigator.pop<VoidCallback>(context, () => Navigator.push(state.context,
                    MaterialPageRoute(builder: (_) => _KitchenAssistant(state._assistantHome, (r) => _recipeCost(state._journal,r)))))),
              if (items.isEmpty)
                const ListTile(
                  title: Text('Sin resultados'),
                  subtitle: Text(
                    'Prueba con otro ingrediente, el nombre de una receta o un apartado.',
                  ),
                ),
              for (final (title, detail, action) in items)
                ListTile(
                  title: Text(title),
                  subtitle: Text(
                    detail,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.pop(context, action),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
