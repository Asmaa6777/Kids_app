import 'package:audioplayers/audioplayers.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:cross_file/cross_file.dart';
import 'package:family_call/backend/family_backend.dart';
import 'package:family_call/backend/firebase_config.dart';
import 'package:family_call/backend/firebase_family_backend.dart';
import 'package:family_call/services/app_services.dart';
import 'package:family_call/services/call_service.dart';
import 'package:family_call/services/kiosk.dart';
import 'package:family_call/services/photos.dart';
import 'package:family_call/services/push.dart';
import 'package:family_call/services/speaker.dart';
import 'package:family_call/services/voice.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:record/record.dart';

// Fullscreen exists only in a browser; tests on the Dart VM get an empty stand-in.
import 'fullscreen_stub.dart' if (dart.library.js_interop) 'fullscreen_web.dart';

/// The PWA's device features.
///
/// The app (in app/) talks to device features only through interfaces
/// (Speaker, Kiosk, VoiceRecorder, …) bundled in [AppServices]. The Android app
/// fills them with phone implementations; this file fills them with browser
/// ones. So the PWA runs the same screens without any change to app/.
///
///   * Text-to-speech: the app's [TtsSpeaker] already works in browsers (speechSynthesis).
///   * Calls: the app's [defaultCallService] already works in browsers (LiveKit has a web SDK).
///   * Pinning, recording, playback, uploads: browser versions below.
///   * Push: none yet (web push needs its own service worker; a later iteration).
AppServices webServices({FamilyBackend? backend}) => AppServices(
  speaker: TtsSpeaker(),
  kiosk: WebKiosk(),
  recorder: WebVoiceRecorder(),
  player: WebVoicePlayer(),
  calls: defaultCallService(backend: backend),
  push: NoPushService(),
  photos: DevicePhotoPicker(), // image_picker opens the browser's file chooser
);

/// The app's Firebase backend, with a browser uploader.
/// (`FirebaseFamilyBackend.live()` uploads with `putFile`, which only exists on phones.)
FirebaseFamilyBackend webBackend() => FirebaseFamilyBackend(
  db: FirebaseFirestore.instance,
  auth: FirebaseAuth.instance,
  functions: WebCallables(FirebaseFunctions.instanceFor(region: FirebaseConfig.functionsRegion)),
  uploader: WebUploader(FirebaseStorage.instance),
);

/// A website can't pin a phone: no web API allows it (it would let any site
/// take over a phone). The closest thing is fullscreen, which hides the status
/// bar and navigation. The browser only allows it right after a tap, and
/// "Give to …" is a tap. The parent turns on screen pinning (Android) or
/// Guided Access (iPhone) for real protection.
class WebKiosk implements Kiosk {
  @override
  Future<void> lock() => enterFullscreen();

  @override
  Future<void> unlock() => exitFullscreen();
}

/// Records with the browser's MediaRecorder (through the same `record` package
/// the app uses). There is no file in a browser: [stop] returns a `blob:` URL,
/// the recording held in the page's memory. The chat just stores that string.
class WebVoiceRecorder implements VoiceRecorder {
  final _recorder = AudioRecorder();

  /// The upload is labelled `audio/mp4` by the app, so AAC first (Safari, and
  /// recent Chrome). Opus is the fallback for browsers that can't record AAC.
  static const preferred = [AudioEncoder.aacLc, AudioEncoder.opus, AudioEncoder.wav];

  @override
  Future<bool> start() async {
    try {
      if (!await _recorder.hasPermission()) return false; // the browser asks the first time
      var encoder = AudioEncoder.wav;
      for (final e in preferred) {
        if (await _recorder.isEncoderSupported(e)) {
          encoder = e;
          break;
        }
      }
      await _recorder.start(RecordConfig(encoder: encoder), path: ''); // path is ignored in a browser
      return true;
    } on Object {
      return false;
    }
  }

  @override
  Future<String?> stop() async {
    try {
      return await _recorder.stop();
    } on Object {
      return null;
    }
  }
}

/// In a browser every voice note is a URL: a `blob:` recording made here, or an
/// `https:` file from the server.
class WebVoicePlayer implements VoicePlayer {
  final _player = AudioPlayer();

  @override
  Future<void> play(String url) async {
    try {
      await _player.stop();
      await _player.play(UrlSource(url));
    } on Object {
      // The demo's sample notes have no real file, and a blob: URL dies when
      // the page reloads. Stay quiet rather than crash.
    }
  }

  @override
  Future<void> stop() async {
    try {
      await _player.stop();
    } on Object {
      // ignore
    }
  }
}

/// Uploads a `blob:` recording: read its bytes, then `putData`.
class WebUploader implements FileUploader {
  WebUploader(this._storage);
  final FirebaseStorage _storage;

  @override
  Future<String> upload(String localPath, String remotePath, String contentType) async {
    final ref = _storage.ref(remotePath);
    final bytes = await XFile(localPath).readAsBytes(); // XFile can read blob: URLs
    await ref.putData(bytes, SettableMetadata(contentType: contentType));
    return ref.getDownloadURL();
  }
}

/// Calls the Cloud Functions (same behaviour as the app's private `_CloudCallables`).
class WebCallables implements Callables {
  WebCallables(this._fns);
  final FirebaseFunctions _fns;

  @override
  Future<Map<String, dynamic>> call(String name, Map<String, Object?> data) async {
    try {
      final r = await _fns.httpsCallable(name).call<Map<String, dynamic>>(data);
      return Map<String, dynamic>.from(r.data);
    } on FirebaseFunctionsException catch (e) {
      // The functions send friendly messages ("Sleepy time — …"); pass them on.
      throw BackendException(e.message ?? 'Something went wrong', code: e.code);
    }
  }
}
