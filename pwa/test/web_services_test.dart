import 'package:family_call/app/app.dart';
import 'package:family_call/data/family_repository.dart';
import 'package:family_call/data/family_store.dart';
import 'package:family_call/services/app_services.dart';
import 'package:family_call/services/call_service.dart';
import 'package:family_call/services/photos.dart';
import 'package:family_call/services/push.dart';
import 'package:family_call/services/speaker.dart';
import 'package:family_call/services/voice.dart';
import 'package:family_call_pwa/app_font.dart';
import 'package:family_call_pwa/web_services.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:record/record.dart';

/// These run on the Dart VM. The real browser build is checked by `flutter build web`.
void main() {
  test('the app\'s font files are bundled where the PWA looks for them', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    for (final asset in appFontAssets) {
      final data = await rootBundle.load(asset);
      expect(data.lengthInBytes, greaterThan(100000), reason: asset);
    }
    await loadAppFont(); // registers them as "Baloo2" without throwing
  });

  test('recording prefers AAC, because the app labels voice uploads audio/mp4', () {
    expect(WebVoiceRecorder.preferred.first, AudioEncoder.aacLc);
  });

  test('the web "kiosk" never throws, even where fullscreen is not available', () async {
    final kiosk = WebKiosk();
    await kiosk.lock();
    await kiosk.unlock();
  });

  testWidgets('the app runs with the PWA kiosk: "Give to Mia" starts child mode', (tester) async {
    tester.view.physicalSize = const Size(800, 1800);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    final repo = InMemoryFamilyRepository();
    final store = FamilyStore(repo, repo.state);
    await store.completeParentSetup(childName: 'Mia', pin: '1234');

    final services = AppServices(
      speaker: RecordingSpeaker(),
      kiosk: WebKiosk(), // the PWA's own implementation
      recorder: FakeVoiceRecorder(),
      player: FakeVoicePlayer(),
      calls: DemoCallService(),
      push: NoPushService(),
      photos: FakePhotoPicker(),
    );
    await tester.pumpWidget(FamilyCallApp(store: store, services: services));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('give-to-child')));
    await tester.pumpAndSettle();
    expect(store.childMode, isTrue);
    expect(find.byKey(const Key('tile-g')), findsOneWidget);
  });
}
