part of 'main.dart';

List<Recipe> _weeklyChoices(FoodJournal journal, Map<String,String> profile) => journal.recipes.where((r) =>
      (r.kind == MealKind.comida || r.kind == MealKind.cena) && journal.allowsForProfile(r) && _fitsKitchenMenu(profile,r) &&
      !r.ingredients.any((i) => journal.excluded.any((e) => _matchesName(i.name, e)))).toList();

List<String> _proposeWeek(FoodJournal journal, Map<String,String> profile) {
    final all = _weeklyChoices(journal,profile);
    if (all.isEmpty) return [];
    final target = journal.target ?? switch (journal.eatingPlan) {
      EatingPlan.fastBulk => 2600, EatingPlan.slowBulk => 2300,
      EatingPlan.definition || EatingPlan.fatLoss => 1800,
      EatingPlan.balanced => 2000,
    };
    final result = <String>[];
    for (var day = 0; day < 5; day++) {
      for (final kind in [MealKind.comida, MealKind.cena]) {
        final matches = all.where((r) => r.kind == kind && r.id != 'pasta-limon').toList();
        final pool = matches.isEmpty ? [...all] : matches;
        final calories = target * (kind == MealKind.comida ? .35 : .25);
        pool.sort((a, b) {
          final aUsed = result.where((id) => id == a.id).length;
          final bUsed = result.where((id) => id == b.id).length;
          final repeats = aUsed.compareTo(bUsed);
          if (repeats != 0) return repeats;
          final preference = _mealPreference(profile,b).compareTo(_mealPreference(profile,a));
          if (preference != 0) return preference;
          if(!journal.counting) return a.name.compareTo(b.name);
          return (a.kcalPerServing - calories).abs().compareTo((b.kcalPerServing - calories).abs());
        });
        result.add(pool.first.id);
      }
    }
    return result;
  }

