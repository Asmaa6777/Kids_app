// Template: `flutter build web` fills in the two {{…}} lines.
{{flutter_js}}
{{flutter_build_config}}

// Start the app without Flutter's own service worker: our sw.js (registered in
// index.html) keeps the offline copy instead.
_flutter.loader.load();
