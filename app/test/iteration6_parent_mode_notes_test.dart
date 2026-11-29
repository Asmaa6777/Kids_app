import 'dart:convert';

import 'package:family_call/backend/firebase_family_backend.dart';
import 'package:family_call/data/models.dart';
import 'package:family_call/logic/permissions.dart';
import 'package:family_call/theme/colors.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'firebase_backend_test.dart' show FakeCallables, FakeUploader;
import 'helpers.dart';

/// Uncle Omar's phone (a relative), with [caps] turned on by the parent.
FamilyState omarsPhone({Set<Capability> caps = const {}}) {
  final demo = FamilyState.demo();
  return demo.copyWith(
    isSetUp: true,
    role: Role.family,
    childName: 'Mia',
    myContactId: 'u',
    me: const Contact(id: 'me', name: 'Uncle Omar', color: FamilyColor.blue),
    contacts: [for (final c in demo.contacts) c.id == 'u' ? c.copyWith(caps: caps) : c],
  );
}

void main() {
  group('parent mode and child mode (the child uses the parent\'s phone)', () {
    testWidgets('the parent\'s phone opens on the parent screen; "Give to Mia" pins it and shows her home', (
      tester,
    ) async {
      final h = Harness(setUpChild(childMode: false));
      await h.pump(tester);
      expect(find.text('Give to Mia'), findsOneWidget);
      expect(find.byKey(const Key('tile-g')), findsNothing);

      await tester.tap(find.byKey(const Key('give-to-child')));
      await tester.pumpAndSettle();
      expect(h.store.childMode, isTrue);
      expect(h.kiosk.locked, isTrue);
      expect(find.byKey(const Key('tile-g')), findsOneWidget);
    });

    // One test per path: each needs a fresh app (and so a fresh router).
    for (final path in ['/parent', '/parent-home', '/notes']) {
      testWidgets('in child mode, $path is out of reach', (tester) async {
        final h = Harness(setUpChild()); // Mia has the phone
        await h.pump(tester, at: path);
        expect(find.byKey(const Key('tile-g')), findsOneWidget);
        expect(find.text("Mia's settings"), findsNothing);
        expect(find.byKey(const Key('give-to-child')), findsNothing);
        expect(find.byKey(const Key('note-text')), findsNothing);
      });
    }

    test('child mode is saved, so restarting the app does not unlock the phone', () {
      final saved = jsonDecode(jsonEncode(setUpChild().toJson())) as Map<String, Object?>;
      expect(FamilyState.fromJson(saved).childMode, isTrue);
    });

    testWidgets('answering a call for Mia on the parent\'s phone hands it to her', (tester) async {
      final h = Harness(setUpChild(childMode: false));
      await h.pump(tester, at: '/incoming/g');
      await tester.tap(find.byKey(const Key('accept')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(h.store.childMode, isTrue);
      expect(h.kiosk.locked, isTrue);
      expect(find.byKey(const Key('hangup')), findsOneWidget);
      await tester.tap(find.byKey(const Key('hangup')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('tile-g')), findsOneWidget); // back on her home, not the parent screen
    });
  });

  group('what a relative may do', () {
    const grandma = Contact(id: 'g', name: 'Grandma', color: FamilyColor.coral);

    test('the parent can do everything; a relative only what the parent turned on', () {
      expect(PermissionPolicy.can(isOwner: true, me: null, cap: Capability.parentNotes), isTrue);
      expect(PermissionPolicy.can(isOwner: false, me: grandma, cap: Capability.parentNotes), isFalse);
      expect(PermissionPolicy.can(isOwner: false, me: null, cap: Capability.parentNotes), isFalse);

      final dad = grandma.copyWith(caps: MemberPreset.coParent.caps);
      expect(PermissionPolicy.can(isOwner: false, me: dad, cap: Capability.parentNotes), isTrue);
      expect(PermissionPolicy.canApprove(isOwner: false, me: dad), isTrue);
      expect(PermissionPolicy.canApprove(isOwner: false, me: grandma), isFalse);
    });

    test('approval: the parent and trusted relatives skip it', () {
      expect(PermissionPolicy.needsApproval(isOwner: true, me: null), isFalse);
      expect(PermissionPolicy.needsApproval(isOwner: false, me: grandma), isTrue);
      expect(PermissionPolicy.needsApproval(isOwner: false, me: grandma.copyWith(trusted: true)), isFalse);
    });

    test('presets are recognised, anything else is "Custom"', () {
      expect(PermissionPolicy.presetOf(const {}), MemberPreset.relative);
      expect(PermissionPolicy.presetOf({...MemberPreset.coParent.caps}), MemberPreset.coParent);
      expect(PermissionPolicy.presetOf({Capability.calendar}), isNull);
      expect(PermissionPolicy.describe(grandma), 'Relative');
      expect(PermissionPolicy.describe(grandma.copyWith(caps: {Capability.calendar}, trusted: true)), 'Custom · trusted');
    });

    test('capabilities survive saving, and unknown names are skipped', () {
      final c = Contact.fromJson({
        'id': 'u',
        'name': 'Dad',
        'color': 'blue',
        'caps': ['parentNotes', 'somethingFromTheFuture'],
        'trusted': true,
      });
      expect(c.caps, {Capability.parentNotes});
      expect(c.trusted, isTrue);
      expect(Contact.fromJson(c.toJson()).caps, {Capability.parentNotes});
    });

    testWidgets('the parent makes Grandma a trusted co-parent', (tester) async {
      final h = Harness(setUpChild(childMode: false));
      await h.pump(tester, at: '/parent');
      expect(find.text('Relative'), findsWidgets); // everyone starts as a plain relative

      await tester.tap(find.byKey(const Key('access-g')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('preset-coParent')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('toggle-trusted')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('save-access')));
      await tester.pumpAndSettle();

      final g = h.store.contact('g')!;
      expect(g.caps, MemberPreset.coParent.caps);
      expect(g.trusted, isTrue);
      expect(find.text('Co-parent · trusted'), findsOneWidget);
    });
  });

  group('parent notes', () {
    testWidgets('the parent writes a note; an empty one is refused', (tester) async {
      final h = Harness(setUpChild(childMode: false));
      await h.pump(tester);
      await tester.tap(find.byKey(const Key('open-notes')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('send-note')));
      await tester.pump();
      expect(find.text('Write something first'), findsOneWidget);
      expect(h.store.notes, isEmpty);

      await tester.enterText(find.byKey(const Key('note-text')), 'Spelling test on Thursday');
      await tester.tap(find.byKey(const Key('send-note')));
      await tester.pumpAndSettle();
      expect(find.text('Spelling test on Thursday'), findsOneWidget);
      expect(h.store.notes.single.authorName, 'Parent');
      expect(find.text('Write something first'), findsNothing);
    });

    testWidgets('a relative without the capability has no notes button and is refused', (tester) async {
      final h = Harness(omarsPhone());
      await h.pump(tester);
      expect(find.text('Signed in as'), findsOneWidget);
      expect(find.byKey(const Key('fam-notes')), findsNothing);
      expect(h.store.addNote('hello'), "The parent hasn't turned on notes for you");
    });

    testWidgets('a relative refused at the notes screen sees why', (tester) async {
      final h = Harness(omarsPhone());
      await h.pump(tester, at: '/notes');
      expect(find.byKey(const Key('notes-off')), findsOneWidget);
    });

    testWidgets('once the parent turns notes on, the relative can write one', (tester) async {
      final h = Harness(omarsPhone(caps: {Capability.parentNotes}));
      await h.pump(tester);
      await tester.ensureVisible(find.byKey(const Key('fam-notes')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('fam-notes')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('note-text')), 'I can call at 7 on Sunday');
      await tester.tap(find.byKey(const Key('send-note')));
      await tester.pumpAndSettle();
      expect(h.store.notes.single.authorName, 'Uncle Omar');
      expect(find.text('I can call at 7 on Sunday'), findsOneWidget);
    });
  });

  test('Firestore: access and notes round-trip, and a rename keeps the access', () async {
    final db = FakeFirebaseFirestore();
    final backend = FirebaseFamilyBackend(
      db: db,
      auth: MockFirebaseAuth(mockUser: MockUser(uid: 'parent-uid', isAnonymous: true)),
      functions: FakeCallables(),
      uploader: FakeUploader(),
    );
    final fid = await backend.createFamily(
      childName: 'Mia',
      settings: const AppSettings(),
      contacts: const [Contact(id: 'g', name: 'Grandma', color: FamilyColor.coral)],
    );

    await backend.saveAccess(fid, 'g', {Capability.parentNotes, Capability.calendar}, trusted: true);
    final g = (await backend.watchFamily(fid).first).contacts.single;
    expect(g.caps, {Capability.parentNotes, Capability.calendar});
    expect(g.trusted, isTrue);

    await backend.saveContacts(fid, [g.copyWith(name: 'Granny')]);
    final renamed = (await backend.watchFamily(fid).first).contacts.single;
    expect(renamed.name, 'Granny');
    expect(renamed.caps, contains(Capability.parentNotes));

    await backend.addNote(fid, 'Spelling test on Thursday', authorName: 'Parent');
    final notes = await backend.watchNotes(fid).first;
    expect(notes.single.text, 'Spelling test on Thursday');
    expect(notes.single.authorName, 'Parent');
    expect(notes.single.mine, isTrue);
    final raw = (await db.collection('families/$fid/notes').get()).docs.single.data();
    expect(raw['authorUid'], 'parent-uid');
  });
}
