import 'package:family_call/app/app.dart';
import 'package:family_call/data/family_repository.dart';
import 'package:family_call/data/family_store.dart';
import 'package:family_call/services/app_services.dart';
import 'package:family_call/theme/app_theme.dart';
import 'package:family_call/theme/colors.dart';
import 'package:family_call/widgets/bubbly_button.dart';
import 'package:family_call/widgets/family_avatar.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

FamilyStore newStore() {
  final repo = InMemoryFamilyRepository();
  return FamilyStore(repo, repo.state);
}

void main() {
  testWidgets('app starts on the welcome screen', (tester) async {
    await tester.pumpWidget(FamilyCallApp(store: newStore(), services: AppServices.fake()));
    expect(find.text('Family Call'), findsOneWidget);
    expect(find.text('Set up for my child'), findsOneWidget);
    expect(find.text('Join my family'), findsOneWidget);
  });

  testWidgets('tapping "Set up for my child" navigates to /setup', (tester) async {
    await tester.pumpWidget(FamilyCallApp(store: newStore(), services: AppServices.fake()));
    await tester.tap(find.byKey(const Key('choose-parent')));
    await tester.pumpAndSettle();
    expect(find.text("What's your child's name?"), findsOneWidget);
  });

  testWidgets('home shows one tile per family member', (tester) async {
    await tester.pumpWidget(FamilyCallApp(store: newStore(), initialLocation: '/home', services: AppServices.fake()));
    expect(find.text('Grandma'), findsOneWidget);
    expect(find.byKey(const Key('unread-dot')), findsWidgets); // Grandma has an unread message
    // The grid builds lazily, so scroll to reach the last (6th) contact.
    await tester.scrollUntilVisible(find.text('Aunt Hala'), 200);
    expect(find.text('Aunt Hala'), findsOneWidget);
  });

  testWidgets('BubblyButton calls onPressed, and ignores taps when disabled', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Column(
          children: [
            BubblyButton(key: const Key('on'), onPressed: () => taps++, child: const Text('on')),
            const BubblyButton(key: Key('off'), onPressed: null, child: Text('off')),
          ],
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('on')));
    await tester.tap(find.byKey(const Key('off')));
    expect(taps, 1);
  });

  testWidgets('avatar shows the unread dot only when unread', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Row(
          children: [
            FamilyAvatar(ring: Colors.red, unread: true),
            FamilyAvatar(ring: Colors.red),
          ],
        ),
      ),
    );
    expect(find.byKey(const Key('unread-dot')), findsOneWidget);
  });

  test('every text style is Baloo 2 in ink, including the five we resize', () {
    final t = buildAppTheme().textTheme;
    final styles = {
      'displaySmall': t.displaySmall,
      'headlineMedium': t.headlineMedium,
      'titleLarge': t.titleLarge,
      'bodyLarge': t.bodyLarge,
      'bodyMedium': t.bodyMedium, // the default for plain Text widgets
      'labelLarge': t.labelLarge,
    };
    for (final MapEntry(:key, :value) in styles.entries) {
      expect(value?.fontFamily, 'Baloo2', reason: key);
      expect(value?.color, AppColors.ink, reason: key);
    }
    expect(t.displaySmall!.fontSize, 42); // our sizes are kept too
    expect(t.bodyMedium!.fontWeight, FontWeight.w600);
  });
}
