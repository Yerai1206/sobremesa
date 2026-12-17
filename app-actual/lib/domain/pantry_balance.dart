part of '../main.dart';

/// Snapshot of weighed stock. Build once when comparing several recipes.
class PantryBalance {
  PantryBalance(Iterable<PantryItem> items) {
    for (final item in items) {
      if ((item.daysLeft ?? 0) < 0) continue;
      final key = _normalize(item.name);
      if ((item.daysToReview ?? 99) <= 3) urgent.add(key);
      final scale = switch (item.unit.toLowerCase()) {
        'kg' => 1000,
        'g' => 1,
        _ => 0,
      };
      final amount = item.amount;
      if (amount != null && amount.isFinite && amount > 0 && scale > 0) {
        grams[key] = (grams[key] ?? 0) + amount * scale;
      }
    }
  }
  final grams = <String, double>{};
  final urgent = <String>{};
  Map<String, double> missing(Recipe recipe, int people) {
    final needed = <String, double>{};
    for (final i in recipe.ingredients) {
      final key = _normalize(i.name);
      needed[key] =
          (needed[key] ?? -(grams[key] ?? 0)) +
          i.grams * people / recipe.servings;
    }
    return needed..removeWhere((_, v) => v <= 0.00001);
  }

  double? purchaseCost(Recipe r, int people, Map<String, double> centsPerGram) {
    double cents = 0;
    for (final line in missing(r, people).entries) {
      final rate = centsPerGram[line.key];
      if (rate == null) return null;
      cents += rate * line.value;
    }
    return cents / 100;
  }
}

bool enoughStock(Recipe r, List<PantryItem> stock, int people) =>
    r.ingredients.isNotEmpty && PantryBalance(stock).missing(r, people).isEmpty;
