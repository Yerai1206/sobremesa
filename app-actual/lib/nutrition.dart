part of 'main.dart';

double? _decimal(String value) =>
    double.tryParse(value.trim().replaceAll(',', '.'));

String _number(num value) => value
    .toStringAsFixed(2)
    .replaceFirst(RegExp(r'\.?0+$'), '')
    .replaceAll('.', ',');

String _normalize(String text) {
  final value = text.toLowerCase();
  return value
      .replaceAll(RegExp('[áàä]'), 'a')
      .replaceAll(RegExp('[éèë]'), 'e')
      .replaceAll(RegExp('[íìï]'), 'i')
      .replaceAll(RegExp('[óòö]'), 'o')
      .replaceAll(RegExp('[úùü]'), 'u')
      .replaceAll(RegExp('[^a-z0-9ñ]+'), ' ')
      .trim();
}

bool _matchesName(String name, String term) {
  final normalized = _normalize(term);
  return normalized.isNotEmpty &&
      ' ${_normalize(name)} '.contains(' $normalized ');
}

enum MealKind {
  desayuno('Desayuno'),
  comida('Comida'),
  merienda('Merienda'),
  cena('Cena');

  const MealKind(this.label);
  final String label;

  static MealKind forHour(int hour) {
    if (hour < 11) return desayuno;
    if (hour < 16) return comida;
    if (hour < 20) return merienda;
    return cena;
  }
}

class Ingredient {
  const Ingredient(this.name, this.grams, this.kcalPer100g);
  final String name;
  final double grams;
  final double kcalPer100g;

  double get kcal => grams * kcalPer100g / 100;

  Map<String, Object> toJson() => {
    'name': name,
    'grams': grams,
    'kcalPer100g': kcalPer100g,
  };

  factory Ingredient.fromJson(Map<String, dynamic> json) => Ingredient(
    json['name'] as String,
    (json['grams'] as num).toDouble(),
    (json['kcalPer100g'] as num).toDouble(),
  );
}

class Recipe {
  const Recipe({
    required this.id,
    required this.name,
    required this.servings,
    required this.kind,
    required this.ingredients,
    required this.steps,
    this.minutes,
    this.difficulty,
    this.tags = const [],
  });

  final String id;
  final String name;
  final int servings;
  final MealKind kind;
  final List<Ingredient> ingredients;
  final String steps;
  final int? minutes;
  final String? difficulty;
  final List<String> tags;

  double get kcal => ingredients.fold(0.0, (total, item) => total + item.kcal);
  double get kcalPerServing => kcal / servings;

  Map<String, Object> toJson() => {
    'id': id,
    'name': name,
    'servings': servings,
    'kind': kind.name,
    'ingredients': ingredients.map((item) => item.toJson()).toList(),
    'steps': steps,
    'minutes': ?minutes,
    'difficulty': ?difficulty,
    'tags': tags,
  };

  factory Recipe.fromJson(Map<String, dynamic> json) => Recipe(
    id: json['id'] as String,
    name: json['name'] as String,
    servings: json['servings'] as int,
    kind: MealKind.values.byName(json['kind'] as String),
    ingredients: (json['ingredients'] as List)
        .cast<Map<String, dynamic>>()
        .map(Ingredient.fromJson)
        .toList(),
    steps: json['steps'] as String,
    minutes: json['minutes'] as int?,
    difficulty: json['difficulty'] as String?,
    tags: (json['tags'] as List? ?? []).cast<String>(),
  );

  // Editable examples with approximate energy values per 100 g.
  static const examples = [
    Recipe(
      id: 'pasta-limon',
      name: 'Pasta cremosa de limón y espinacas',
      servings: 4,
      kind: MealKind.cena,
      ingredients: [
        Ingredient('Pasta integral', 400, 350),
        Ingredient('Espinacas', 200, 23),
        Ingredient('Limón', 50, 29),
        Ingredient('Yogur natural', 250, 61),
        Ingredient('Parmesano', 80, 431),
      ],
      steps: 'Cuece la pasta. Saltea las espinacas y mezcla con yogur, limón y parmesano.',
    ),
    Recipe(
      id: 'tortilla-mediterranea',
      name: 'Tortilla mediterránea',
      servings: 2,
      kind: MealKind.comida,
      ingredients: [
        Ingredient('Huevos', 200, 143),
        Ingredient('Patata', 300, 77),
        Ingredient('Tomate', 100, 18),
        Ingredient('Aceite de oliva', 20, 884),
      ],
      steps: 'Cocina la patata y el tomate. Añade los huevos batidos y cuaja la tortilla.',
    ),
    Recipe(
      id: 'yogur-fruta',
      name: 'Bol de yogur y fruta',
      servings: 1,
      kind: MealKind.merienda,
      ingredients: [
        Ingredient('Yogur natural', 170, 61),
        Ingredient('Plátano', 100, 89),
        Ingredient('Avena', 30, 389),
      ],
      steps: 'Sirve el yogur con el plátano troceado y la avena.',
    ),
    ..._moreRecipes,
  ];
}

String _dayKey(DateTime day) =>
    '${day.year}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';

class Intake {
  const Intake(
    this.name,
    this.kcal,
    this.day, {
    this.planId,
    this.person = '',
    this.macros = const [],
  });
  final String person;
  final List<double?> macros;
  final String name;
  final double kcal;
  final String day;
  final String? planId;

  Map<String, Object?> toJson() => {
    'name': name,
    'kcal': kcal,
    'day': day,
    'planId': planId,
    'person': person,
    'macros': macros,
  };

  factory Intake.fromJson(Map<String, dynamic> json) => Intake(
    json['name'] as String,
    (json['kcal'] as num).toDouble(),
    json['day'] as String,
    planId: json['planId'] as String?,
    person: json['person'] ?? '',
    macros: [for (final v in json['macros'] ?? []) (v as num?)?.toDouble()],
  );
}

class FoodJournal extends ChangeNotifier {
  static const _key = 'sobremesa.nutrition.v1';

  List<Recipe> recipes = Recipe.examples;
  List<Intake> entries = const [];
  List<StorePrice> prices = const [];
  Map<String, double> retailBasket = const {};
  Map<String, RetailOffer> retailOffers = const {};
  Map<String, _RetailProduct> _customRetailProducts = const {};
  List<String> excluded = const [];
  List<String> favorites = const [];
  Map<String, String> kitchenProfile = const {};
  Map<String,dynamic> budgetHistory = {};
  Future<void> finishKitchenProfile(Map<String, String> answers) => _save((
    data,
  ) {
    data['kitchenProfile'] = answers;
    if(answers['amount']!=kitchenProfile['amount'] || answers['period']!=kitchenProfile['period'] || budgetHistory.isEmpty){
      data['budgetHistory']={...budgetHistory,_dayKey(DateTime.now()):{'amount':answers['amount'],'period':answers['period']}};
    }
    if ((answers['name'] ?? '').isNotEmpty)
      data['displayName'] = answers['name'];
    if (answers.containsKey('shops'))
      data['stores'] = _retailStores.keys
          .where((id) => _picks(answers, 'shops').contains(_retailStores[id]))
          .toList();
  });
  Map<String, dynamic> profiles = {};
  bool allowsForProfile(Recipe recipe, [String id = 'self']) {
    final p = profiles[id];
    if (p == null) return true;
    return _kitchenAllows({
      'allergy': (p['allergies'] ?? []).join(' · '),
      'otherAllergy': p['other'] ?? '',
      'dislike': p['dislike'] ?? '',
    }, recipe);
  }

  bool get counting => profiles['self']?['count'] != false;
  int? target;
  bool ready = false;
  bool readFailed = false;
  ProfilePreferences? _preferences;
  int opening = 0;
  String portrait = '', household = '';
  String guestId='', householdId='';
  List<String> members = [];
  Future<void> setPortrait(String v) => _save((d) => d['portrait'] = v);
  Future<void> setHousehold(String v) => _save((d) => d['household'] = v);
  Future<void> changeMember(String v, {bool remove = false}) => _save((d) {
    final list = (d['members'] as List<String>)
        .where((n) => _normalize(n) != _normalize(v))
        .toList();
    if (!remove) list.add(v);
    d['members'] = list;
  });
  String displayName = ProfilePreferences.initialName;
  Future<void> rename(String value) =>
      _save((data) => data['displayName'] = value);
  List<String> stores = [];
  String area = '';
  int? baseEnergy;
  bool allowLoss = false;
  String habit = "";
  EatingPlan eatingPlan = EatingPlan.balanced;
  Map<String, FoodNutrition> _labels = {};
  Map<String, FoodNutrition> _references = {};
  Timer? _dayTimer;
  bool _disposed = false;
  bool _loading = false;

  void refreshDay() {
    if (_disposed) return;
    _dayTimer?.cancel();
    final now = DateTime.now();
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    _dayTimer = Timer(tomorrow.difference(now), refreshDay);
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _dayTimer?.cancel();
    super.dispose();
  }

  Future<void> _pending = Future.value();

  Future<void> load() async {
    if (_loading) return;
    _loading = true;
    try {
      final preferences = await ProfilePreferences.getInstance();
      guestId=preferences.getString('sobremesa.guest.id')??createLocalUuid();
      if(preferences.getString('sobremesa.guest.id')==null)await preferences.setString('sobremesa.guest.id',guestId);
      opening = preferences.getInt('sobremesa.openings.v1') ?? 0;
      try {
        final bytes = await rootBundle.load('assets/ciqual-nutrition.json');
        final value = utf8.decode(
          bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
        );
        _references = (jsonDecode(value) as Map<String, dynamic>).map(
          (name, data) => MapEntry(name, FoodNutrition.fromJson(data as List)),
        );
      } catch (_) {
        /* Labels entered by the user are still available. */
      }
      try {
        await preferences.setInt('sobremesa.openings.v1', opening + 1);
      } catch (_) {
        /* The greeting still works without storage. */
      }
      final raw = preferences.getString(_key);
      if (raw != null) {
        final json = jsonDecode(raw) as Map<String, dynamic>;
        profiles = Map<String, dynamic>.from(json['profiles'] ?? {});
        final savedRecipes = (json['recipes'] as List)
            .cast<Map<String, dynamic>>()
            .map(Recipe.fromJson)
            .toList();
        final savedEntries = (json['entries'] as List)
            .cast<Map<String, dynamic>>()
            .map(Intake.fromJson)
            .toList();
        final savedExcluded = (json['excluded'] as List).cast<String>();
        budgetHistory = Map<String,dynamic>.from(json['budgetHistory']??{});
        kitchenProfile = (json['kitchenProfile'] as Map? ?? {})
            .cast<String, String>();
        favorites = (json['favorites'] as List? ?? const []).cast<String>();
        final savedPrices = (json['prices'] as List? ?? const [])
            .cast<Map<String, dynamic>>()
            .map(StorePrice.fromJson)
            .toList();
        final savedBasket =
            (json['retailBasket'] as Map<String, dynamic>? ?? {}).map(
              (id, value) => MapEntry(id, (value as num).toDouble()),
            );
        final savedTarget = json['target'] as int?;
        portrait = json['portrait'] as String? ?? '';
        household = json['household'] as String? ?? '';
        householdId=json['householdId'] as String? ?? '';
        if(household.isNotEmpty&&householdId.isEmpty){
          householdId=createLocalUuid();
          json['householdId']=householdId;
          await preferences.setString(_key,jsonEncode(json));
        }
        members = (json['members'] as List? ?? []).cast<String>();
        displayName = json['displayName'] as String? ?? ProfilePreferences.initialName;
        stores = (json['stores'] as List? ?? []).cast<String>();
        area = json['area'] as String? ?? '';
        baseEnergy = json['baseEnergy'] as int?;
        allowLoss = json['allowLoss'] == true;
        habit = json["habit"] as String? ?? "";
        eatingPlan =
            EatingPlan.values
                .where((plan) => plan.name == json['eatingPlan'])
                .firstOrNull ??
            EatingPlan.balanced;
        _labels = (json['nutritionLabels'] as Map<String, dynamic>? ?? {}).map(
          (key, value) => MapEntry(key, FoodNutrition.fromJson(value as List)),
        );
        final offers = (json['retailOffers'] as Map<String, dynamic>? ?? {})
            .map(
              (key, value) => MapEntry(
                key,
                RetailOffer.fromJson(value as Map<String, dynamic>),
              ),
            );
        final custom =
            (json['customRetailProducts'] as Map<String, dynamic>? ?? {}).map(
              (key, value) => MapEntry(
                key,
                _RetailProduct.fromJson(value as Map<String, dynamic>),
              ),
            );
        _customRetailProducts = custom;
        retailOffers = offers;
        retailBasket = savedBasket;
        prices = savedPrices;
        recipes = [
          for (final r in savedRecipes)
            if (r.id == 'macarrones-fit' &&
                r.steps ==
                    'Cuece los macarrones al dente y reserva un vaso del agua. Dora el pavo con aceite, separándolo hasta que esté cocido. Añade ajo picado, tomate y orégano y cocina cinco minutos. Incorpora la pasta y un chorrito del agua. Remueve y sirve con parmesano.')
              Recipe(
                id: r.id,
                name: r.name,
                servings: r.servings,
                kind: r.kind,
                ingredients: r.ingredients,
                steps: _moreRecipes.firstWhere((item) => item.id == r.id).steps,
                minutes: r.minutes,
                difficulty: r.difficulty,
                tags: {...r.tags, 'Pérdida de peso'}.toList(),
              )
            else
              r,
          for (final r in _moreRecipes)
            if (!savedRecipes.any((existing) => existing.id == r.id)) r,
        ];
        entries = savedEntries;
        excluded = savedExcluded;
        target = counting ? savedTarget : null;
      }
      _preferences = preferences;
      readFailed = false;
    } catch (_) {
      readFailed = true;
    }
    ready = true;
    _loading = false;
    refreshDay();
  }

  /// Recovers the previous successful journal revision after a failed load.
  Future<bool> restorePreviousJournal() async {
    if(!readFailed)return false;
    final prefs=await ProfilePreferences.getInstance();
    final copy=prefs.getString('sobremesa.backup.journal');
    if(copy==null||!await prefs.setString(_key,copy))return false;
    await load();
    return !readFailed;
  }

  Recipe? findRecipe(String id) {
    for (final recipe in recipes) {
      if (recipe.id == id) return recipe;
    }
    return null;
  }

  Iterable<Intake> entriesOn(DateTime day) => entries.where(
    (entry) => entry.person.isEmpty && entry.day == _dayKey(day),
  );

  double consumedOn(DateTime day) =>
      entriesOn(day).fold(0.0, (total, entry) => total + entry.kcal);

  bool hasLoggedPlan(String id) => entries.any((entry) => entry.planId == id);

  Future<void> _save(void Function(Map<String, Object?>) update) {
    final write = _pending.then((_) async {
      final preferences = _preferences;
      if (preferences == null) throw StateError('Almacenamiento no disponible');
      final data = <String, Object?>{
        'profiles': profiles,
        'recipes': recipes,
        'entries': entries,
        'prices': prices,
        'retailBasket': retailBasket,
        'retailOffers': retailOffers,
        'customRetailProducts': _customRetailProducts,
        'excluded': excluded,
        'favorites': favorites,
        'kitchenProfile': kitchenProfile,
        'budgetHistory':budgetHistory,
        'target': target,
        'eatingPlan': eatingPlan.name,
        'habit': habit,
        'stores': stores,
        'area': area,
        'baseEnergy': baseEnergy,
        'allowLoss': allowLoss,
        'displayName': displayName,
        'members': members,
        'household': household,
        'householdId':householdId,
        'portrait': portrait,
        'nutritionLabels': _labels,
      };
      update(data);
      if(data['household']==''){data['householdId']='';}else if(data['householdId']==''){data['householdId']=createLocalUuid();}
      final nextProfiles = data['profiles'] as Map<String, dynamic>;
      if (nextProfiles['self']?['count'] == false) {
        data['target'] = null;
        data['baseEnergy'] = null;
        data['allowLoss'] = false;
        data['eatingPlan'] = EatingPlan.balanced.name;
      }
      final previous=preferences.getString(_key);
      final saved = await preferences.setString(_key, jsonEncode(data));
      if (!saved) throw StateError('No se guardaron los datos');
      if(previous!=null){
        try{await preferences.setString('sobremesa.backup.journal',previous);}catch(_){/* Primary write already succeeded. */}
      }
      profiles = nextProfiles;
      recipes = data['recipes'] as List<Recipe>;
      entries = data['entries'] as List<Intake>;
      prices = data['prices'] as List<StorePrice>;
      retailBasket = data['retailBasket'] as Map<String, double>;
      retailOffers = data['retailOffers'] as Map<String, RetailOffer>;
      _customRetailProducts =
          data['customRetailProducts'] as Map<String, _RetailProduct>;
      excluded = data['excluded'] as List<String>;
      kitchenProfile = data['kitchenProfile'] as Map<String, String>;
      budgetHistory = data['budgetHistory'] as Map<String,dynamic>;
      favorites = data['favorites'] as List<String>;
      target = data['target'] as int?;
      portrait = data['portrait'] as String;
      household = data['household'] as String;
      householdId=data['householdId'] as String;
      members = data['members'] as List<String>;
      displayName = data["displayName"] as String;
      stores = data['stores'] as List<String>;
      area = data['area'] as String;
      baseEnergy = data['baseEnergy'] as int?;
      allowLoss = data['allowLoss'] as bool;
      habit = data["habit"] as String;
      eatingPlan = EatingPlan.values.byName(data['eatingPlan'] as String);
      _labels = data['nutritionLabels'] as Map<String, FoodNutrition>;
      if (!_disposed) notifyListeners();
    });
    _pending = write.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return write;
  }

  Future<void> saveRecipe(Recipe recipe) => _save((data) {
    data['recipes'] = [
      for (final existing in recipes)
        if (existing.id == recipe.id) recipe else existing,
      if (findRecipe(recipe.id) == null) recipe,
    ];
  });

  Future<void> toggleFavorite(String id) => _save((data) {
    data['favorites'] = favorites.contains(id)
        ? favorites.where((item) => item != id).toList()
        : [...favorites, id];
  });

  Future<void> _addRetailProduct(
    _RetailProduct product, {
    RetailOffer? offer,
    String? store,
    double? quantity,
  }) => _save((data) {
    if (offer != null && store != null) {
      final key = '$store/${product.id}';
      final saved = retailOffers[key];
      if (saved == null || saved.date.compareTo(offer.date) < 0) {
        data['retailOffers'] = {...retailOffers, key: offer};
      }
    }
    data['customRetailProducts'] = {
      ..._customRetailProducts,
      product.id: product,
    };
    data['retailBasket'] = {
      ...retailBasket,
      product.id: quantity ?? (retailBasket[product.id] ?? 0) + 1.0,
    };
  });

  Future<void> setRetailOffer(String key, RetailOffer? offer) => _save((data) {
    data['retailOffers'] = {
      for (final entry in retailOffers.entries)
        if (entry.key != key) entry.key: entry.value,
      key: ?offer,
    };
  });

  Future<void> setRetailQuantity(String id, double? quantity) => _save((data) {
    data['retailBasket'] = {
      for (final item in retailBasket.entries)
        if (item.key != id) item.key: item.value,
      id: ?quantity,
    };
  });

  Future<void> setPrice(StorePrice price) => _save((data) {
    data['prices'] = [
      for (final existing in prices)
        if (_normalize(existing.store) != _normalize(price.store) ||
            existing.ingredient != price.ingredient)
          existing,
      price,
    ];
  });

  Future<void> removePrice(StorePrice price) => _save((data) {
    data['prices'] = prices.where((item) => item != price).toList();
  });

  String _labelKey(String name, bool liquid) =>
      '${_normalize(name)}/${liquid ? 'ml' : 'g'}';
  bool hasNutritionLabel(String name, {required bool liquid}) =>
      _labels.containsKey(_labelKey(name, liquid));
  FoodNutrition? nutritionFor(String name, {required bool liquid}) =>
      _labels[_labelKey(name, liquid)] ??
      (liquid ? null : _references[_normalize(name)]);

  Future<void> setNutritionLabel(
    String name,
    FoodNutrition food, {
    required bool liquid,
  }) => _save(
    (data) =>
        data['nutritionLabels'] = {..._labels, _labelKey(name, liquid): food},
  );

  Future<void> applyGoal(
    EatingPlan plan,
    int? calories, {
    String? firstStep,
    List<String>? selectedStores,
    String? zone,
    int? base,
    bool? loss,
  }) => _save((data) {
    data['eatingPlan'] = plan.name;
    data['target'] = calories;
    if (base != null) data['baseEnergy'] = base;
    if (loss != null) data['allowLoss'] = loss;
    if (selectedStores != null) data['stores'] = selectedStores;
    if (zone != null) data['area'] = zone;
    if (firstStep != null) data['habit'] = firstStep;
  });

  Future<void> setEatingPlan(EatingPlan plan) => _save((data) {
    data['eatingPlan'] = plan.name;
    if (baseEnergy != null) {
      data['target'] = _planCalories(baseEnergy!, plan, allowLoss);
    }
  });

  Future<void> setTarget(int value) => _save((data) => data['target'] = value);
  Future<void> setExcluded(List<String> values) =>
      _save((data) => data['excluded'] = values);

  Future<void> addIntake(Intake entry) => _save((data) {
    final planId = entry.planId;
    if (planId == null || !hasLoggedPlan(planId)) {
      data['entries'] = [
        ...entries,
        (entry.person.isEmpty
                ? counting
                : profiles[entry.person]?['count'] == true)
            ? entry
            : Intake(
                entry.name,
                0,
                entry.day,
                planId: entry.planId,
                person: entry.person,
              ),
      ];
    }
  });

  Future<void> removeIntake(Intake entry) => _save(
    (data) => data['entries'] = entries.where((item) => item != entry).toList(),
  );
}
