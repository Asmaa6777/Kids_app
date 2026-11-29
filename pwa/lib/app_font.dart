import 'package:flutter/services.dart';

/// The app's font files, bundled by app/ (a library package for the PWA).
/// Assets from a package are stored under `packages/<package name>/`.
const appFontAssets = [
  'packages/family_call/assets/fonts/Baloo2-600.ttf',
  'packages/family_call/assets/fonts/Baloo2-700.ttf',
  'packages/family_call/assets/fonts/Baloo2-800.ttf',
];

/// Makes the font name "Baloo2" (what the app's theme asks for) work in the PWA.
///
/// Why this is needed: when app/ is used as a library, Flutter registers its
/// fonts as "packages/family_call/Baloo2", so plain "Baloo2" would not be found
/// and the browser would fall back to another font. FontLoader registers the
/// same, already-bundled files under the plain name. Each file knows its own
/// weight (600, 700, 800), so bold text still picks the right one.
Future<void> loadAppFont() async {
  final loader = FontLoader('Baloo2');
  for (final asset in appFontAssets) {
    loader.addFont(rootBundle.load(asset));
  }
  await loader.load();
}
