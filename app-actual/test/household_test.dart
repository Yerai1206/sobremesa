import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sobremesa/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('household and portrait survive reopening and member removal', () async {
    SharedPreferences.setMockInitialValues({});
    final journal = FoodJournal();
    await journal.load();
    await journal.setHousehold('Nuestra casa');
    await journal.changeMember('Luna');
    await journal.changeMember('Mar');
    await journal.changeMember('Luna', remove: true);
    await journal.setPortrait('Zm90bw==');
    final reopened = FoodJournal();
    await reopened.load();
    expect(reopened.household, 'Nuestra casa');
    expect(reopened.members, ['Mar']);
    expect(reopened.portrait, 'Zm90bw==');
    journal.dispose();
    reopened.dispose();
  });
}
