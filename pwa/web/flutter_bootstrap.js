// Template: `flutter build web` fills in the two {{…}} lines.
{{flutter_js}}
{{flutter_build_config}}

_flutter.loader.load({
  // No serviceWorkerSettings: Flutter's own service worker is not used. Our
  // sw.js (registered in index.html) keeps the offline copy instead.
  config: {
    // A character missing from the bundled fonts (an emoji, Arabic letters)
    // would make Flutter download a Noto font from fonts.gstatic.com. Point it
    // at our own site instead, so the child's device never contacts Google.
    // (For Arabic names, bundle a Noto Sans Arabic font under this folder.)
    fontFallbackBaseUrl: 'assets/fonts/fallback/',
  },
});
