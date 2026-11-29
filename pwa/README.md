# Family Call — PWA

The real app from `../app`, running in a browser and installable to the home screen.

**Nothing in `app/` is changed for the PWA.** This project uses `app/` as a library
(`family_call: path: ../app` in `pubspec.yaml`) and only adds what a browser needs:

| File | What it does |
|---|---|
| `lib/main.dart` | Same start-up as `app/lib/main.dart`, with browser device features |
| `lib/web_services.dart` | Browser versions of the app's device interfaces: `WebKiosk` (fullscreen; a website can't pin a phone), `WebVoiceRecorder` / `WebVoicePlayer` (recordings are `blob:` URLs), `WebUploader` (`putData` instead of `putFile`), `WebCallables` |
| `lib/app_font.dart` | Registers the app's bundled Baloo 2 files under the name the theme uses |
| `web/manifest.json` | Installable: name, icons, `standalone`, portrait |
| `web/sw.js` | Our service worker (network first, so the app also opens offline). Only our own files are cached, never Firebase or LiveKit traffic |
| `web/flutter_bootstrap.js` | Starts the app; no Flutter service worker; font fallback stays on our site |

Text-to-speech and LiveKit calls work in browsers as they are. Web push is not done yet.

## Commands

```bash
cd pwa
flutter pub get
flutter analyze
flutter test
flutter build web --release --base-href /Kids_app/app/ --no-web-resources-cdn --no-wasm-dry-run
```

`--no-web-resources-cdn` bundles Flutter's rendering engine, so the child's device never downloads it from Google.
On Windows Git Bash, put `MSYS_NO_PATHCONV=1` in front of the build command, or Git Bash rewrites `/Kids_app/app/` into a Windows path.

To try it locally: `python -m http.server 8000 -d build/web`, then open `http://localhost:8000` after building with
`--base-href /` (camera and microphone need `localhost` or HTTPS).

Published by `.github/workflows/deploy.yml` at `https://<user>.github.io/<repo>/app/`, next to the old HTML prototype at the root.

## Limits of a website (honest list)

- It can't pin the phone. Before handing it over, turn on screen pinning (Android) or Guided Access (iPhone).
  The app's own text still says "the app pins itself" because the screens come unchanged from `app/`.
- No ringing while the PWA is closed until web push is added.
- A voice note recorded offline is a `blob:` URL and is lost when the page reloads (online, it's uploaded right away).
