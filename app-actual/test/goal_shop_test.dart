import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sobremesa/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('recalculates from maintenance and keeps the shopping area', () async {
    SharedPreferences.setMockInitialValues({});
    final journal = FoodJournal();
    await journal.load();
    await journal.applyGoal(
      EatingPlan.balanced,
      2400,
      base: 2400,
      loss: true,
      selectedStores: ['consum', 'gadis'],
      zone: 'Vigo',
    );
    for (final e in {
      EatingPlan.fastBulk: 2640,
      EatingPlan.definition: 2280,
      EatingPlan.fatLoss: 2160,
      EatingPlan.slowBulk: 2520,
      EatingPlan.balanced: 2400,
    }.entries) {
      await journal.setEatingPlan(e.key);
      expect(journal.target, e.value);
    }
    final reopened = FoodJournal();
    await reopened.load();
    expect(reopened.area, 'Vigo');
    expect(reopened.stores, ['consum', 'gadis']);
    journal.dispose();
    reopened.dispose();
  });
}
