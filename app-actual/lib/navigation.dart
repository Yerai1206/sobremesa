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
  const _ActionStrip({
    required this.children,
    this.fill = false,
    this.wrap = false,
  });
  final List<Widget> children;
  final bool fill, wrap;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      if (fill &&
          box.maxWidth >=
              children.length *
                  MediaQuery.textScalerOf(context).scale(16) *
                  15) {
        return Row(
          spacing: 16,
          children: [for (final child in children) Expanded(child: child)],
        );
      }
      if (wrap) {
        final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
        final minWidth = (fill ? 208 : 132) * scale;
        if (box.maxWidth >= children.length * (minWidth + 8)) {
          return Row(
            spacing: 8,
            children: [for (final child in children) Expanded(child: child)],
          );
        }
        final columns =
            children.length.isEven && box.maxWidth >= (fill ? 432 : 260) * scale
            ? 2
            : 1;
        return Column(
          spacing: 8,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (int i = 0; i < children.length; i += columns)
              if (columns == 1)
                children[i]
              else
                IntrinsicHeight(
                  child: Row(
                    spacing: 8,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: children[i]),
                      Expanded(child: children[i + 1]),
                    ],
                  ),
                ),
          ],
        );
      }
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(spacing: 16, children: children),
      );
    },
  );
}

class _MenuTabs extends StatelessWidget {
  const _MenuTabs(this.index, this.select);
  final int index;
  final ValueChanged<int> select;
  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
    scrollDirection: Axis.horizontal,
    child: Row(
      children: [
        for (final (page, label) in _menuPages)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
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
    final show = topRoute is PageRoute && !topRoute.isFirst;
    WidgetsBinding.instance.addPostFrameCallback((_) => visible.value = show);
  }
}

class _KitchenSidebar extends StatelessWidget {
  const _KitchenSidebar(this.shell);
  final _SobremesaShellState shell;

  @override
  Widget build(BuildContext context) {
    final colors = _colors(context);
    return Container(
      width: 216,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        border: Border(right: BorderSide(color: colors.outlineVariant)),
      ),
      child: CustomScrollView(
        slivers: [
          SliverFillRemaining(
            hasScrollBody: false,
            child: Column(
              key: const ValueKey('top-destinations'),
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const _BrandLockup(),
                const SizedBox(height: 32),
                for (final (i, link) in _primaryLinks.indexed)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Semantics(
                      selected: shell._primaryIndex == i,
                      child: TextButton(
                        onPressed: () => shell._selectPrimary(i),
                        style: TextButton.styleFrom(
                          shape: _TableStyle.control,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 12,
                          ),
                          backgroundColor: shell._primaryIndex == i
                              ? colors.primaryContainer
                              : null,
                          foregroundColor: shell._primaryIndex == i
                              ? colors.primary
                              : colors.onSurfaceVariant,
                        ),
                        child: Row(
                          spacing: 12,
                          children: [
                            _TableIcon(link.$1),
                            Expanded(child: Text(link.$2)),
                            if (shell._primaryIndex == i)
                              Icon(
                                Icons.circle,
                                size: 8,
                                color: colors.secondary,
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                const Spacer(),
                const Divider(),
                TextButton.icon(
                  style: TextButton.styleFrom(shape: _TableStyle.control),
                  onPressed: () => Navigator.push(
                    shell.context,
                    MaterialPageRoute(builder: (_) => _SystemSettings(shell)),
                  ),
                  icon: const Icon(Icons.settings_outlined, size: 20),
                  label: const Text('Ajustes'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _NavigationTools extends StatelessWidget {
  const _NavigationTools({
    required this.state,
    this.inShell = false,
    this.sidebar = false,
  });
  final _SobremesaShellState? state;
  final bool inShell, sidebar;

  Future<void> open(bool search) async {
    final state = this.state;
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
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final wide = box.maxWidth >= 680;
      final singleRow =
          box.maxWidth >= 1080 &&
          MediaQuery.textScalerOf(context).scale(16) <= box.maxWidth / 64;
      final shell = state;
      final showNav = wide && shell != null;
      final primary = shell?._primaryIndex;
      final colors = _colors(context);
      Widget destinations() => Row(
        key: const ValueKey('top-destinations'),
        children: [
          for (final (i, link) in _primaryLinks.indexed)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Semantics(
                  selected: primary == i,
                  child: TextButton(
                    style: TextButton.styleFrom(
                      backgroundColor: primary == i
                          ? colors.primaryContainer
                          : null,
                      foregroundColor: primary == i
                          ? colors.primary
                          : colors.onSurfaceVariant,
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                    ),
                    onPressed: () => shell?._selectPrimary(i),
                    child: Text(link.$2),
                  ),
                ),
              ),
            ),
        ],
      );
      Widget tool(
        String label,
        IconData icon,
        VoidCallback action, {
        bool filled = false,
      }) {
        final child = filled
            ? IconButton.filledTonal(
                key: ValueKey(label),
                onPressed: action,
                icon: Icon(icon, semanticLabel: inShell ? null : label),
              )
            : IconButton(
                key: ValueKey(label),
                onPressed: action,
                icon: Icon(icon, semanticLabel: inShell ? null : label),
              );
        return inShell ? Tooltip(message: label, child: child) : child;
      }

      if (sidebar)
        return _HomeFrame(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Row(
              spacing: 12,
              children: [
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    shape: _TableStyle.control,
                    side: BorderSide(color: colors.outlineVariant),
                    foregroundColor: colors.onSurfaceVariant,
                  ),
                  onPressed: () => open(true),
                  icon: const Icon(Icons.search),
                  label: const Text('Buscar'),
                ),
                Expanded(
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: () => open(false),
                      icon: const _TableIcon('consejos'),
                      label: const Text('Asistente Sobremesa'),
                    ),
                  ),
                ),
                const _AppearanceMenu(),
              ],
            ),
          ),
        );
      return Padding(
        padding: EdgeInsets.symmetric(horizontal: wide ? 24 : 12, vertical: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                if (inShell && wide)
                  const SizedBox.shrink()
                else if (showNav && singleRow) ...[
                  const SizedBox(width: 174, child: _BrandLockup()),
                  const SizedBox(width: 16),
                  Expanded(child: destinations()),
                  const SizedBox(width: 16),
                ] else
                  const Expanded(child: _BrandLockup()),
                if (wide)
                  SizedBox(
                    width: 118,
                    child: OutlinedButton.icon(
                      onPressed: () => open(true),
                      icon: const Icon(Icons.search),
                      label: const Text('Buscar'),
                    ),
                  )
                else
                  tool('Buscar', Icons.search, () => open(true)),
                if (inShell && wide)
                  const Spacer()
                else
                  const SizedBox(width: 12),
                if (wide)
                  SizedBox(
                    width: 248,
                    child: FilledButton.tonalIcon(
                      onPressed: () => open(false),
                      icon: const _TableIcon('consejos'),
                      label: const Text('Asistente Sobremesa'),
                    ),
                  )
                else
                  tool(
                    'Asistente Sobremesa',
                    Icons.chat_bubble_outline,
                    () => open(false),
                    filled: true,
                  ),
                if (inShell) ...[
                  const SizedBox(width: 8),
                  const _AppearanceMenu(),
                ],
              ],
            ),
            if (showNav && !singleRow) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  if (inShell)
                    const Padding(
                      padding: EdgeInsets.only(right: 8),
                      child: _BrandLockup(compact: true),
                    ),
                  Expanded(child: destinations()),
                ],
              ),
            ],
          ],
        ),
      );
    },
  );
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
                ListTile(
                  leading: const Icon(Icons.chat_outlined),
                  title: const Text('Conversar con Sobremesa'),
                  onTap: () => Navigator.pop<VoidCallback>(
                    context,
                    () => Navigator.push(
                      state.context,
                      MaterialPageRoute(
                        builder: (_) => _KitchenAssistant(
                          state._assistantHome,
                          (r) => _recipeCost(state._journal, r),
                        ),
                      ),
                    ),
                  ),
                ),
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
