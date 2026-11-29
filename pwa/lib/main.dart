import 'package:family_call/app/app.dart';
import 'package:family_call/backend/firebase_config.dart';
import 'package:family_call/backend/firebase_family_backend.dart';
import 'package:family_call/data/family_repository.dart';
import 'package:family_call/data/family_store.dart';
import 'package:material_ui/material_ui.dart';

import 'app_font.dart';
import 'web_services.dart';

/// The PWA's entry point. The same steps as app/lib/main.dart, with browser
/// device features ([webServices]) and the browser uploader ([webBackend]).
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await loadAppFont(); // the app's rounded font, from the app's own bundled files

  // Firebase only when the build passes its settings (--dart-define-from-file);
  // otherwise the offline demo, exactly like the Android app. Saved data lives
  // in the browser's localStorage (SharedPreferences does that on the web).
  FirebaseFamilyBackend? backend;
  if (FirebaseConfig.enabled) {
    await FirebaseConfig.initialize();
    backend = webBackend();
  }

  final store = await FamilyStore.open(LocalFamilyRepository(), backend: backend);
  runApp(FamilyCallApp(store: store, services: webServices(backend: backend)));
}
