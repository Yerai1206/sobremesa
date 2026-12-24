part of 'main.dart';

ProfilePreferences? _systemPrefs;
const _settings = 'sobremesa.settings.';
String _secondaryPrice(num cents) {
  final unit = _systemPrefs?.getString('${_settings}currency') ?? 'EUR';
  final rate = _systemPrefs?.getDouble('${_settings}rate.$unit');
  return unit == 'EUR' || rate == null
      ? ''
      : ' (≈ ${_number(cents * rate / 100)} $unit)';
}

String _stockDisplay(PantryItem i) {
  final unit = _systemPrefs?.getString('${_settings}mass') ?? 'original';
  if (i.amount == null || unit == 'original' || !['g', 'kg'].contains(i.unit))
    return i.stock;
  final g = i.amount! * (i.unit == 'kg' ? 1000 : 1);
  return '${_number(unit == 'kg'
      ? g / 1000
      : unit == 'oz'
      ? g / 28.349523125
      : g)} $unit';
}

Map<String, Object?> _personalExport(ProfilePreferences p) => {
  'version': 1,
  'exportedAt': DateTime.now().toUtc().toIso8601String(),
  'local': {
    for (final k in p.getKeys())
      if (k.startsWith('sobremesa.') && !k.startsWith('sobremesa.auth.') && !k.startsWith('sobremesa.sync.') && !k.startsWith('sobremesa.backup.'))
        k: p.get(k),
  },
  'shopping': shoppingStorage(p.scope),
};

class _SystemSettings extends StatefulWidget {
  const _SystemSettings(this.shell);
  final _SobremesaShellState shell;
  @override
  State<_SystemSettings> createState() => _SettingsState();
}

class _SettingsState extends State<_SystemSettings> {
  FoodJournal get j => widget.shell._journal;
  ProfilePreferences get p => j._preferences!;
  String tr(String es, String en) =>
      p.getString('${_settings}language') == 'en' ? en : es;
  String option(String key, String fallback) =>
      p.getString('$_settings$key') ?? fallback;
  Future<void> put(String key, String v) async {
    await p.setString('$_settings$key', v);
    if (mounted) setState(() {});
  }

  Widget select(
    String key,
    String label,
    Map<String, String> values,
    String fallback,
  ) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
    child: DropdownButtonFormField<String>(
      decoration: InputDecoration(labelText: label),
      isExpanded: true,
      menuMaxHeight: 360,
      borderRadius: const BorderRadius.all(Radius.circular(16)),
      key: ValueKey('$key/${option(key, fallback)}'),
      initialValue: option(key, fallback),
      items: [
        for (final e in values.entries)
          DropdownMenuItem(value: e.key, child: Text(e.value)),
      ],
      onChanged: (v) async {
        if (v == null) return;
        if (key == 'currency' && v != 'EUR') {
          final s = await _foodInput(
            context,
            title: tr('Cambio manual', 'Manual exchange rate'),
            label: '1 EUR → $v',
            initial: _number(p.getDouble('${_settings}rate.$v') ?? 1),
            validator: (s) => _validDecimal(s, min: 0.0001, max: 100000),
          );
          if (s == null) return;
          await p.setDouble('${_settings}rate.$v', _decimal(s)!);
        }
        await put(key, v);
      },
    ),
  );
  Future<void> erase() async {
    final answer = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(
          tr(
            '¿Eliminar los datos de este dispositivo?',
            'Delete data on this device?',
          ),
        ),
        content: Text(
          tr(
            'Se borrarán el diario, los hogares, las compras y los ajustes de Sobremesa. Esta acción es permanente.',
            'Your journal, households, shopping data and settings will be permanently deleted.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(tr('Cancelar', 'Cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(tr('Eliminar mis datos', 'Delete my data')),
          ),
        ],
      ),
    );
    if (answer != true || !mounted) return;
    final app = context.findAncestorStateOfType<_SobremesaAppState>()!;
    await j._pending;
    for (final k
        in p.getKeys().where((k) => k.startsWith('sobremesa.')).toList()) {
      if (!await p.remove(k)) throw StateError('Borrado incompleto');
    }
    clearShoppingStorage(p.scope);
    chefDevice('reset');
    if (!mounted) return;
    Navigator.of(context).popUntil((r) => r.isFirst);
    app.setState(() {
      app.shell = GlobalKey<_SobremesaShellState>();
      app.largeText = false;
      app.mode = ThemeMode.system;
    });
  }

  @override
  Widget build(BuildContext context) => _SectionPage(
    appBar: AppBar(title: Text(tr('Ajustes', 'Settings'))),
    body: ListView(
      padding: const EdgeInsets.only(bottom: 40),
      children: [
        Padding(padding:const EdgeInsets.fromLTRB(16,16,16,8),child:Text(tr('Tu cuenta y tu cocina','Account and kitchen'),style:Theme.of(context).textTheme.titleLarge)),
        if (context.findAncestorStateOfType<_AccountGateState>() case final gate?) ListTile(leading: const Icon(Icons.logout), title: const Text('Cerrar sesión'), onTap: gate.logout),
        ListTile(
          leading:const Icon(Icons.manage_accounts_outlined),
          title: Text(
            tr(
              'Datos personales y preferencias',
              'Personal and cooking preferences',
            ),
          ),
          subtitle: Text(
            tr(
              'Nombre, electrodomésticos, alergias, presupuesto y supermercados',
              'Name, appliances, allergies, budget and stores',
            ),
          ),
          onTap: widget.shell._openKitchenQuiz,
        ),
        ListTile(
          leading:const Icon(Icons.balance),
          title: Text(
            tr(
              'Objetivos y perfiles nutricionales',
              'Goals and nutrition profiles',
            ),
          ),
          onTap: widget.shell._openBalance,
        ),
        ListTile(
          leading:const Icon(Icons.home_outlined),
          title: Text(tr('Gestionar hogares', 'Manage households')),
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => _TablePage(
                widget.shell._assistantHome,
                1,
                (r) => _recipeCost(j, r),
              ),
            ),
          ),
        ),
        select('language', tr('Idioma de los ajustes', 'Settings language'), {
          'es': 'Español',
          'en': 'English',
        }, 'es'),
        select('currency', tr('Moneda de referencia', 'Reference currency'), {
          'EUR': 'EUR',
          'USD': 'USD',
          'GBP': 'GBP',
        }, 'EUR'),
        select(
          'mass',
          tr('Peso en fichas de despensa', 'Pantry weight display'),
          {
            'original': tr('Original', 'Original'),
            'g': 'g',
            'kg': 'kg',
            'oz': 'oz',
          },
          'original',
        ),
        ListTile(
          title: Text(tr('Tema visual', 'Appearance')),
          trailing: const _AppearanceMenu(),
        ),
        const _ReadingPreference(),
        ListTile(
          title: Text(tr('Privacidad de avisos', 'Notification privacy')),
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => _NoticePage(j)),
          ),
        ),
        ExpansionTile(
          title: Text(tr('Ayuda', 'Help')),
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                tr(
                  'Tu perfil se abre al iniciar sesión. El historial está en Inicio → Mi actividad. Exporta una copia antes de borrar tus datos.',
                  'Sign in to open your profile. Find your history under Inicio → Mi actividad. Export a copy before deleting your data.',
                ),
              ),
            ),
          ],
        ),
        ListTile(
          title: Text(tr('Conoce Sobremesa y sus planes', 'Explore Sobremesa and its plans')),
          onTap: () => launchUrl(Uri.https('yerai1206.github.io','/sobremesa/conoce/'),mode:LaunchMode.externalApplication),
        ),
        ListTile(
          title: Text(tr('Enviar comentarios', 'Send feedback')),
          subtitle: Text(
            tr(
              'Abre GitHub para revisar y publicar tu comentario.',
              'Open GitHub to review and submit feedback.',
            ),
          ),
          onTap: () => launchUrl(
            Uri.https('github.com', '/Yerai1206/sobremesa/issues/new', {'template':'prueba-de-uso.md'}),
            mode: LaunchMode.externalApplication,
          ),
        ),
        ListTile(
          title: Text(tr('Exportar mis datos', 'Export my data')),
          onTap: () async {
            final s = const JsonEncoder.withIndent('  ')
                .convert(_personalExport(p));
            if (kIsWeb) {
              downloadText(s, 'sobremesa-personal.json', 'application/json');
            } else {
              await Clipboard.setData(ClipboardData(text: s));
              if (context.mounted)
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      tr(
                        'Copia JSON en el portapapeles',
                        'JSON copied to clipboard',
                      ),
                    ),
                  ),
                );
            }
          },
        ),
        ListTile(
          title: Text(
            tr('Eliminar mis datos personales', 'Delete my personal data'),
          ),
          onTap: erase,
        ),
      ],
    ),
  );
}
