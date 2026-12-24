import 'dart:async';
import 'dart:convert';
import 'data/account_sync.dart';
import 'data/product_catalog.dart';
export 'data/account_sync.dart' show SobremesaAccount, SyncConflict;

import 'package:csv/csv.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/link.dart';
import 'package:url_launcher/url_launcher.dart';

import 'calendar_export_stub.dart'
    if (dart.library.js_interop) 'calendar_export_web.dart';

import 'data/profile_preferences.dart';
part 'account_gate.dart';

part 'nutrition.dart';
part 'table.dart';
part 'activity.dart';
part 'activity_report.dart';
part 'activity_habits.dart';
part 'cooking_modes.dart';
part 'kitchen_assistant.dart';
part 'recipes.dart';
part 'recipe_details.dart';
part 'chef.dart';
part 'recipe_collection.dart';
part 'imported_recipes.dart';
part 'daily_energy.dart';
part 'smart_balance.dart';
part 'recommendations.dart';
part 'grocery_comparison.dart';
part 'retail_prices.dart';
part 'retail_live.dart';
part 'retail_offers.dart';
part 'planner_events.dart';
part 'pantry.dart';
part 'household_shopping.dart';
part 'kitchen_inventory.dart';
part 'mercadona_pantry.dart';
part 'eating_plans.dart';
part 'weekly_prep.dart';
part 'menu_calendar.dart';
part 'goal_quiz.dart';
part 'kitchen_quiz.dart';
part 'purchase_photo.dart';

part 'identity.dart';
part 'notices.dart';
part 'system_settings.dart';
part 'domain/pantry_balance.dart';
part 'widgets/product_thumbnail.dart';
part 'kitchen_cover.dart';
part 'home_dashboard.dart';
part 'navigation.dart';

void main() => runApp(const AccountGate());

class SobremesaShell extends StatefulWidget {
  const SobremesaShell({super.key});
  @override
  State<SobremesaShell> createState() => _SobremesaShellState();
}

class _SobremesaShellState extends State<SobremesaShell> {
  int index = kIsWeb && Uri.base.queryParameters['pantalla'] == 'consejos'
      ? 7
      : kIsWeb && Uri.base.queryParameters['pantalla'] == 'menu' ? 4
      : kIsWeb && Uri.base.queryParameters['pantalla'] == 'productos' ? 6 : 0;
  late bool _visitedMarket = index == 6;
  late int _lastMenuPage = index == 4 ? 4 : 2;
  final _menuCalendar = GlobalKey<_MenuCalendarState>();
  final _journal = FoodJournal();
  final _planner = GlobalKey<_PlannerPageState>();
  late HomePage _assistantHome;
  Timer? _noticeTimer;
  final _pantry = GlobalKey<_PantryPageState>();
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
    _noticeTimer=Timer.periodic(const Duration(seconds:30),(_)=>_scanNotices(this));
  }

  bool _openCompareOnStart =
      kIsWeb && Uri.base.queryParameters['pantalla'] == 'precios';

  bool _chefLink = kIsWeb && Uri.base.queryParameters['pantalla'] == 'chef';
  void _journalChanged() {
    if(_chefLink && _journal.ready && !_journal.readFailed){
      _chefLink=false;
      WidgetsBinding.instance.addPostFrameCallback((_){final r=_journal.findRecipe('arroz-curry'); if(mounted && r!=null)_openChef(r,r.servings);});
    }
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
    _noticeTimer?.cancel();
    _journal.removeListener(_journalChanged);
    _journal.dispose();
    super.dispose();
  }

  void _openChef(Recipe recipe, int portions) {
    chefDevice('unlock');
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => _ChefPage(recipe: recipe, portions: portions, journal: _journal, pantry: _pantry)));
  }

  void _openRecipe(Recipe recipe) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => RecipeDetailPage(
        journal: _journal,
        recipeId: recipe.id, onChef: _openChef,
        onPlan: (recipe) => _planner.currentState!.addRecipe(recipe),
      ),
    ),
  );

  Future<void> _openSavings(String tab) => _shoppingWorkspace(context, tab, _journal, _pantry.currentState, _menuCalendar.currentState);

  int get _primaryIndex => _primaryPages.indexOf(switch(index) {3 || 4 => 2, 7 => 5, _ => index});
  void _selectPrimary(int value) => _selectPage(value == 1 ? _lastMenuPage : _primaryPages[value]);

  void _selectPage(int page) {
    Navigator.of(context).popUntil((route) => route.isFirst);
    setState(() {
      index = page;
      if (_menuPages.any((item) => item.$1 == page)) _lastMenuPage = page;
      if (page == 6) _visitedMarket = true;
    });
  }

  Future<void> _openKitchenQuiz() async {
    final destination = await Navigator.push<int>(context, MaterialPageRoute(
      builder: (_) => _KitchenQuiz(_journal)));
    if (mounted && destination != null) _selectPage(destination);
  }

  void _openComparison() => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => RetailPricesPage(journal: _journal),
    ),
  );

  void _openBalance() => Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>_SmartBalance(_journal,_pantry.currentState,_menuCalendar.currentState)));
  void _openDaily() { if(!_journal.counting){_openBalance();return;} Navigator.of(context).push(
    MaterialPageRoute<void>(builder: (_) => DailyEnergyPage(journal: _journal)),
  );}

  @override
  Widget build(BuildContext context) {
    if (!_journal.ready) {
      return const _OpeningTable();
    }
    if (_journal.readFailed) {
      return Scaffold(
        body: Center(
          child: Padding(padding: const EdgeInsets.all(24), child: Column(mainAxisSize: MainAxisSize.min, children: [
            Image.asset('assets/branding/puchero.png', height: 110, excludeFromSemantics: true),
            const SizedBox(height: 20),
            Text('Tu cuaderno necesita un momento', textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 12),
            const Text('No hemos podido cargar tus datos. Vuelve a intentarlo para abrir Sobremesa.', textAlign: TextAlign.center),
            const SizedBox(height: 20),
            FilledButton.icon(onPressed: _journal.load, icon: const Icon(Icons.refresh), label: const Text('Volver a intentar')),
            TextButton(onPressed:()async{
              final ok=await _journal.restorePreviousJournal();
              if(!ok&&context.mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('No hay una copia anterior que se pueda recuperar.')));
            },child:const Text('Recuperar la versión anterior del diario')),
          ])),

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
        batchWeek: () => _planner.currentState?._batchWeek(),
        calendar: () => _menuCalendar.currentState,
        onBudget: kIsWeb ? () => _openSavings('budget') : null,
        journal: _journal, stock: _stock, meals: [...?_planner.currentState?.meals, ...?_menuCalendar.currentState?.upcoming], selectPage: _selectPage, editProfile: _openKitchenQuiz,
        onPersonalize: _journal.kitchenProfile.isEmpty ? _openKitchenQuiz : null,
        boardRecipes: _journal.recipes.where((r) => _journal.allowsForProfile(r) && _kitchenAllows(_journal.kitchenProfile, r)).toList(),
        openBoardRecipe: _openRecipe, onChef: (r) => _openChef(r,r.servings),
        displayName: _journal.displayName,
        consumed: _journal.consumedOn(DateTime.now()),
        target: _journal.target,
        suggested: suggested,
        missingIngredients: suggestions.firstOrNull?.missing.length,
        onRecipe: suggested == null ? null : () => _openRecipe(suggested),
        onDaily: _openDaily,
        onCompare: _openComparison,
        onQuiz: _journal.counting ? () => _openGoalQuiz(context, _journal) : _openBalance,
      ),
      PantryPage(
        key: _pantry, onCook: () => _selectPage(2),
        journal: _journal,
        onChanged: (names) => setState(() => _stock = names),
      ),
      EatNowPage(
        journal: _journal,
        pantry: _pantryNames,
        useSoon: _useSoon,
        openRecipe: _openRecipe,
      ),
      PlannerPage(key: _planner, journal: _journal, onChanged: () => setState(() {})),
      WeeklyPrepPage(key: _menuCalendar, onShopping:kIsWeb ? () => _openSavings('menu') : null, active: index == 4, journal: _journal, openRecipe: _openRecipe, stock: _stock, onChanged: () => setState(() {})),
      ProfilePage(onSettings:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>_SystemSettings(this))),onBalance:_openBalance,onPersonalize: _openKitchenQuiz,
        onDaily: _openDaily,
        journal: _journal,
        onAdvice: () => setState(() => index = 7),
      ),
      _visitedMarket ? RetailPricesPage(journal: _journal, embedded: true, onShopping: kIsWeb ? () => _openSavings('list') : null) : const SizedBox.shrink(),
      _AdvicePage(counting:_journal.counting,
        plan: _journal.eatingPlan,
        recipes: suggestions.map((suggestion) => suggestion.recipe).toList(),
        onRecipe: _openRecipe,
        useSoon: _useSoon,
        onRecommendations: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => RetailPricesPage(
              journal: _journal,
              showRecommendations: true,
            ),
          ),
        ),
        onPantry: () => setState(() => index = 1),
        onWeeklyPlan: () => _selectPage(4),
      ),
    ];
    _assistantHome = pages.first as HomePage;
    return LayoutBuilder(
      builder: (context, viewport) {
        final width = viewport.maxWidth;
        final wide = width >= 680;
        final primary = _primaryIndex;
        final destinations = [
          for (final (name, label) in _primaryLinks)
            NavigationDestination(icon: _TableIcon(name), label: label),
        ];
        return Scaffold(
          backgroundColor: _colors(context).surface,
          body: SafeArea(
            child: Row(children: [
              if (width >= _TableStyle.desktop) _KitchenSidebar(this),
              Expanded(key: const ValueKey('shell-content'), child: Column(
              children: [
                _NavigationTools(state: this, inShell: true, sidebar: width >= _TableStyle.desktop),
                Expanded(
                  key: const ValueKey('main-pages'),
                  child: Material(
                    color: _colors(context).surface,
                    child: Center(child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: _TableStyle.page),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      if (primary == 1) _MenuTabs(index, _selectPage),
                      Expanded(child: IndexedStack(
                      index: index,
                      sizing: StackFit.expand,
                      children: [
                        for (var page = 0; page < pages.length; page++)
                          AnimatedOpacity(
                            opacity: index == page ? 1 : .65,
                            duration: MediaQuery.disableAnimationsOf(context)
                                ? Duration.zero
                                : const Duration(milliseconds: 180),
                            curve: Curves.easeOutCubic,
                            child: TickerMode(enabled: index == page, child: pages[page]),
                          ),
                      ],
                    )),]),)),
                  ),
                ),
              ],
            )),]),
          ),
          bottomNavigationBar: wide
              ? null
              : GestureDetector(
                  onHorizontalDragEnd: (details) {
                    final speed = details.primaryVelocity ?? 0;
                    if (speed.abs() > 200) _selectPrimary((primary + (speed < 0 ? 1 : -1)).clamp(0, 4));
                  },
                  child: NavigationBar(selectedIndex: primary, onDestinationSelected: _selectPrimary, destinations: destinations)),
        );
      },
    );
  }
}

class _AdaptiveFields extends StatelessWidget {
  const _AdaptiveFields({required this.first, required this.second, this.trailingAction = false});
  final Widget first, second;
  final bool trailingAction;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
    if (box.maxWidth < MediaQuery.textScalerOf(context).scale(16) * 23) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        first, const SizedBox(height: 16), second,
      ]);
    }
    return Row(children: [
      Expanded(child: first), const SizedBox(width: 16),
      if (trailingAction) second else Expanded(child: second),
    ]);
  });
}

class _WorkspaceColumns extends StatefulWidget {
  const _WorkspaceColumns({required this.sections, this.frameSections = false});
  final bool frameSections;
  final List<(String, List<Widget>)> sections;

  @override
  State<_WorkspaceColumns> createState() => _WorkspaceColumnsState();
}

class _WorkspaceColumnsState extends State<_WorkspaceColumns> {
  String? selected;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
    final sections = widget.sections.where((s) => s.$2.isNotEmpty).toList();
    final active = sections.firstWhere((s) => s.$1 == selected, orElse: () => sections.first);
    final unit = MediaQuery.textScalerOf(context).scale(16);
    final compact = box.maxWidth < unit * 44;
    Widget panel((String, List<Widget>) section) {
      final content = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: section.$2);
      if (!widget.frameSections) return KeyedSubtree(key: ValueKey(section.$1), child: content);
      return Card(key: ValueKey(section.$1), margin: EdgeInsets.zero,
        child: Padding(padding: EdgeInsets.all(compact ? 16 : 24), child: content));
    }
    if (compact) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: _ActionStrip(children: [
            for (final section in sections)
              ChoiceChip(label: Text(section.$1), selected: section == active,
                onSelected: (_) => setState(() => selected = section.$1)),
          ]),
        ),
        Expanded(child: SingleChildScrollView(
          key: PageStorageKey(active.$1), padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          child: panel(active),
        )),
      ]);
    }
    final columns = sections.map(panel).toList();
    if (columns.length == 3 && box.maxWidth < unit * 70) {
      final middle = columns.removeAt(1);
      columns[0] = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        columns.first, const SizedBox(height: 24), middle,
      ]);
    }
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 40),
      child: Row(spacing: _TableStyle.gap, crossAxisAlignment: CrossAxisAlignment.start,
        children: [for (final column in columns) Expanded(child: column)]),
    );
  });
}

class _CreateAction extends StatelessWidget {
  const _CreateAction(this.label, this.onPressed);
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.sizeOf(context).width < 600) {
      return FloatingActionButton(
        tooltip: label, heroTag: null, onPressed: onPressed,
        child: const Icon(Icons.add),
      );
    }
    return FloatingActionButton.extended(
      heroTag: null, onPressed: onPressed, icon: const Icon(Icons.add),
      label: Text(label),
    );
  }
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
    margin: const EdgeInsets.fromLTRB(24, 12, 24, 12),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: Theme.of(context).textTheme.headlineLarge?.copyWith(
                  fontSize: MediaQuery.sizeOf(context).width >= 960 ? 36 : 28,
                ),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 8),
                Text(
                  subtitle!,
                  style: TextStyle(
                    color: _colors(context).onSurfaceVariant,
                    fontSize: 15,
                    height: 1.4,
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

class HomePage extends StatelessWidget {
  final VoidCallback? batchWeek;
  final _MenuCalendarState? Function()? calendar;
  final FoodJournal journal;
  final List<PantryItem> stock;
  final List<MealPlan> meals;
  final ValueChanged<int> selectPage;
  final VoidCallback editProfile;
  final VoidCallback? onPersonalize, onBudget;
  final String displayName;
  final List<Recipe> boardRecipes;
  final ValueChanged<Recipe> openBoardRecipe, onChef;
  const HomePage({
    this.batchWeek,
    this.calendar,
    super.key,
    this.onPersonalize, this.onBudget,
    required this.journal, required this.stock, required this.meals, required this.selectPage, required this.editProfile,
    required this.boardRecipes,
    required this.openBoardRecipe, required this.onChef,
    required this.displayName,
    required this.consumed,
    required this.target,
    required this.suggested,
    required this.missingIngredients,
    required this.onRecipe,
    required this.onDaily,
    required this.onCompare,
    required this.onQuiz,
  });

  final double consumed;
  final int? target;
  final Recipe? suggested;
  final int? missingIngredients;
  final VoidCallback? onRecipe;
  final VoidCallback onDaily, onCompare, onQuiz;
  @override
  Widget build(BuildContext context) => _HomeDashboard(home: this, board: Padding(
        padding: const EdgeInsets.only(top: 8),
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
                  ?.copyWith(color: _colors(context).onSurfaceVariant),
            ),
            const SizedBox(height: 16),
            LayoutBuilder(builder: (context, box) {
              final columns = (box.maxWidth / 300).floor().clamp(1, 3);
              final width = (box.maxWidth - 16 * (columns - 1)) / columns;
              return Wrap(spacing: 16, runSpacing: 16, children: [
                for (final id in const ['tostada-mediterranea', 'macarrones-fit', 'pure-mantequilla', 'salmon-horno', 'arroz-curry'])
                  if (boardRecipes.where((r) => r.id == id).firstOrNull case final recipe?)
                    SizedBox(width: width, child: Card(margin: EdgeInsets.zero, clipBehavior: Clip.antiAlias,
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        InkWell(onTap: () => openBoardRecipe(recipe), child: AspectRatio(aspectRatio: 1.8,
                          child: Image.asset(_dishPhoto(id)!, fit: BoxFit.cover, semanticLabel: recipe.name))),
                        Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(recipe.name, style: Theme.of(context).textTheme.titleMedium),
                          const SizedBox(height: 8),
                          Text([recipe.kind.label, if (recipe.minutes != null) '${recipe.minutes} min'].join(' · ')),
                          const SizedBox(height: 8),
                          Wrap(spacing: 12, runSpacing: 12, children: [
                            TextButton(onPressed: () => openBoardRecipe(recipe), child: const Text('Ver receta')),
                            if (kIsWeb && _dishFilm(id) != null)
                              TextButton.icon(onPressed: _dishFilm(id), icon: const Icon(Icons.play_circle_outline, size: 20), label: const Text('Vídeo ilustrativo')),
                          ]),
                        ])),
                      ]),
                    )),
              ]);
            }),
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
      style: Theme.of(context).textTheme.titleLarge,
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
  const PlannerPage({super.key, required this.journal, this.onChanged});
  final VoidCallback? onChanged;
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
  DateTime _week = DateTime.now();
  ProfilePreferences? _plannerPrefs;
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
      final preferences = await ProfilePreferences.getInstance();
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
        widget.onChanged?.call();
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
      final preferences = _plannerPrefs!;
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
        widget.onChanged?.call();
        _remind();
      }
    } finally {
      _writing = false;
    }
  }

  Future<bool> addRecipe(Recipe recipe) => _editMeal(recipe: recipe);

  Future<void> _batchWeek() async {
    final monday = DateTime(_week.year, _week.month, _week.day)
        .subtract(Duration(days: _week.weekday - 1));
    final available = widget.journal.recipes.where((r) => r.kind == MealKind.comida || r.kind == MealKind.cena).toList();
    if (available.isEmpty) return;
    final chosen = ['macarrones-fit', 'cocina-2', 'cocina-14', 'macarrones-fit', 'cocina-2'].map((id) => widget.journal.findRecipe(id) ?? available.first).toList();
    var people = 1;
    final confirmed = await showDialog<bool>(context: context, builder: (dialog) => StatefulBuilder(builder: (dialog, refresh) {
    final excluded = widget.journal.excluded;
    final conflicts = chosen.expand((r) => r.ingredients).where((i) => excluded.any((e) => _matchesName(i.name, e))).map((i) => i.name).toSet();
    final amounts = <String, double>{};
    for (final recipe in chosen) {
      for (final ingredient in recipe.ingredients) {
        amounts.update(ingredient.name, (v) => v + ingredient.grams * people / recipe.servings, ifAbsent: () => ingredient.grams * people / recipe.servings);
      }
    }
    final groups = PantryGroup.values.where((g) => amounts.keys.any((n) => _suggestPantryGroup(n) == g));
    return AlertDialog(
      title: const Text('Una tarde, cinco comidas'),
      scrollable: true,
      content: SizedBox(width: 500, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Elige una comida para cada día. Junta las recetas repetidas y cocínalas en una sesión.'),
        DropdownButtonFormField<int>(
          menuMaxHeight: 360,
          borderRadius: const BorderRadius.all(Radius.circular(16)),
          initialValue: people, decoration: const InputDecoration(labelText: 'Personas'), items: [for (var n = 1; n <= 6; n++) DropdownMenuItem(value: n, child: Text('$n ${n == 1 ? 'persona' : 'personas'}'))], onChanged: (n) => refresh(() => people = n!)),
        const SizedBox(height: 12),
        for (var i = 0; i < chosen.length; i++) _RecipePicker(
          label: const ['Lunes', 'Martes', 'Miércoles', 'Jueves', 'Viernes'][i],
          recipes: available,
          selected: chosen[i].id,
          onChanged: (recipe) => refresh(() => chosen[i] = recipe!),
        ),
        if (conflicts.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 12), child: Text('Revisa tus exclusiones: ${conflicts.join(', ')}. Cambia las recetas antes de usar este menú.', style: const TextStyle(color: Colors.red))),
        const SizedBox(height: 16),
        const Text('Lista de ingredientes', style: TextStyle(fontWeight: FontWeight.bold)),
        for (final group in groups) ...[
          Padding(padding: const EdgeInsets.only(top: 8), child: Text(group.label, style: const TextStyle(fontWeight: FontWeight.bold))),
          for (final name in amounts.keys.where((n) => _suggestPantryGroup(n) == group)) Text('$name · ${_number(amounts[name]!)} g'),
        ],
        const SizedBox(height: 16),
        const Text('Tu sesión de cocina', style: TextStyle(fontWeight: FontWeight.bold)),
        const Text('1. Lava y prepara los ingredientes; separa la carne cruda de los alimentos listos para comer.\n2. Cocina cada receta siguiendo sus instrucciones y ajustando las cantidades a las raciones indicadas abajo. Puedes preparar varias a la vez.\n3. Reparte en recipientes por día y persona. Etiquétalos. Refrigera o congela cuanto antes, sin superar dos horas a temperatura ambiente; congela el mismo día las raciones para más adelante y descongélalas en la nevera.'),
        for (final recipe in chosen.toSet()) Text('${recipe.name}: ${chosen.where((r) => r.id == recipe.id).length * people} raciones'),
        const SizedBox(height: 8),
        const Text('Las cantidades se basan en tus recetas actuales. Algunas preparaciones quedan mejor si se terminan justo antes de comer. Revisa ingredientes, alergias y conservación.'),
      ])),
      actions: [TextButton(onPressed: () => Navigator.pop(dialog, false), child: const Text('Cerrar')), FilledButton(onPressed: conflicts.isEmpty ? () => Navigator.pop(dialog, true) : null, child: const Text('Añadir al menú'))],
    );
    }));
    if (confirmed != true || !mounted) return;
    final stamp = DateTime.now().microsecondsSinceEpoch;
    await _saveFoodData(context, () => _writeMeals(() => [
      ...meals,
      for (var i = 0; i < chosen.length; i++) MealPlan(
        _dayKey(monday.add(Duration(days: i))), chosen[i].name, 'Comida preparada',
        id: 'batch-$stamp-$i', recipeId: chosen[i].id,
        start: monday.add(Duration(days: i, hours: 14)), reminder: 0,
        description: '$people ${people == 1 ? 'ración' : 'raciones'} del menú preparado en una sesión.',
      ),
    ]));
  }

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
      if (_plannerPrefs==null || !_noticeAllowed(_plannerPrefs!,'meal',now) || !_alreadyReminded.add(key)) continue;
      final notice = '${event.title} · ${_eventDate(start)}';
      if (_plannerPrefs?.getBool('${_noticeKey}browser')??_browserNotices) notifyFromBrowser('Comida próxima', _plannerPrefs?.getBool('${_noticeKey}private')==false?notice:'Tienes una comida próxima.');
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
          allowed ? 'Listo. Te avisaremos antes de la comida.' : 'No se pudieron activar. Puedes usar los avisos de tu calendario.',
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
    body: ListView(
      padding: const EdgeInsets.only(bottom: 40),
      children: [
        PageHeader(
          action: _CreateAction('Planificar',() => _editMeal()),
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
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Card(margin:EdgeInsets.zero,child:Padding(padding:const EdgeInsets.all(16),child:Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              IconButton(tooltip: 'Semana anterior', onPressed: () => setState(() => _week = _week.subtract(const Duration(days: 7))), icon: const Icon(Icons.chevron_left)),
              Expanded(child: Text('Menú semanal', textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleLarge)),
              IconButton(tooltip: 'Semana siguiente', onPressed: () => setState(() => _week = _week.add(const Duration(days: 7))), icon: const Icon(Icons.chevron_right)),
            ]),
            for (var i = 0; i < 7; i++) Builder(builder: (context) {
              final monday = DateTime(_week.year, _week.month, _week.day).subtract(Duration(days: _week.weekday - 1));
              final day = monday.add(Duration(days: i));
              final dayMeals = ordered.where((m) => m.start != null && _dayKey(m.start!) == _dayKey(day)).toList();
              return ListTile(
                shape: _TableStyle.control,
                tileColor: _dayKey(day)==_dayKey(DateTime.now())?_colors(context).primaryContainer:null,
                contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                title: Text('${const ['Lunes', 'Martes', 'Miércoles', 'Jueves', 'Viernes', 'Sábado', 'Domingo'][i]} ${day.day}/${day.month}'),
                subtitle: Text(dayMeals.isEmpty ? 'Sin comidas planificadas' : dayMeals.map((m) => m.title).join(' · ')),
                trailing: const Icon(Icons.calendar_today_outlined),
              );
            }),
          ]))),
        ),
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
        tileColor: _colors(context).surfaceContainerLow,
        onTap: onEdit,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(17)),
        title: Text(
          meal.day,
          style: TextStyle(
            fontSize: 11,
            color: _colors(context).secondary,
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

class _AdvicePage extends StatelessWidget {
  final bool counting;
  const _AdvicePage({required this.counting,
    required this.plan,
    required this.recipes,
    required this.onRecipe,
    required this.useSoon,
    required this.onRecommendations,
    required this.onPantry,
    required this.onWeeklyPlan,
  });

  final EatingPlan plan;
  final List<Recipe> recipes;
  final ValueChanged<Recipe> onRecipe;
  final List<String> useSoon;
  final VoidCallback onRecommendations, onPantry, onWeeklyPlan;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (title, tip) = switch (plan) {
      EatingPlan.balanced => (
        'Varía tus platos a lo largo de la semana',
        'Alterna legumbres, verduras, cereales integrales y fuentes de proteína como pescado o huevos. Elige combinaciones que puedas repetir con gusto.',
      ),
      EatingPlan.slowBulk => (
        'Construye comidas que apoyen tu entrenamiento',
        'Combina una fuente de proteína con arroz, pasta o patata según lo que te apetezca. Puedes empezar por ajustar las raciones de platos que ya sueles preparar.',
      ),
      EatingPlan.fastBulk => (
        'Añade energía que puedas sostener',
        'Elige platos completos con proteína e hidratos. Si te cuesta comer más en una sola sentada, reparte lo previsto en varias comidas o añade una merienda.',
      ),
      EatingPlan.definition => (
        'Conserva comidas completas durante la definición',
        'Incluye fuentes de proteína como merluza, pollo o tofu y combina con verduras. Ajusta la guarnición a tu hambre y a cómo te va en el entrenamiento.',
      ),
      EatingPlan.fatLoss => (
        'Elige platos que puedas mantener',
        'Prueba platos con legumbres, verduras y fuentes de proteína. Planifica opciones sencillas que te gusten para los días con menos tiempo.',
      ),
    };
    final (ideas, progress) = switch (plan) {
      EatingPlan.balanced => (
        const [
          ('cocina-2', 'Los garbanzos aportan fibra y proteína vegetal. Las espinacas añaden verdura al mismo plato.'),
          ('pasta-atun-tomate', 'La pasta integral aporta hidratos y fibra, y el atún aporta proteína.'),
          ('salmon-horno', 'Alterna con pescado azul y acompáñalo de patata y espárragos.'),
          ('cocina-16', 'El tofu te permite variar las fuentes de proteína.'),
        ],
        const [
          ('Fíjate en la variedad', 'Al final de la semana, revisa si has alternado verduras, legumbres, cereales integrales y distintas fuentes de proteína.'),
          ('Guarda tus platos comodín', 'Elige un par de recetas sencillas para los días con poco tiempo y compra sus ingredientes con antelación.'),
        ],
      ),
      EatingPlan.slowBulk => (
        const [
          ('macarrones-fit', 'El pavo aporta proteína y la pasta integral aporta hidratos para acompañar el entrenamiento.'),
          ('pollo-patatas-horno', 'Una base de pollo, patata y pimientos que puedes preparar para varias comidas.'),
          ('cocina-9', 'El yogur aporta proteína y las nueces añaden energía en una merienda fácil de ajustar.'),
          ('cocina-18', 'El boniato y los garbanzos aportan hidratos y los garbanzos también aportan proteína vegetal.'),
        ],
        const [
          ('Apunta cargas y repeticiones', 'Compara tu rendimiento en los mismos ejercicios. Apunta también si recuperas bien entre sesiones.'),
          ('Cambia una cosa cada vez', 'Si necesitas ajustar lo que comes, empieza por una ración o una merienda y observa la tendencia antes de volver a cambiarla.'),
        ],
      ),
      EatingPlan.fastBulk => (
        const [
          ('burrito-pollo', 'El arroz y las tortillas añaden energía, y el pollo aporta proteína. Puedes repartir el relleno en varias tomas.'),
          ('nhoquis-tomate-pollo', 'Los ñoquis aportan hidratos, con pollo y mozzarella como acompañamiento.'),
          ('cocina-9', 'La pera, el yogur y las nueces forman una merienda que puedes servir aparte del plato principal.'),
          ('cocina-11', 'El cuscús y las almendras ofrecen una alternativa para variar la guarnición.'),
        ],
        const [
          ('Reparte la comida si te cuesta acabarla', 'Deja una merienda preparada y revisa qué tamaño de ración te resulta cómodo.'),
          ('Mira el conjunto', 'Si registras el peso, fíjate en la tendencia de varias semanas junto con tus cargas y tu recuperación. Si la subida es más rápida de lo previsto, revisa las raciones.'),
        ],
      ),
      EatingPlan.definition => (
        const [
          ('cocina-12', 'La merluza es una fuente de proteína y la cocción en papillote te permite prepararla con verduras.'),
          ('lasana-berenjena-pollo', 'El pollo aporta proteína y la berenjena hace de base vegetal del plato.'),
          ('cocina-16', 'El tofu aporta proteína vegetal y te ayuda a variar respecto al pescado o al pollo.'),
          ('merluza-patata-guisantes', 'Combina pescado, una guarnición de patata y guisantes en el mismo plato.'),
        ],
        const [
          ('Vigila el rendimiento', 'Registra cargas y repeticiones. Si baja tu rendimiento durante varias sesiones o notas fatiga persistente, revisa cómo estás comiendo y descansando.'),
          ('Observa tendencias', 'Si registras el peso o el perímetro, compáralos en condiciones parecidas y revisa varias semanas antes de ajustar raciones.'),
        ],
      ),
      EatingPlan.fatLoss => (
        const [
          ('cocina-4', 'Las lentejas aportan fibra y proteína vegetal. Puedes dejar la ensalada preparada.'),
          ('merluza-patata-guisantes', 'La merluza aporta proteína y los guisantes añaden fibra. La patata completa la guarnición.'),
          ('cocina-2', 'Garbanzos y espinacas son una combinación de legumbre y verdura sencilla de repetir.'),
          ('cocina-16', 'El tofu aporta otra opción de proteína vegetal para variar durante la semana.'),
        ],
        const [
          ('Ponte una meta pequeña', 'Por ejemplo, deja prevista una comida casera para tu día más ocupado. Revisa cada semana si la idea te facilita comer como querías.'),
          ('Observa qué te ayuda a ser constante', 'Anota qué platos te dejaron satisfecho y cómo dormiste. Si sigues tu peso, mira la tendencia y no saques conclusiones de una sola medición.'),
        ],
      ),
    };
    final byId = {for (final recipe in recipes) recipe.id: recipe};
    final originals = {for (final recipe in Recipe.examples) recipe.id: recipe};
    final meals = [
      for (final (id, why) in ideas)
        if (byId[id] case final recipe?)
          if (originals[id] case final original?)
            if (recipe.ingredients.length == original.ingredients.length &&
                recipe.ingredients.every((ingredient) => original.ingredients.any(
                  (entry) => _normalize(entry.name) == _normalize(ingredient.name),
                )))
              (recipe, why),
    ];
    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        const PageHeader(
          title: 'Consejos',
          subtitle: 'Qué comer, por qué encaja y cómo seguir tu progreso.',
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: _forest,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: theme.textTheme.headlineSmall?.copyWith(
                      color: Colors.white, fontWeight: FontWeight.w800,
                    )),
                    const SizedBox(height: 8),
                    Text(plan.label, style: const TextStyle(
                      color: Color(0xFFF5D696), fontWeight: FontWeight.w700,
                    )),
                    const SizedBox(height: 8),
                    Text(tip, style: const TextStyle(color: Colors.white, height: 1.4)),
                    const SizedBox(height: 16),
                    FilledButton.tonalIcon(
                      onPressed: onRecommendations,
                      icon: const Icon(Icons.storefront_outlined),
                      label: const Text('Ver productos recomendados'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              Text('Qué comer y por qué', style: theme.textTheme.titleLarge),
              const SizedBox(height: 8),
              if (meals.isEmpty)
                const Text('Ahora mismo no hay recetas sugeridas para este objetivo que respeten tus exclusiones. Puedes consultar otras ideas en el recetario.')
              else
                Card(
                  margin: EdgeInsets.zero,
                  child: Column(children: [
                    for (final (recipe, why) in meals.take(3)) ...[
                      ListTile(
                        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                        title: Text(recipe.name),
                        subtitle: Text(!counting?why:'${recipe.kind.label} · ≈ ${recipe.kcalPerServing.round()} kcal por ración\n$why'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => onRecipe(recipe),
                      ),
                      if (recipe != meals.take(3).last.$1) const Divider(height: 1),
                    ],
                  ]),
                ),
              const SizedBox(height: 24),
              Text('Cómo seguir tu progreso', style: theme.textTheme.titleLarge),
              const SizedBox(height: 8),
              Card(
                margin: EdgeInsets.zero,
                child: Column(children: [
                  for (final (heading, detail) in progress)
                    ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                      leading: Icon(Icons.check_circle_outline, color: _colors(context).primary),
                      title: Text(heading),
                      subtitle: Text(detail),
                    ),
                ]),
              ),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: () => launchUrl(Uri.parse(switch (plan) {
                    EatingPlan.slowBulk || EatingPlan.fastBulk =>
                      'https://pubmed.ncbi.nlm.nih.gov/31247944/',
                    EatingPlan.fatLoss =>
                      'https://www.cdc.gov/healthy-weight-growth/losing-weight/index.html',
                    _ => 'https://www.aesan.gob.es/es/nutricion/recomendaciones-dieteticas',
                  }), mode: LaunchMode.externalApplication),
                  child: const Text('Ver referencia'),
                ),
              ),
              const SizedBox(height: 24),
              Text('Para tu próxima compra', style: theme.textTheme.titleLarge),
              const SizedBox(height: 8),
              Card(
                margin: EdgeInsets.zero,
                child: Column(children: [
                  ListTile(
                    leading: Icon(Icons.kitchen_outlined, color: _colors(context).primary),
                    title: const Text('Empieza por lo que tienes'),
                    subtitle: Text(useSoon.isEmpty
                        ? 'Revisa el almacén y marca lo que quieras gastar esta semana.'
                        : 'Tienes para aprovechar pronto: ${useSoon.take(3).join(', ')}.'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: onPantry,
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: Icon(Icons.calendar_month_outlined, color: _colors(context).primary),
                    title: const Text('Planifica antes de comprar'),
                    subtitle: const Text('Decide qué vas a cocinar y apunta solo lo que te falta.'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: onWeeklyPlan,
                  ),
                ]),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class ProfilePage extends StatelessWidget {
  final VoidCallback? onSettings;
  final VoidCallback? onBalance;
  const ProfilePage({super.key, this.onSettings,this.onBalance, required this.onDaily, required this.journal, this.onAdvice, this.onPersonalize});
  final FoodJournal journal;
  final VoidCallback onDaily;
  final VoidCallback? onAdvice, onPersonalize;
  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.only(bottom: 32),
    children: [
      const PageHeader(title: 'Mi perfil', subtitle: 'Tu espacio en Sobremesa'),

      Padding(padding: const EdgeInsets.symmetric(horizontal:24,vertical:4), child: _ProfileOptions(children:[
        if(onBalance!=null) _ProfileRow(Icons.balance,'SmartBalance','Perfil nutricional y reparto familiar',onTap:onBalance),
        const Card(margin:EdgeInsets.zero,child:_ReadingPreference()),
        if(onSettings!=null)_ProfileRow(Icons.settings_outlined,'Ajustes','Preferencias, privacidad y datos',onTap:onSettings),
        _ProfileRow(Icons.notifications_outlined,'Notificaciones','Avisos y horarios de silencio',onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>_NoticePage(journal)))),
        if (onAdvice != null) _ProfileRow(Icons.lightbulb_outline,'Consejos','Ideas para tu plan de comidas',onTap:onAdvice),
        if (onPersonalize != null) _ProfileRow(Icons.restaurant_menu,'Mi cuestionario de cocina','Gustos, horarios y presupuesto',onTap:onPersonalize),
      ])),
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: _forest,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: MediaQuery.sizeOf(context).width < 480 ? 24 : 40,
                backgroundColor: const Color(0xFFF5D696),
                backgroundImage: journal.portrait.isEmpty
                    ? null
                    : MemoryImage(base64Decode(journal.portrait)),
                child: journal.portrait.isEmpty
                    ? const Icon(Icons.person, size: 44, color: _forest)
                    : null,
              ),
              const SizedBox(width: 16),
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
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 12),
        child: Card(margin:EdgeInsets.zero,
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
      Padding(padding:const EdgeInsets.symmetric(horizontal:24),child:_ProfileOptions(children:[
      if(journal.counting) ...[
        _ProfileRow(
          Icons.flag_outlined,
          'Mis objetivos',
          'Configura tu equilibrio diario',
          onTap: onDaily,
        ),
      ],
      if(journal.counting)...[
        _ProfileRow(
          Icons.explore_outlined,
          journal.eatingPlan.label,
          journal.habit.isEmpty
              ? 'Descubre tu plan paso a paso'
              : journal.habit,
          onTap: () => _openGoalQuiz(context, journal),
        ),
      ],
        if (journal.stores.isNotEmpty)
          Padding(
            padding: const EdgeInsets.all(20),
            child: _StoreMaps(journal.stores, journal.area),
          ),
      if(journal.counting)...[
        _ProfileRow(
          Icons.restaurant_outlined,
          'Mi registro de hoy',
          '${journal.consumedOn(DateTime.now()).round()} kcal registradas · ${journal.target == null ? "Objetivo pendiente" : "Objetivo de ${journal.target} kcal"}',
          onTap: onDaily,
        ),
      ],
      ])),
    ],
  );
}

class _ProfileOptions extends StatelessWidget {
  const _ProfileOptions({required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder:(context,box){
    final paired=box.maxWidth >= MediaQuery.textScalerOf(context).scale(16)*46;
    return Column(spacing:16,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      for(int i=0;i<children.length;i+=paired?2:1)
        if(paired&&i+1<children.length)
          IntrinsicHeight(child:Row(spacing:16,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
            Expanded(child:children[i]),Expanded(child:children[i+1]),
          ]))
        else children[i],
    ]);
  });
}

class _ProfileRow extends StatelessWidget {
  const _ProfileRow(this.icon, this.title, this.detail, {this.onTap});
  final VoidCallback? onTap;
  final IconData icon;
  final String title, detail;
  @override
  Widget build(BuildContext context) => Card(
      margin: EdgeInsets.zero,
      child: ListTile(
        onTap: onTap,
        leading: Icon(icon, color: _colors(context).secondary),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text(detail),
        trailing: const Icon(Icons.chevron_right),
      ),
  );
}
