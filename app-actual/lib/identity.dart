part of 'main.dart';

const _forest = Color(0xFF294538);
const _paper = Color(0xFFFAF6ED);
const _tomato = Color(0xFFAA402B);
const _night = Color(0xFF211F1B);
const _brandLine = 'La mesa está puesta.';

ColorScheme _colors(BuildContext context) => Theme.of(context).colorScheme;

abstract final class _TableStyle {
  static const desktop = 1040.0;
  static const content = 1120.0;
  static const page = content + 48;
  static const reading = 784.0;
  static const gap = 16.0;
  static const control = RoundedRectangleBorder(
    borderRadius: BorderRadius.all(Radius.circular(12)),
  );
  static const panel = RoundedRectangleBorder(
    borderRadius: BorderRadius.all(Radius.circular(16)),
  );
  static const numbers = TextStyle(
    fontFeatures: [FontFeature.tabularFigures()],
  );
}

/// Centra la barra, el contenido y las acciones de cada pantalla secundaria.
class _SectionPage extends StatelessWidget {
  const _SectionPage({
    required this.appBar,
    required this.body,
    this.bottomNavigationBar,
    this.maxWidth = _TableStyle.reading,
  });
  final PreferredSizeWidget appBar;
  final Widget body;
  final Widget? bottomNavigationBar;
  final double maxWidth;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: _colors(context).surface,
    child: Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: Scaffold(
          appBar: appBar,
          body: body,
          bottomNavigationBar: bottomNavigationBar,
        ),
      ),
    ),
  );
}

ThemeData _tableTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final scheme =
      ColorScheme.fromSeed(seedColor: _forest, brightness: brightness).copyWith(
        primary: dark ? const Color(0xFFB8D5B7) : _forest,
        onPrimary: dark ? _forest : Colors.white,
        primaryContainer: dark
            ? const Color(0xFF344238)
            : const Color(0xFFE6EBDF),
        onPrimaryContainer: dark ? const Color(0xFFDCECD6) : _forest,
        secondary: dark ? const Color(0xFFFFAB93) : _tomato,
        surface: dark ? _night : _paper,
        surfaceContainerLow: dark
            ? const Color(0xFF2C2923)
            : const Color(0xFFFFFCF6),
        surfaceContainerHighest: dark
            ? const Color(0xFF39352C)
            : const Color(0xFFEFE8DB),
        onSurface: dark ? _paper : const Color(0xFF282C25),
        onSurfaceVariant: dark
            ? const Color(0xFFC9C2B5)
            : const Color(0xFF5C6055),
        outlineVariant: dark
            ? const Color(0xFF544E42)
            : const Color(0xFFDCD5C6),
      );
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: 'Sobremesa Sans',
  );
  TextStyle editorial(double size) => TextStyle(
    fontFamily: 'Young Serif',
    fontSize: size,
    height: 1.15,
    letterSpacing: -.5,
    color: scheme.onSurface,
  );
  const corners = BorderRadius.all(Radius.circular(16));
  const shape = _TableStyle.panel;
  final border = OutlineInputBorder(
    borderRadius: corners,
    borderSide: BorderSide(color: scheme.outline),
  );
  final button = ButtonStyle(
    shape: const WidgetStatePropertyAll(_TableStyle.control),
    minimumSize: const WidgetStatePropertyAll(Size(48, 48)),
    padding: const WidgetStatePropertyAll(
      EdgeInsets.symmetric(horizontal: 20, vertical: 12),
    ),
  );
  return base.copyWith(
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      shape: _TableStyle.panel,
      elevation: 1,
      hoverElevation: 2,
      backgroundColor: scheme.primary,
      foregroundColor: scheme.onPrimary,
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: scheme.primary,
      linearTrackColor: scheme.surfaceContainerHighest,
    ),
    scaffoldBackgroundColor: scheme.surface,
    textTheme: base.textTheme.copyWith(
      headlineLarge: editorial(38),
      headlineMedium: editorial(30),
      headlineSmall: editorial(24),
      titleLarge: editorial(22),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: scheme.surface,
      foregroundColor: scheme.onSurface,
      surfaceTintColor: Colors.transparent,
      centerTitle: false,
      scrolledUnderElevation: 0,
      titleTextStyle: editorial(23),
    ),
    filledButtonTheme: FilledButtonThemeData(style: button),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: button.copyWith(
        side: WidgetStatePropertyAll(BorderSide(color: scheme.outlineVariant)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(style: button),
    iconButtonTheme: const IconButtonThemeData(
      style: ButtonStyle(minimumSize: WidgetStatePropertyAll(Size(44, 44))),
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: scheme.primary,
      selectionColor: scheme.primary.withValues(alpha: .22),
      selectionHandleColor: scheme.primary,
    ),
    scrollbarTheme: ScrollbarThemeData(
      radius: const Radius.circular(8),
      thickness: const WidgetStatePropertyAll(6),
      thumbColor: WidgetStatePropertyAll(scheme.primary.withValues(alpha: .45)),
    ),
    listTileTheme: ListTileThemeData(
      iconColor: scheme.secondary,
      subtitleTextStyle: base.textTheme.bodyMedium?.copyWith(
        color: scheme.onSurfaceVariant,
        height: 1.45,
      ),
      titleTextStyle: base.textTheme.titleMedium?.copyWith(
        color: scheme.onSurface,
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      minVerticalPadding: 8,
      horizontalTitleGap: 12,
    ),
    expansionTileTheme: ExpansionTileThemeData(
      tilePadding: const EdgeInsets.symmetric(horizontal: 16),
      iconColor: scheme.primary,
      shape: shape,
      collapsedShape: shape,
    ),
    cardTheme: CardThemeData(
      margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      elevation: 0,
      color: scheme.surfaceContainerLow,
      shape: shape.copyWith(side: BorderSide(color: scheme.outlineVariant)),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: scheme.surfaceContainerLow,
      shape: shape,
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: scheme.surfaceContainerLow,
      showDragHandle: true,
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: scheme.surfaceContainerLow,
      shape: shape,
    ),
    menuTheme: MenuThemeData(
      style: MenuStyle(
        backgroundColor: WidgetStatePropertyAll(scheme.surfaceContainerLow),
        shape: const WidgetStatePropertyAll(shape),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      filled: true,
      fillColor: scheme.surfaceContainerLow,
      border: border,
      enabledBorder: border,
      focusedBorder: border.copyWith(
        borderSide: BorderSide(color: scheme.primary, width: 2),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: scheme.surfaceContainerLow,
      selectedColor: scheme.primaryContainer,
      side: BorderSide(color: scheme.outlineVariant),
      shape: _TableStyle.control,
    ),
    dividerTheme: DividerThemeData(thickness: 1, color: scheme.outlineVariant),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: scheme.surfaceContainerLow,
      indicatorColor: scheme.primaryContainer,
      labelTextStyle: WidgetStatePropertyAll(
        TextStyle(color: scheme.onSurface, fontSize: 12),
      ),
    ),
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: scheme.surfaceContainerLow,
      indicatorColor: scheme.primaryContainer,
      selectedLabelTextStyle: TextStyle(
        color: scheme.primary,
        fontWeight: FontWeight.w700,
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: scheme.inverseSurface,
      contentTextStyle: TextStyle(color: scheme.onInverseSurface),
      behavior: SnackBarBehavior.floating,
      shape: shape,
    ),
  );
}

class SobremesaApp extends StatefulWidget {
  const SobremesaApp({super.key});
  @override
  State<SobremesaApp> createState() => _SobremesaAppState();
}

class _SobremesaAppState extends State<SobremesaApp> {
  var shell = GlobalKey<_SobremesaShellState>();
  final routes = _ChromeObserver();
  bool largeText = false;
  static const _textKey = 'sobremesa.largeText';
  ThemeMode mode = ThemeMode.system;
  static const _key = 'sobremesa.appearance.v1';

  @override
  void initState() {
    super.initState();
    _restore();
  }

  Future<void> _restore() async {
    try {
      final prefs = await ProfilePreferences.getInstance();
      _systemPrefs = prefs;
      final stored = prefs.getString(_key);
      if (mounted) setState(() => largeText = prefs.getBool(_textKey) ?? false);
      if (mounted && stored != null) {
        setState(
          () => mode = ThemeMode.values.firstWhere(
            (m) => m.name == stored,
            orElse: () => ThemeMode.system,
          ),
        );
      }
    } catch (_) {
      // The app can still follow the device when preferences are unavailable.
    }
  }

  Future<void> setLargeText(BuildContext context, bool value) async {
    setState(() => largeText = value);
    try {
      if (!await (await ProfilePreferences.getInstance()).setBool(
        _textKey,
        value,
      ))
        throw StateError('text');
    } catch (_) {
      if (context.mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'El tamaño de letra se aplicará durante esta sesión.',
            ),
          ),
        );
    }
  }

  Future<void> choose(BuildContext context, ThemeMode value) async {
    if (value == mode) return;
    setState(() => mode = value);
    try {
      final prefs = await ProfilePreferences.getInstance();
      if (!await prefs.setString(_key, value.name))
        throw StateError('appearance');
      refreshBrowserAppearance();
    } catch (_) {
      if (context.mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'El aspecto se ha cambiado para esta sesión. No se pudo guardar la preferencia.',
            ),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Sobremesa',
    debugShowCheckedModeBanner: false,
    theme: _tableTheme(Brightness.light),
    darkTheme: _tableTheme(Brightness.dark),
    themeMode: mode,
    navigatorObservers: [routes],
    builder: (context, child) {
      final media = MediaQuery.of(context);
      return MediaQuery(
        data: largeText
            ? media.copyWith(
                textScaler: media.textScaler.clamp(minScaleFactor: 1.3),
              )
            : media,
        child: Material(
          child: Column(
            verticalDirection: VerticalDirection.up,
            children: [
              Expanded(child: child!),
              ValueListenableBuilder<bool>(
                valueListenable: routes.visible,
                builder: (context, visible, _) => visible
                    ? SafeArea(
                        bottom: false,
                        child: FocusTraversalGroup(
                          child: _NavigationTools(state: shell.currentState),
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ),
      );
    },
    home: SobremesaShell(key: shell),
  );
}

class _AppearanceMenu extends StatelessWidget {
  const _AppearanceMenu();
  @override
  Widget build(BuildContext context) {
    final app = context.findAncestorStateOfType<_SobremesaAppState>();
    if (app == null) return const SizedBox.shrink();
    return PopupMenuButton<ThemeMode>(
      tooltip: 'Aspecto de Sobremesa',
      icon: const Icon(Icons.brightness_6_outlined),
      initialValue: app.mode,
      onSelected: (mode) => app.choose(context, mode),
      itemBuilder: (_) => [
        for (final (mode, label) in const [
          (ThemeMode.system, 'Como el dispositivo'),
          (ThemeMode.light, 'Modo claro'),
          (ThemeMode.dark, 'Modo oscuro'),
        ])
          CheckedPopupMenuItem(
            value: mode,
            checked: app.mode == mode,
            child: Text(label),
          ),
      ],
    );
  }
}

class _BrandLockup extends StatelessWidget {
  const _BrandLockup({this.compact = false});
  final bool compact;
  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: Alignment.centerLeft,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        BowlLogo(size: compact ? 35 : 40),
        if (!compact) ...[
          const SizedBox(width: 8),
          Text(
            'sobremesa',
            style: TextStyle(
              fontFamily: 'Young Serif',
              fontSize: 24,
              letterSpacing: -1.3,
              color: _colors(context).onSurface,
            ),
          ),
        ],
      ],
    ),
  );
}

class BowlLogo extends StatelessWidget {
  const BowlLogo({super.key, this.size = 50});
  final double size;
  @override
  Widget build(BuildContext context) => Image.asset(
    'assets/branding/sello.png',
    width: size,
    height: size,
    excludeFromSemantics: true,
  );
}

class _TableIcon extends StatelessWidget {
  const _TableIcon(this.name);
  final String name;
  @override
  Widget build(BuildContext context) =>
      ImageIcon(AssetImage('assets/branding/nav/$name.png'), size: 24);
}

class _OpeningTable extends StatelessWidget {
  const _OpeningTable();
  @override
  Widget build(BuildContext context) => const Scaffold(
    body: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _BrandLockup(),
          SizedBox(height: 12),
          Text(_brandLine),
          SizedBox(height: 24),
          SizedBox(width: 120, child: LinearProgressIndicator()),
          SizedBox(height: 12),
          Text('Abriendo tu cuaderno…'),
        ],
      ),
    ),
  );
}
