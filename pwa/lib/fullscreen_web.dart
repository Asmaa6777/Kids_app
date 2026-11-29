import 'dart:js_interop';

import 'package:web/web.dart' as web;

/// The browser's Fullscreen API. iPhone Safari only allows fullscreen video, so
/// failures are ignored: the app works either way.
Future<void> enterFullscreen() async {
  try {
    if (web.document.fullscreenElement == null) {
      await web.document.documentElement?.requestFullscreen().toDart;
    }
  } on Object {
    // Not supported or refused.
  }
}

Future<void> exitFullscreen() async {
  try {
    if (web.document.fullscreenElement != null) await web.document.exitFullscreen().toDart;
  } on Object {
    // Already left fullscreen (e.g. the user swiped).
  }
}
