import 'package:shared_preferences/shared_preferences.dart';

class ProfilePreferences {
  ProfilePreferences._(this._storage, this.scope);
  final SharedPreferences _storage;
  final String scope;
  static String? userId;
  static String initialName = 'Álex';

  static Future<ProfilePreferences> getInstance() async {
    final id = userId;
    return ProfilePreferences._(
      await SharedPreferences.getInstance(),
      id == null ? '' : 'profile.$id.',
    );
  }

  Set<String> getKeys() => _storage
      .getKeys()
      .where((k) => k.startsWith(scope))
      .map((k) => k.substring(scope.length))
      .toSet();
  Object? get(String k) => _storage.get(scope + k);
  String? getString(String k) => _storage.getString(scope + k);
  List<String>? getStringList(String k) => _storage.getStringList(scope + k);
  bool? getBool(String k) => _storage.getBool(scope + k);
  int? getInt(String k) => _storage.getInt(scope + k);
  double? getDouble(String k) => _storage.getDouble(scope + k);
  Future<bool> setString(String k, String v) =>
      _storage.setString(scope + k, v);
  Future<bool> setStringList(String k, List<String> v) =>
      _storage.setStringList(scope + k, v);
  Future<bool> setBool(String k, bool v) => _storage.setBool(scope + k, v);
  Future<bool> setInt(String k, int v) => _storage.setInt(scope + k, v);
  Future<bool> setDouble(String k, double v) =>
      _storage.setDouble(scope + k, v);
  Future<bool> remove(String k) => _storage.remove(scope + k);
}
