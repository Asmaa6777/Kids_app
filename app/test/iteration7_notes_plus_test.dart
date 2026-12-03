import 'dart:convert';

import 'package:family_call/backend/firebase_family_backend.dart';
import 'package:family_call/data/models.dart';
import 'package:family_call/services/photos.dart';
import 'package:family_call/services/push.dart';
import 'package:family_call/theme/colors.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'firebase_backend_test.dart' show FakeCallables, FakeUploader;
import 'helpers.dart';
import 'iteration6_parent_mode_notes_test.dart' show omarsPhone;

/// The parent's phone with one note from Grandma (a co-parent) waiting.
FamilyState withNoteFromGrandma({bool childMode = false, Set<String> seenBy = const {}}) {
  final s = setUpChild(childMode: childMode);
  return s.copyWith(
    familyId: 'fam1',
    contacts: [for (final c in s.contacts) c.id == 'g' ? c.copyWith(caps: MemberPreset.coParent.caps) : c],
    notes: [
      ParentNote(
        id: 'n1',
        authorName: 'Grandma',
        text: 'Mia was a bit tired today',
        at: DateTime(2026, 1, 1, 9),
        kind: NoteKind.health,
        seenBy: seenBy,
      ),
    ],
  );
}

void main() {
  group('note kinds and photos', () {
    test('kind, photo and receipts survive saving; an unknown kind is a plain note', () {
      final n = ParentNote(
        id: 'n1',
        authorName: 'Parent',
        text: 'Trip',
        at: DateTime(2026),
        kind: NoteKind.school,
        photo: 'https://x/p.jpg',
        seenBy: const {'g'},
      );
      final back = ParentNote.fromJson(jsonDecode(jsonEncode(n.toJson())) as Map<String, Object?>);
      expect((back.kind, back.photo), (NoteKind.school, 'https://x/p.jpg'));
      expect(back.seenBy, {'g'});

      final old = ParentNote.fromJson({'id': 'x', 'author': 'A', 'text': 't', 'at': 0, 'kind': 'fromTheFuture'});
      expect((old.kind, old.photo), (NoteKind.general, null));
      expect(old.seenBy, isEmpty);
    });

    testWidgets('the parent writes a School note with a photo', (tester) async {
      final h = Harness(setUpChild(childMode: false));
      await h.pump(tester, at: '/notes');

      await tester.tap(find.byKey(const Key('kind-school')));
      await tester.tap(find.byKey(const Key('note-photo')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('remove-photo')), findsOneWidget); // preview before sending

      await tester.enterText(find.byKey(const Key('note-text')), 'Permission slip for the zoo trip');
      await tester.tap(find.byKey(const Key('send-note')));
      await tester.pumpAndSettle();

      final note = h.store.notes.single;
      expect((note.kind, note.photo), (NoteKind.school, 'fake-photo.jpg'));
      expect(find.text('Parent · School'), findsOneWidget);
      expect(find.byKey(Key('note-photo-${note.id}')), findsOneWidget);
      expect(find.text('Not seen yet'), findsOneWidget);
      expect(find.byKey(const Key('remove-photo')), findsNothing); // the form is cleared
    });

    testWidgets('a photo alone is a note; the picker can be cancelled', (tester) async {
      final h = Harness(setUpChild(childMode: false));
      await h.pump(tester, at: '/notes');
      (h.services.photos as FakePhotoPicker).next = null; // cancelled
      await tester.tap(find.byKey(const Key('note-photo')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('remove-photo')), findsNothing);

      expect(h.store.addNote('  '), 'Write something first');
      expect(h.store.addNote('', photo: 'school-letter.jpg'), isNull);
      expect(h.store.notes.single.photo, 'school-letter.jpg');
    });
  });

  group('read receipts', () {
    testWidgets('a new note shows on the parent home and counts as seen once opened', (tester) async {
      final h = Harness(withNoteFromGrandma());
      await h.pump(tester);
      expect(find.text('Parent notes · 1 new'), findsOneWidget);

      await tester.tap(find.byKey(const Key('open-notes')));
      await tester.pumpAndSettle();
      expect(find.text('Grandma · Health'), findsOneWidget);
      expect(h.store.notes.single.seenBy, {'parent'});
      expect(h.store.newNotesCount, 0);
      expect(find.byKey(const Key('seen-n1')), findsNothing); // receipts only on your own notes
    });

    testWidgets('on your own note: who has seen it', (tester) async {
      final h = Harness(setUpChild(childMode: false));
      h.store.addNote('Dentist on Monday');
      final mine = h.store.notes.single;
      final s = h.store.state;
      final seen = s.copyWith(
        notes: [
          mine.copyWith(seenBy: {'g', 'u'}),
        ],
      );
      final h2 = Harness(seen);
      await h2.pump(tester, at: '/notes');
      expect(find.text('Seen by Grandma, Uncle Omar'), findsOneWidget);
    });

    testWidgets("a relative's receipt uses their contact tile, and their button counts new notes", (tester) async {
      final omar = omarsPhone(caps: {Capability.parentNotes});
      final h = Harness(
        omar.copyWith(
          notes: [ParentNote(id: 'n1', authorName: 'Parent', text: 'School closed Friday', at: DateTime(2026))],
        ),
      );
      await h.pump(tester);
      expect(find.text('Parent notes (1 new)'), findsOneWidget);
      expect(h.store.myReaderId, 'u');
      h.store.markNotesSeen();
      expect(h.store.notes.single.seenBy, {'u'});
    });
  });

  group('note pushes', () {
    Future<void> push(WidgetTester tester, Harness h) async {
      (h.services.push as NoPushService).fake.add({'type': 'note', 'familyId': 'fam1', 'noteId': 'n2'});
      await tester.pumpAndSettle();
    }

    testWidgets('in parent mode a small bar says there is a new note, and opens the notes', (tester) async {
      final h = Harness(withNoteFromGrandma(seenBy: {'parent'}));
      await h.pump(tester);
      await push(tester, h);
      expect(find.text('New parent note'), findsOneWidget);
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('note-text')), findsOneWidget);
    });

    testWidgets('in child mode nothing about parent notes shows on the screen', (tester) async {
      final h = Harness(withNoteFromGrandma(childMode: true));
      await h.pump(tester);
      await push(tester, h);
      expect(find.text('New parent note'), findsNothing);
      expect(find.byKey(const Key('tile-g')), findsOneWidget); // still Mia's home
    });

    testWidgets('a relative without notes access is not told either', (tester) async {
      final h = Harness(omarsPhone().copyWith(familyId: 'fam1'));
      await h.pump(tester);
      await push(tester, h);
      expect(find.text('New parent note'), findsNothing);
    });
  });

  test('Firestore: kind, photo upload and read receipts round-trip', () async {
    final db = FakeFirebaseFirestore();
    final uploader = FakeUploader();
    final backend = FirebaseFamilyBackend(
      db: db,
      auth: MockFirebaseAuth(mockUser: MockUser(uid: 'parent-uid', isAnonymous: true)),
      functions: FakeCallables(),
      uploader: uploader,
    );
    final fid = await backend.createFamily(
      childName: 'Mia',
      settings: const AppSettings(),
      contacts: const [Contact(id: 'g', name: 'Grandma', color: FamilyColor.coral)],
    );

    await backend.addNote(fid, 'Zoo trip', authorName: 'Parent', kind: NoteKind.school, photo: '/tmp/slip.jpg');
    expect(uploader.uploads.single.$1, '/tmp/slip.jpg');
    expect(uploader.uploads.single.$2, startsWith('families/$fid/notes/'));

    var note = (await backend.watchNotes(fid).first).single;
    expect(note.kind, NoteKind.school);
    expect(note.photo, startsWith('https://storage.example/families/$fid/notes/'));
    expect(note.seenBy, isEmpty);

    await backend.markNoteSeen(fid, note.id, 'g');
    await backend.markNoteSeen(fid, note.id, 'g'); // twice: still once
    note = (await backend.watchNotes(fid).first).single;
    expect(note.seenBy, {'g'});

    final raw = (await db.doc('families/$fid/notes/${note.id}').get()).data()!;
    expect(raw.keys, containsAll(['authorUid', 'authorName', 'text', 'kind', 'photo', 'createdAt', 'seenBy']));
  });
}
