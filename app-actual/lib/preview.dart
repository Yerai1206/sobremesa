import 'package:flutter/material.dart';

import 'calendar_export_stub.dart'
    if (dart.library.js_interop) 'calendar_export_web.dart';
import 'data/profile_preferences.dart';
import 'main.dart' show SobremesaApp;

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  ProfilePreferences.userId = 'vista-previa';
  ProfilePreferences.initialName = 'Hogar de ejemplo';
  chefDevice('profile', 'profile.vista-previa.');
  runApp(const SobremesaApp());
}
