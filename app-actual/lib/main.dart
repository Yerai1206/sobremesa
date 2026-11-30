import 'dart:async';
import 'dart:convert';

import 'package:csv/csv.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/link.dart';
import 'package:url_launcher/url_launcher.dart';

import 'calendar_export_stub.dart'
    if (dart.library.js_interop) 'calendar_export_web.dart';

import 'package:shared_preferences/shared_preferences.dart';

part 'nutrition.dart';
part 'recipes.dart';
part 'recipe_details.dart';
part 'recipe_collection.dart';
part 'daily_energy.dart';
part 'recommendations.dart';
part 'grocery_comparison.dart';
part 'retail_prices.dart';
part 'retail_live.dart';
part 'retail_offers.dart';
part 'planner_events.dart';
part 'pantry.dart';
part 'mercadona_pantry.dart';
part 'eating_plans.dart';
part 'goal_quiz.dart';
part 'purchase_photo.dart';

const _sage = Color(0xFF296550);
const _sageLight = Color(0xFFE2EDE5);
const _cream = Color(0xFFFAF8F1);
const _terracotta = Color(0xFFD97952);
const _ink = Color(0xFF25302A);

void main() => runApp(const SobremesaApp());

class SobremesaApp extends StatelessWidget {
  const SobremesaApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Sobremesa',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      useMaterial3: true,
      cardTheme: CardThemeData(
        elevation: 0,
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: Color(0xFFDBE3DA)),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 48),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      navigationRailTheme: const NavigationRailThemeData(
        backgroundColor: Color(0xFFE4EFE4),
        indicatorColor: Color(0xFFBBD9BD),
        selectedLabelTextStyle: TextStyle(fontWeight: FontWeight.w700),
      ),
      inputDecorationTheme: const InputDecorationTheme(
        filled: true,
        fillColor: Color(0xFFF2F5EF),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(12)),
          borderSide: BorderSide(color: Color(0xFFB8C9BB)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(12)),
          borderSide: BorderSide(color: Color(0xFFB8C9BB)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(12)),
          borderSide: BorderSide(color: _sage, width: 2),
        ),
      ),
      scaffoldBackgroundColor: _cream,
      colorScheme: ColorScheme.fromSeed(seedColor: _sage, surface: _cream),
      appBarTheme: const AppBarTheme(
        backgroundColor: _cream,
        foregroundColor: _ink,
      ),
      textTheme: ThemeData.light().textTheme
          .apply(bodyColor: _ink, displayColor: _ink)
          .copyWith(
            bodyMedium: const TextStyle(
              fontSize: 16,
              height: 1.45,
              color: _ink,
            ),
            bodyLarge: const TextStyle(fontSize: 18, height: 1.45, color: _ink),
            titleMedium: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: _ink,
            ),
          ),
    ),
    home: const SobremesaShell(),
  );
}

class SobremesaShell extends StatefulWidget {
  const SobremesaShell({super.key});
  @override
  State<SobremesaShell> createState() => _SobremesaShellState();
}

class _SobremesaShellState extends State<SobremesaShell> {
  int index = 0;
  final _journal = FoodJournal();
  final _planner = GlobalKey<_PlannerPageState>();
  late final AppLifecycleListener _lifecycle;
  List<PantryItem> _stock = const [];
  List<String> get _pantryNames => _stock.map((i) => i.name).toList();
  List<String> get _useSoon => _stock
      .where((i) => (i.daysToReview ?? 999) <= 3)
      .map((i) => i.name)
      .toList();

  @override
  void initState() {
    super.initState();
    _journal.addListener(_journalChanged);
    _lifecycle = AppLifecycleListener(onResume: _journal.refreshDay);
    _journal.load();
  }

  bool _openCompareOnStart =
      kIsWeb && Uri.base.queryParameters['pantalla'] == 'precios';

  void _journalChanged() {
    setState(() {});
    if (_openCompareOnStart && _journal.ready && !_journal.readFailed) {
      _openCompareOnStart = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _openComparison();
      });
    }
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _journal.removeListener(_journalChanged);
    _journal.dispose();
    super.dispose();
  }

  void _openRecipe(Recipe recipe) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => RecipeDetailPage(
        journal: _journal,
        recipeId: recipe.id,
        onPlan: (recipe) => _planner.currentState!.addRecipe(recipe),
      ),
    ),
  );

  void _openComparison() => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => RetailPricesPage(journal: _journal),
    ),
  );

  void _openDaily() => Navigator.of(context).push(
    MaterialPageRoute<void>(builder: (_) => DailyEnergyPage(journal: _journal)),
  );

  @override
  Widget build(BuildContext context) {
    if (!_journal.ready) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_journal.readFailed) {
      return Scaffold(
        body: Center(
          child: FilledButton(
            onPressed: _journal.load,
            child: const Text('No se pudieron cargar los datos. Reintentar'),
          ),
        ),
      );
    }

    final suggestions = _suggestions(
      _journal,
      _pantryNames,
      DateTime.now(),
      useSoon: _useSoon,
    );
    final suggested = suggestions.firstOrNull?.recipe;
    final pages = [
      HomePage(
        boardRecipes: _journal.recipes,
        openBoardRecipe: _openRecipe,
        opening: _journal.opening,
        displayName: _journal.displayName,
        consumed: _journal.consumedOn(DateTime.now()),
        target: _journal.target,
        suggested: suggested,
        onRecipe: suggested == null ? null : () => _openRecipe(suggested),
        onDaily: _openDaily,
        onCompare: _openComparison,
        onQuiz: () => _openGoalQuiz(context, _journal),
      ),
      PantryPage(
        journal: _journal,
        onChanged: (names) => setState(() => _stock = names),
      ),
      EatNowPage(
        journal: _journal,
        pantry: _pantryNames,
        useSoon: _useSoon,
        openRecipe: _openRecipe,
      ),
      PlannerPage(key: _planner, journal: _journal),
      ProfilePage(onDaily: _openDaily, journal: _journal),
    ];
    return LayoutBuilder(
      builder: (context, viewport) {
        final width = viewport.maxWidth;
        final wide = width >= 960;
        void select(int value) => setState(() => index = value);
        const destinations = [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Inicio',
          ),
          NavigationDestination(
            icon: Icon(Icons.kitchen_outlined),
            selectedIcon: Icon(Icons.kitchen),
            label: 'Almacén',
          ),
          NavigationDestination(
            icon: Icon(Icons.auto_awesome_outlined),
            selectedIcon: Icon(Icons.auto_awesome),
            label: 'Comer ahora',
          ),
          NavigationDestination(
            icon: Icon(Icons.calendar_month_outlined),
            selectedIcon: Icon(Icons.calendar_month),
            label: 'Planificar',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Perfil',
          ),
        ];
        return Scaffold(
          backgroundColor: wide ? const Color(0xFFEFF2EB) : _cream,
          body: SafeArea(
            child: Row(
              children: [
                if (wide)
                  NavigationRail(
                    scrollable: true,
                    minWidth: 72,
                    minExtendedWidth: 156,
                    extended: width >= 1440,
                    labelType: width >= 1440
                        ? NavigationRailLabelType.none
                        : NavigationRailLabelType.selected,
                    leading: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 16,
                      ),
                      child: width >= 1440
                          ? const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                BowlLogo(size: 34),
                                SizedBox(width: 8),
                                Text(
                                  'sobremesa',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 18,
                                    color: _sage,
                                  ),
                                ),
                              ],
                            )
                          : const BowlLogo(size: 42),
                    ),
                    selectedIndex: index,
                    onDestinationSelected: select,
                    destinations: [
                      for (final item in destinations)
                        NavigationRailDestination(
                          icon: item.icon,
                          selectedIcon: item.selectedIcon,
                          label: Text(item.label),
                        ),
                    ],
                  ),
                Expanded(
                  key: const ValueKey('main-pages'),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints.expand(),
                      child: Container(
                        margin: wide
                            ? const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 8,
                              )
                            : EdgeInsets.zero,
                        clipBehavior: Clip.antiAlias,
                        decoration: BoxDecoration(
                          color: _cream,
                          borderRadius: BorderRadius.circular(wide ? 24 : 0),
                          border: wide
                              ? Border.all(color: const Color(0xFFD6DFD5))
                              : null,
                        ),
                        child: IndexedStack(index: index, children: pages),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          bottomNavigationBar: wide
              ? null
              : NavigationBar(
                  height: 70,
                  selectedIndex: index,
                  labelBehavior: width < 380
                      ? NavigationDestinationLabelBehavior.onlyShowSelected
                      : NavigationDestinationLabelBehavior.alwaysShow,
                  onDestinationSelected: select,
                  destinations: destinations,
                ),
        );
      },
    );
  }
}

class BowlLogo extends StatelessWidget {
  const BowlLogo({super.key, this.size = 50});
  final double size;
  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: _sageLight,
      borderRadius: BorderRadius.circular(size * .35),
    ),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(size * .35),
      child: Image.asset(
        'assets/branding/sobremesa-bowl-logo.png',
        fit: BoxFit.contain,
      ),
    ),
  );
}

class PageHeader extends StatelessWidget {
  const PageHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.action,
  });
  final String title;
  final String? subtitle;
  final Widget? action;
  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.fromLTRB(20, 18, 20, 8),
    decoration: BoxDecoration(
      color: const Color(0xFFE2EDDD),
      borderRadius: BorderRadius.circular(20),
    ),
    padding: const EdgeInsets.all(20),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  color: _sage,
                  fontSize: MediaQuery.sizeOf(context).width >= 960 ? 36 : 29,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -.8,
                ),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 5),
                Text(
                  subtitle!,
                  style: const TextStyle(
                    color: Color(0xFF68736D),
                    fontSize: 15,
                  ),
                ),
              ],
            ],
          ),
        ),
        action ?? const SizedBox.shrink(),
      ],
    ),
  );
}

const _openingQuestions = [
  '¿Qué cocinamos hoy?',
  '¿Qué te apetece preparar hoy?',
  '¿Qué ponemos hoy en la mesa?',
  '¿Qué receta te gustaría probar?',
  '¿Qué podemos cocinar con lo que hay en casa?',
  '¿Qué te apetece compartir en la mesa?',
  '¿Qué se cuece hoy?',
  '¿Qué plato te alegraría el día?',
];

class HomePage extends StatelessWidget {
  final String displayName;
  final List<Recipe> boardRecipes;
  final ValueChanged<Recipe> openBoardRecipe;
  final int opening;
  const HomePage({
    super.key,
    required this.boardRecipes,
    required this.openBoardRecipe,
    required this.opening,
    required this.displayName,
    required this.consumed,
    required this.target,
    required this.suggested,
    required this.onRecipe,
    required this.onDaily,
    required this.onCompare,
    required this.onQuiz,
  });

  final double consumed;
  final int? target;
  final Recipe? suggested;
  final VoidCallback? onRecipe;
  final VoidCallback onDaily, onCompare, onQuiz;
  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.only(bottom: 24),
    children: [
      if (MediaQuery.sizeOf(context).width < 960)
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 20, 18, 12),
          child: Row(
            children: [
              const BowlLogo(size: 46),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  'sobremesa',
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                    color: _sage,
                  ),
                ),
              ),
            ],
          ),
        ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final showPhoto = constraints.maxWidth >= 720;
            return Container(
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: const Color(0xFF204F43),
                borderRadius: BorderRadius.circular(16),
              ),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: Padding(
                        padding: EdgeInsets.all(showPhoto ? 36 : 24),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              'Hola, $displayName 👋\n${_openingQuestions[opening % _openingQuestions.length]}',
                              style: TextStyle(
                                fontSize: showPhoto ? 38 : 28,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                                height: 1.12,
                              ),
                            ),
                            const SizedBox(height: 14),
                            Text(
                              target == null
                                  ? 'Cuéntanos qué te gustaría cambiar. Te ayudamos a elegir un plan paso a paso.'
                                  : 'Tu referencia diaria es de $target kcal. Puedes revisar tu plan cuando quieras.',
                              style: const TextStyle(
                                color: Color(0xFFE1EFE1),
                                fontSize: 16,
                                height: 1.45,
                              ),
                            ),
                            const SizedBox(height: 20),
                            FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: const Color(0xFFF5D696),
                                foregroundColor: _ink,
                              ),
                              onPressed: onQuiz,
                              icon: const Icon(Icons.explore_outlined),
                              label: Text(
                                target == null
                                    ? 'Descubrir mi objetivo'
                                    : 'Revisar mi objetivo',
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (showPhoto)
                      SizedBox(
                        width: constraints.maxWidth * .34,
                        child: Image.asset(
                          'assets/recetas/tostada-mediterranea.jpg',
                          fit: BoxFit.cover,
                          semanticLabel: 'Tostada mediterránea',
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
        child: Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            onPressed: onCompare,
            icon: const Icon(Icons.shopping_cart_outlined),
            label: const Text('Comparar supermercados'),
          ),
        ),
      ),
      if (target != null)
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
          child: _MacroTargets(target!),
        ),
      LayoutBuilder(
        builder: (context, box) {
          if (box.maxWidth < 740) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (suggested case final recipe?)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 22, 24, 0),
                    child: _TodayCard(recipe: recipe, onTap: onRecipe!),
                  ),
                const SizedBox(height: 25),
                const SectionTitle('Tu día en equilibrio'),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Card(
                    child: ListTile(
                      onTap: onDaily,
                      leading: const Icon(Icons.local_fire_department_outlined),
                      title: const Text('Calorías de hoy'),
                      subtitle: Text(
                        target == null
                            ? '${consumed.round()} kcal consumidas'
                            : '${consumed.round()} de $target kcal consumidas',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                    ),
                  ),
                ),
                const SizedBox(height: 25),
                const SectionTitle('En tu mesa'),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: _TablePrompt(),
                ),
              ],
            );
          }
          return Padding(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (suggested case final recipe?)
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Receta sugerida',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 12),
                        _TodayCard(recipe: recipe, onTap: onRecipe!),
                      ],
                    ),
                  ),
                if (suggested != null) const SizedBox(width: 20),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Tu día en equilibrio',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 12),
                      Card(
                        child: ListTile(
                          onTap: onDaily,
                          leading: const Icon(
                            Icons.local_fire_department_outlined,
                          ),
                          title: const Text('Calorías de hoy'),
                          subtitle: Text(
                            target == null
                                ? '${consumed.round()} kcal consumidas'
                                : '${consumed.round()} de $target kcal consumidas',
                          ),
                          trailing: const Icon(Icons.chevron_right),
                        ),
                      ),
                      const SizedBox(height: 25),
                      Text(
                        'En tu mesa',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 12),
                      _TablePrompt(),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Tablero de recetas',
              style: Theme.of(context).textTheme.headlineSmall
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            Text(
              'Ideas para cocinar y compartir',
              style: Theme.of(context).textTheme.bodyLarge
                  ?.copyWith(color: const Color(0xFF52665B)),
            ),
            const SizedBox(height: 16),
            LayoutBuilder(
              builder: (context, box) {
                // The compact rail leaves enough room for four useful, readable
                // recipe cards on desktop without making the board feel sparse.
                final columns = box.maxWidth >= 720
                    ? 4
                    : box.maxWidth >= 600
                    ? 3
                    : box.maxWidth >= 380
                    ? 2
                    : 1;
                final width = (box.maxWidth - (columns - 1) * 16) / columns;
                final videos = [
                  (
                    'Tostada mediterránea',
                    'assets/recetas/tostada-mediterranea.jpg',
                    'tostada-mediterranea',
                    showToastFilm,
                  ),
                  (
                    'Macarrones fit',
                    'assets/recetas/macarrones-fit.jpg',
                    'macarrones-fit',
                    showPastaFilm,
                  ),
                  (
                    'Puré cremoso',
                    'assets/recetas/pure-portada.jpg',
                    'pure-mantequilla',
                    showMashFilm,
                  ),
                  (
                    'Salmón al horno',
                    'assets/recetas/salmon-horno.jpg',
                    'salmon-horno',
                    showSalmonFilm,
                  ),
                  (
                    'Arroz al curry',
                    'assets/recetas/arroz-curry.jpg',
                    'arroz-curry',
                    showCurryFilm,
                  ),
                ];
                return Wrap(
                  spacing: 16,
                  runSpacing: 16,
                  children: [
                    for (final video in videos)
                      SizedBox(
                        width: width,
                        child: Card(
                          clipBehavior: Clip.antiAlias,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              InkWell(
                                canRequestFocus: true,
                                onTap: kIsWeb
                                    ? () => video.$4()
                                    : () => openBoardRecipe(
                                        boardRecipes.firstWhere(
                                          (r) => r.id == video.$3,
                                        ),
                                      ),
                                child: Stack(
                                  alignment: Alignment.center,
                                  children: [
                                    AspectRatio(
                                      aspectRatio: 1.2,
                                      child: Image.asset(
                                        video.$2,
                                        fit: BoxFit.cover,
                                        semanticLabel: video.$1,
                                      ),
                                    ),
                                    if (kIsWeb)
                                      const CircleAvatar(
                                        backgroundColor: _sage,
                                        child: Icon(
                                          Icons.play_arrow,
                                          color: Colors.white,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  10,
                                  10,
                                  10,
                                  0,
                                ),
                                child: Text(
                                  video.$1,
                                  maxLines: 2,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 17,
                                    height: 1.2,
                                  ),
                                ),
                              ),
                              for (final r in boardRecipes.where(
                                (r) => r.id == video.$3,
                              ))
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    10,
                                    6,
                                    10,
                                    0,
                                  ),
                                  child: Text(
                                    [
                                      if (r.difficulty != null) r.difficulty!,
                                      if (r.minutes != null) '${r.minutes} min',
                                      ...r.tags,
                                    ].join(' · '),
                                    style: const TextStyle(fontSize: 14),
                                  ),
                                ),
                              Padding(
                                padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
                                child: TextButton(
                                  onPressed: () => openBoardRecipe(
                                    boardRecipes.firstWhere(
                                      (r) => r.id == video.$3,
                                    ),
                                  ),
                                  child: const Text('Ver receta'),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final r in boardRecipes.where(
                  (r) => [
                    'cocina-1',
                    'cocina-3',
                    'cocina-8',
                    'cocina-16',
                  ].contains(r.id),
                ))
                  ActionChip(
                    label: Text(r.name),
                    onPressed: () => openBoardRecipe(r),
                  ),
              ],
            ),
          ],
        ),
      ),
    ],
  );
}

class _TodayCard extends StatelessWidget {
  const _TodayCard({required this.recipe, required this.onTap});
  final Recipe recipe;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
    color: _sage,
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Sugerencia SmartBalance',
              style: TextStyle(color: Colors.white),
            ),
            const SizedBox(height: 12),
            Text(
              recipe.name,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 25,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '${recipe.kind.label} · ${recipe.kcalPerServing.round()} kcal por ración',
              style: const TextStyle(color: Colors.white),
            ),
            const SizedBox(height: 16),
            const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Ver receta',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                SizedBox(width: 6),
                Icon(Icons.arrow_forward, color: Colors.white, size: 18),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
    child: Text(
      text,
      style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
    ),
  );
}

class _TablePrompt extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: _sageLight,
      borderRadius: BorderRadius.circular(14),
    ),
    child: const Row(
      children: [
        CircleAvatar(
          backgroundColor: Colors.white,
          child: Icon(Icons.forum_outlined, color: _sage),
        ),
        SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Pregunta para la sobremesa',
                style: TextStyle(
                  fontSize: 12,
                  color: _sage,
                  fontWeight: FontWeight.w700,
                ),
              ),
              SizedBox(height: 4),
              Text(
                '¿Qué pequeño momento te alegró esta semana?',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class MealPlan {
  MealPlan(
    this.day,
    this.title,
    this.detail, {
    this.id,
    this.recipeId,
    this.start,
    this.description = '',
    this.guests = '',
    this.reminder = 30,
    this.duration = 60,
  });
  final DateTime? start;
  final String description, guests;
  final int reminder, duration;
  final String? id, recipeId;
  final String day, title, detail;

  Map<String, String> toJson() => {
    'day': day,
    'title': title,
    'detail': detail,
    'id': ?id,
    'recipeId': ?recipeId,
    'start': ?start?.toUtc().toIso8601String(),
    'description': description,
    'guests': guests,
    'reminder': '$reminder',
    'duration': '$duration',
  };

  factory MealPlan.fromJson(Map<String, dynamic> json) => MealPlan(
    json['day'] as String? ?? 'PRÓXIMA COMIDA',
    json['title'] as String? ?? 'Comida sin nombre',
    json['detail'] as String? ?? 'Hora por definir',
    id: json['id'] as String?,
    recipeId: json['recipeId'] as String?,
    start: DateTime.tryParse(json['start'] as String? ?? '')?.toLocal(),
    description: json['description'] as String? ?? '',
    guests: json['guests'] as String? ?? '',
    reminder: int.tryParse(json['reminder'] as String? ?? '') ?? 30,
    duration: int.tryParse(json['duration'] as String? ?? '') ?? 60,
  );
}

class PlannerPage extends StatefulWidget {
  const PlannerPage({super.key, required this.journal});
  final FoodJournal journal;
  @override
  State<PlannerPage> createState() => _PlannerPageState();
}

class _PlannerPageState extends State<PlannerPage> {
  static const _storageKey = 'sobremesa.meals.v1';
  late final Future<void> _loaded;
  Timer? _reminders;
  final _alreadyReminded = <String>{};
  final meals = <MealPlan>[];
  SharedPreferences? _plannerPrefs;
  bool _browserNotices = browserAlertsGranted();
  @override
  void initState() {
    super.initState();
    _loaded = _restore();
    _reminders = Timer.periodic(const Duration(seconds: 15), (_) => _remind());
    _loaded.then((_) => _remind());
  }

  Future<void> _restore() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      _plannerPrefs = preferences;
      _alreadyReminded.addAll(
        preferences.getStringList('sobremesa.reminded.v1') ?? [],
      );
      final raw = preferences.getString(_storageKey);
      if (raw == null) return;
      final saved = (jsonDecode(raw) as List<dynamic>)
          .map(
            (item) => MealPlan.fromJson(Map<String, dynamic>.from(item as Map)),
          )
          .toList();
      if (mounted) {
        setState(() {
          meals
            ..clear()
            ..addAll(saved);
        });
      }
    } catch (_) {
      _readFailed = true;
    }
  }

  bool _readFailed = false;
  bool _writing = false;

  Future<void> _writeMeals(List<MealPlan> Function() makeNext) async {
    await _loaded;
    if (_readFailed || _writing) throw StateError('Planificador no disponible');
    _writing = true;
    final next = makeNext();
    try {
      final preferences = await SharedPreferences.getInstance();
      final saved = await preferences.setString(
        _storageKey,
        jsonEncode(next.map((item) => item.toJson()).toList()),
      );
      if (!saved) throw StateError('No se guardó la comida');
      if (mounted) {
        setState(
          () => meals
            ..clear()
            ..addAll(next),
        );
        _remind();
      }
    } finally {
      _writing = false;
    }
  }

  Future<bool> addRecipe(Recipe recipe) => _editMeal(recipe: recipe);

  @override
  void dispose() {
    _reminders?.cancel();
    super.dispose();
  }

  void _remind() {
    if (!mounted) return;
    final now = DateTime.now();
    for (final event in meals) {
      final start = event.start;
      if (start == null ||
          event.reminder <= 0 ||
          !start.isAfter(now) ||
          now.isBefore(start.subtract(Duration(minutes: event.reminder)))) {
        continue;
      }
      final key = '${event.id}/${start.toIso8601String()}';
      if (!_alreadyReminded.add(key)) continue;
      final notice = '${event.title} · ${_eventDate(start)}';
      if (_browserNotices) notifyFromBrowser('Comida próxima', notice);
      final prefs = _plannerPrefs;
      if (prefs != null) {
        unawaited(
          prefs
              .setStringList('sobremesa.reminded.v1', _alreadyReminded.toList())
              .then<void>((_) {}, onError: (Object _, StackTrace _) {}),
        );
      }
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(notice)));
    }
  }

  Future<bool> _editMeal({MealPlan? meal, Recipe? recipe}) async {
    final event = await showDialog<MealPlan>(
      context: context,
      builder: (_) => _MealEditor(
        meal,
        widget.journal.recipes,
        suggested: recipe,
        members: widget.journal.members,
      ),
    );
    if (!mounted || event == null) return false;
    return _saveFoodData(
      context,
      () => _writeMeals(
        () => [
          for (final item in meals)
            if (!identical(item, meal)) item,
          event,
        ],
      ),
    );
  }

  Future<void> _deleteMeal(MealPlan meal) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Eliminar comida del plan'),
        content: Text(meal.title),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (mounted && confirmed == true) {
      await _saveFoodData(
        context,
        () => _writeMeals(
          () => meals.where((item) => !identical(item, meal)).toList(),
        ),
      );
    }
  }

  Future<void> _enableBrowserAlerts() async {
    final allowed = await requestBrowserAlerts();
    if (!mounted) return;
    setState(() => _browserNotices = allowed);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          allowed ? 'Avisos del navegador activados.' : 'No se pudieron activar. Puedes usar los avisos de tu calendario.',
        ),
      ),
    );
  }

  List<MealPlan> get ordered => [...meals]
    ..sort((a, b) {
      if (a.start == null) return b.start == null ? 0 : 1;
      if (b.start == null) return -1;
      return a.start!.compareTo(b.start!);
    });

  @override
  Widget build(BuildContext context) => Scaffold(
    floatingActionButton: FloatingActionButton.extended(
      heroTag: null,
      onPressed: () => _editMeal(),
      icon: const Icon(Icons.add),
      label: const Text('Planificar'),
    ),
    body: ListView(
      children: [
        const PageHeader(
          title: 'Planificador',
          subtitle: 'Organiza la semana sin complicarte',
        ),
        if (kIsWeb && !_browserNotices)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: _enableBrowserAlerts,
                icon: const Icon(Icons.notifications_active_outlined),
                label: const Text('Activar avisos del navegador'),
              ),
            ),
          ),
        const SizedBox(height: 12),
        const SectionTitle('Próximas comidas'),
        if (meals.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 24),
            child: Text(
              'Planifica una comida para elegir el menú, invitar y añadir un recordatorio.',
            ),
          ),
        for (final meal in ordered)
          _PlanTile(
            meal,
            journal: widget.journal,
            onEdit: () => _editMeal(meal: meal),
            onDelete: () => _deleteMeal(meal),
          ),
      ],
    ),
  );
}

class _PlanTile extends StatelessWidget {
  const _PlanTile(
    this.meal, {
    required this.journal,
    required this.onEdit,
    required this.onDelete,
  });
  final VoidCallback onEdit, onDelete;
  final FoodJournal journal;
  final MealPlan meal;
  @override
  Widget build(BuildContext context) {
    final id = meal.id;
    final recipe = journal.findRecipe(meal.recipeId ?? '');
    final logged = id != null && journal.hasLoggedPlan(id);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 5),
      child: ListTile(
        tileColor: Colors.white,
        onTap: onEdit,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(17)),
        title: Text(
          meal.day,
          style: const TextStyle(
            fontSize: 11,
            color: _terracotta,
            fontWeight: FontWeight.w800,
          ),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              meal.title,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            Text(meal.detail),
            if (recipe != null && recipe.name != meal.title) Text(recipe.name),
            if (meal.description.isNotEmpty)
              Text(
                meal.description,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
          ],
        ),
        trailing: PopupMenuButton<String>(
          tooltip: 'Opciones de la comida',
          onSelected: (action) {
            if (action == 'share') {
              _eventActions(context, meal);
            } else if (action == 'delete') {
              onDelete();
            } else if (action == 'done') {
              _recordRecipe(context, journal, recipe!, planId: id);
            } else {
              onEdit();
            }
          },
          itemBuilder: (_) => [
            const PopupMenuItem(value: 'edit', child: Text('Editar comida')),
            const PopupMenuItem(
              value: 'delete',
              child: Text('Eliminar comida'),
            ),
            if (meal.start != null)
              const PopupMenuItem(
                value: 'share',
                child: Text('Invitar y añadir al calendario'),
              ),
            if (id != null && recipe != null && !logged)
              const PopupMenuItem(
                value: 'done',
                child: Text('Registrar consumo'),
              ),
          ],
        ),
      ),
    );
  }
}

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key, required this.onDaily, required this.journal});
  final FoodJournal journal;
  final VoidCallback onDaily;
  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.only(bottom: 32),
    children: [
      const PageHeader(title: 'Mi perfil', subtitle: 'Tu espacio en Sobremesa'),
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
          decoration: BoxDecoration(
            color: const Color(0xFF204F43),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 42,
                backgroundColor: const Color(0xFFF5D696),
                backgroundImage: journal.portrait.isEmpty
                    ? null
                    : MemoryImage(base64Decode(journal.portrait)),
                child: journal.portrait.isEmpty
                    ? const Icon(Icons.person, size: 44, color: _sage)
                    : null,
              ),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      journal.displayName,
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      journal.household.isEmpty
                          ? 'Personaliza tu espacio y tus objetivos.'
                          : '${journal.household} · ${journal.members.length + 1} personas',
                      style: const TextStyle(
                        color: Color(0xFFE1EFE1),
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.white,
                            side: const BorderSide(color: Color(0xFFBBD9BD)),
                          ),
                          icon: const Icon(Icons.edit_outlined, size: 18),
                          label: const Text('Editar nombre'),
                          onPressed: () async {
                            final name = await _foodInput(
                              context,
                              title: 'Editar perfil',
                              label: 'Nombre',
                              initial: journal.displayName,
                              validator: _requiredText,
                            );
                            if (name != null && context.mounted) {
                              await _saveFoodData(
                                context,
                                () => journal.rename(name),
                              );
                            }
                          },
                        ),
                        if (kIsWeb)
                          TextButton.icon(
                            style: TextButton.styleFrom(
                              foregroundColor: const Color(0xFFF5D696),
                            ),
                            icon: const Icon(
                              Icons.add_a_photo_outlined,
                              size: 18,
                            ),
                            label: Text(
                              journal.portrait.isEmpty
                                  ? 'Añadir foto'
                                  : 'Cambiar foto',
                            ),
                            onPressed: () async {
                              try {
                                final photo = await pickPurchasePhoto();
                                if (photo != null && context.mounted) {
                                  await _saveFoodData(
                                    context,
                                    () => journal.setPortrait(photo),
                                  );
                                }
                              } catch (_) {
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text('No se pudo leer la foto.'),
                                    ),
                                  );
                                }
                              }
                            },
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 12),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  journal.household.isEmpty ? 'Mi familia' : journal.household,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                const Text('Personas de casa · guardadas en este dispositivo'),
                if (journal.household.isNotEmpty)
                  Wrap(
                    spacing: 8,
                    children: [
                      Chip(label: Text('${journal.displayName} (yo)')),
                      for (final member in journal.members)
                        InputChip(
                          label: Text(member),
                          onDeleted: () => _saveFoodData(
                            context,
                            () => journal.changeMember(member, remove: true),
                          ),
                        ),
                    ],
                  ),
                Wrap(
                  spacing: 8,
                  children: [
                    TextButton(
                      onPressed: () async {
                        final v = await _foodInput(
                          context,
                          title: 'Nombre de la familia',
                          label: 'Nombre',
                          initial: journal.household,
                          validator: _requiredText,
                        );
                        if (v != null && context.mounted) {
                          await _saveFoodData(
                            context,
                            () => journal.setHousehold(v),
                          );
                        }
                      },
                      child: Text(
                        journal.household.isEmpty
                            ? 'Crear familia'
                            : 'Renombrar familia',
                      ),
                    ),
                    if (journal.household.isNotEmpty)
                      FilledButton.tonal(
                        onPressed: () async {
                          final v = await _foodInput(
                            context,
                            title: 'Añadir persona',
                            label: 'Nombre',
                            initial: '',
                            validator: _requiredText,
                          );
                          if (v != null && context.mounted) {
                            await _saveFoodData(
                              context,
                              () => journal.changeMember(v),
                            );
                          }
                        },
                        child: const Text('Añadir persona'),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
      ...[
        _ProfileRow(
          Icons.flag_outlined,
          'Mis objetivos',
          'Configura tu equilibrio diario',
          onTap: onDaily,
        ),
        _ProfileRow(
          Icons.explore_outlined,
          journal.eatingPlan.label,
          journal.habit.isEmpty
              ? 'Descubre tu plan paso a paso'
              : journal.habit,
          onTap: () => _openGoalQuiz(context, journal),
        ),
        if (journal.stores.isNotEmpty)
          Padding(
            padding: const EdgeInsets.all(20),
            child: _StoreMaps(journal.stores, journal.area),
          ),
        _ProfileRow(
          Icons.restaurant_outlined,
          'Mi registro de hoy',
          '${journal.consumedOn(DateTime.now()).round()} kcal registradas · ${journal.target == null ? "Objetivo pendiente" : "Objetivo de ${journal.target} kcal"}',
          onTap: onDaily,
        ),
      ],
    ],
  );
}

class _ProfileRow extends StatelessWidget {
  const _ProfileRow(this.icon, this.title, this.detail, {this.onTap});
  final VoidCallback? onTap;
  final IconData icon;
  final String title, detail;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 4),
    child: Card(
      child: ListTile(
        onTap: onTap,
        leading: Icon(icon, color: _sage),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text(detail),
        trailing: const Icon(Icons.chevron_right),
      ),
    ),
  );
}
