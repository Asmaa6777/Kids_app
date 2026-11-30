import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The web build serves the Firebase JS SDK itself (web/firebasejs + an import
/// map in web/index.html). If firebase_core is upgraded and expects another SDK
/// version, the import map would silently point at nothing. This test catches it.
/// Fix: run tool/update_firebase_js.sh.
void main() {
  test('self-hosted Firebase JS SDK matches what firebase_core_web expects', () {
    final config = jsonDecode(File('.dart_tool/package_config.json').readAsStringSync()) as Map<String, dynamic>;
    final pkg = (config['packages'] as List).cast<Map<String, dynamic>>().firstWhere(
      (p) => p['name'] == 'firebase_core_web',
    );
    final root = Uri.parse(pkg['rootUri'] as String);
    final dir = root.isAbsolute ? root.toFilePath() : File('.dart_tool/${root.path}').absolute.path;
    final expected = RegExp(r"supportedFirebaseJsSdkVersion = '([^']+)'")
        .firstMatch(File('$dir/lib/src/firebase_sdk_version.dart').readAsStringSync())!
        .group(1);

    expect(File('web/firebasejs/VERSION').readAsStringSync().trim(), expected);
    final html = File('web/index.html').readAsStringSync();
    for (final f in ['app', 'auth', 'firestore-pipelines', 'storage', 'functions', 'messaging']) {
      expect(html, contains('https://www.gstatic.com/firebasejs/$expected/firebase-$f.js'));
      expect(File('web/firebasejs/firebase-$f.js').existsSync(), isTrue, reason: 'firebase-$f.js missing');
    }
  });
}
