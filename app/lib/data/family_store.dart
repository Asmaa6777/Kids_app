import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../backend/family_backend.dart';
import '../logic/invite_code.dart';
import '../logic/permissions.dart';
import '../logic/pin.dart';
import '../logic/quiet_hours.dart';
import '../theme/colors.dart';
import 'family_repository.dart';
import 'models.dart';

/// The app's single source of truth.
///
/// Pattern: screens *read* `store.state` and *call* methods like
/// `store.addContact(...)`. Each method builds a new [FamilyState], saves it,
/// and calls `notifyListeners()`, which rebuilds every screen that watches the
/// store (via `context.watch<FamilyStore>()` from the provider package).
///
/// Two modes:
///   * Offline (no [backend]): everything stays on this device, like the prototype.
///   * Online: the same methods also write to Firebase, and live updates from
///     Firebase (another phone sent a message, the parent added someone) flow
///     back in through [_listen]. Screens don't know which mode they're in.
class FamilyStore extends ChangeNotifier {
  FamilyStore(this._repo, this._state, {DateTime Function()? clock, this.backend}) : _clock = clock ?? DateTime.now {
    if (online) _listen();
  }

  final FamilyRepository _repo;
  final DateTime Function() _clock; // injectable so tests can fake the time
  final FamilyBackend? backend;
  FamilyState _state;

  FamilyState get state => _state;
  DateTime get now => _clock();

  /// Connected to a family on the server.
  bool get online => backend != null && _state.familyId != null;

  /// The last server error, for a screen to show (then clear with [clearError]).
  String? lastError;

  static Future<FamilyStore> open(FamilyRepository repo, {DateTime Function()? clock, FamilyBackend? backend}) async =>
      FamilyStore(repo, await repo.load(), clock: clock, backend: backend);

  void _update(FamilyState next) {
    _state = next;
    notifyListeners();
    _repo.save(next); // fire-and-forget: the UI doesn't wait for the disk
  }

  void _log(String text) {
    final entry = ActivityEntry(now, text);
    _update(_state.copyWith(activity: [entry, ..._state.activity].take(60).toList()));
  }

  /// Server writes wait in line, so they land in the order they were made.
  /// (Without this, a slow voice-note upload could arrive *after* a sticker
  /// sent later, or two quick reorders could overwrite each other.)
  Future<void> _queue = Future.value();

  /// Runs a server write without blocking the UI. A failure is remembered in [lastError].
  void _remote(Future<void> Function(FamilyBackend b, String familyId) write) {
    if (!online) return;
    final b = backend!, fid = _state.familyId!;
    _queue = _queue.then((_) => write(b, fid)).catchError((Object e) {
      lastError = '$e';
      notifyListeners();
    });
  }

  /// Completes when every queued server write has finished (used by tests).
  Future<void> get pendingWrites => _queue;

  void clearError() => lastError = null;

  // ---------- derived values ----------

  bool get isQuiet => _state.role == Role.child && isQuietTime(_state.settings, now);
  bool get _iAmChild => _state.role != Role.family;

  /// This is the parent's phone (the family owner), not a relative's.
  bool get isOwnerDevice => _state.role != Role.family;

  /// The child is using the parent's phone right now (pinned, child home showing).
  bool get childMode => _state.childMode;

  /// On a relative's phone: their own contact tile, which carries what the parent allowed.
  Contact? get myContact =>
      _state.role == Role.family ? _state.contacts.where((c) => c.id == _state.myContactId).firstOrNull : null;

  /// May this phone use [cap]? (The server checks the same rule.)
  bool can(Capability cap) => PermissionPolicy.can(isOwner: isOwnerDevice, me: myContact, cap: cap);

  Contact? contact(String id) => id == 'child'
      ? Contact(id: 'child', name: _state.childName.isEmpty ? 'Mia' : _state.childName, color: FamilyColor.blue)
      : _state.contacts.where((c) => c.id == id).firstOrNull;

  List<ChatMessage> messagesWith(String id) => _state.messages[id] ?? const [];

  /// UI id → server thread id. A relative's app shows the child as 'child';
  /// on the server their thread is named after their own contact tile.
  String _thread(String uiId) => (uiId == 'child' ? _state.myContactId : null) ?? uiId;

  // ---------- live sync (online only) ----------

  final _subs = <String, StreamSubscription<Object?>>{};
  String? _viewing; // the chat currently open, so its messages don't count as unread

  void _listen() {
    final b = backend!, fid = _state.familyId!;
    _subs['family'] ??= b.watchFamily(fid).listen((f) {
      _update(_state.copyWith(childName: f.childName, settings: f.settings, contacts: f.contacts, joined: f.joined));
      _syncThreads();
      _syncNotes(); // the parent may have just turned notes on or off for us
    }, onError: (Object e) => lastError = '$e');
    _syncThreads();
    _syncNotes();
  }

  /// Subscriptions that aren't chat threads.
  static const _notThreads = {'family', 'notes'};

  /// One message subscription per conversation this device takes part in.
  void _syncThreads() {
    final wanted = _iAmChild ? {for (final c in _state.contacts) c.id} : {'child'};
    for (final id in [..._subs.keys]) {
      if (!_notThreads.contains(id) && !wanted.contains(id)) _subs.remove(id)!.cancel();
    }
    for (final uiId in wanted) {
      var first = true;
      _subs[uiId] ??= backend!.watchMessages(_state.familyId!, _thread(uiId), iAmChild: _iAmChild).listen((list) {
        final before = messagesWith(uiId).length;
        final gotNew = !first && list.length > before && !list.last.fromMe;
        first = false;
        final unread = gotNew && _viewing != uiId ? {..._state.unread, uiId} : null;
        _update(_state.copyWith(messages: {..._state.messages, uiId: list}, unread: unread));
      }, onError: (Object e) => lastError = '$e');
    }
  }

  /// Watch the notes only while we're allowed to: the server would refuse the
  /// stream anyway, and when the parent turns notes off the old ones disappear.
  void _syncNotes() {
    if (!can(Capability.parentNotes)) {
      _subs.remove('notes')?.cancel();
      if (_state.notes.isNotEmpty) _update(_state.copyWith(notes: const []));
      return;
    }
    _subs['notes'] ??= backend!
        .watchNotes(_state.familyId!)
        .listen((list) => _update(_state.copyWith(notes: list)), onError: (Object e) => lastError = '$e');
  }

  @override
  void dispose() {
    for (final s in _subs.values) {
      s.cancel();
    }
    super.dispose();
  }

  // ---------- parent mode / child mode (the child uses the parent's phone) ----------

  /// The parent hands over the phone. The screen calls `Kiosk.lock()` too.
  void startChildMode() {
    if (_state.childMode) return;
    _update(_state.copyWith(childMode: true));
    _log('Phone handed to ${_state.childName}');
  }

  /// Only after the parent PIN (see GateScreen).
  void endChildMode() {
    if (!_state.childMode) return;
    _update(_state.copyWith(childMode: false));
    _log('Parent took the phone back');
  }

  // ---------- onboarding ----------

  /// Sets up this device for the child. Online, it also creates the family on the server.
  Future<void> completeParentSetup({required String childName, required String pin}) async {
    _update(_state.copyWith(isSetUp: true, role: Role.child, childName: childName, pinHash: PinHasher.hash(pin)));
    _log('Device set up');
    if (backend == null) return;
    try {
      final fid = await backend!.createFamily(
        childName: childName,
        settings: _state.settings,
        contacts: _state.contacts,
      );
      _update(_state.copyWith(familyId: fid));
      _listen();
    } on Object catch (e) {
      // Still usable offline; the parent can retry from the parent area.
      lastError = "Couldn't reach the server: $e";
      notifyListeners();
    }
  }

  bool checkPin(String pin) => PinHasher.verify(pin, _state.pinHash);

  void changePin(String pin) {
    _update(_state.copyWith(pinHash: PinHasher.hash(pin)));
    _log('Parent PIN changed');
  }

  /// Demo code `KIDS42` always works offline; real codes are single-use and checked by the server.
  static const demoCode = 'KIDS42';

  /// Returns null on success, or an error message to show.
  Future<String?> joinFamily({required String code, required String name, required FamilyColor color}) async {
    code = code.trim().toUpperCase();
    name = name.trim();
    if (name.isEmpty) return 'Please type your name';

    if (backend != null) {
      try {
        final r = await backend!.redeemInvite(code, name);
        _update(
          _state.copyWith(
            isSetUp: true,
            role: Role.family,
            familyId: r.familyId,
            myContactId: r.contactId,
            childName: r.childName,
            // The parent chose this person's tile name and colour.
            me: Contact(id: 'me', name: r.contactName, color: FamilyColor.byName(r.color)),
          ),
        );
        _listen();
        return null;
      } on Object catch (e) {
        return '$e';
      }
    }

    final index = _state.invites.indexWhere((i) => i.code == code && i.isValidAt(now));
    if (code != demoCode && index < 0) return 'That code is not valid or was already used';
    final invites = [..._state.invites];
    if (index >= 0) invites[index] = invites[index].markUsed(name);
    _update(
      _state.copyWith(
        isSetUp: true,
        role: Role.family,
        me: Contact(id: 'me', name: name, color: color),
        invites: invites,
      ),
    );
    return null;
  }

  // ---------- parent area ----------

  void addContact(String name, FamilyColor color) {
    final id = 'c${now.microsecondsSinceEpoch}';
    _update(
      _state.copyWith(
        contacts: [
          ..._state.contacts,
          Contact(id: id, name: name.trim(), color: color),
        ],
      ),
    );
    _log('Added $name');
    _remote((b, fid) => b.saveContacts(fid, _state.contacts));
  }

  void removeContact(String id) {
    final c = contact(id);
    _update(_state.copyWith(contacts: _state.contacts.where((x) => x.id != id).toList()));
    if (c != null) _log('Removed ${c.name}');
    _remote((b, fid) => b.deleteContact(fid, id));
  }

  /// Moves a contact one place up (-1) or down (+1) on the child's home grid.
  void moveContact(String id, int delta) {
    final list = [..._state.contacts];
    final i = list.indexWhere((c) => c.id == id);
    final j = i + delta;
    if (i < 0 || j < 0 || j >= list.length) return;
    list.insert(j, list.removeAt(i));
    _update(_state.copyWith(contacts: list));
    _remote((b, fid) => b.saveContacts(fid, list));
  }

  void updateSettings(AppSettings settings) {
    _update(_state.copyWith(settings: settings));
    _remote((b, fid) => b.saveSettings(fid, settings));
  }

  /// What a relative may do beyond calling, messaging and playing.
  void setAccess(String contactId, Set<Capability> caps, {required bool trusted}) {
    final c = contact(contactId);
    if (c == null || contactId == 'child') return;
    _update(
      _state.copyWith(
        contacts: [for (final x in _state.contacts) x.id == contactId ? x.copyWith(caps: caps, trusted: trusted) : x],
      ),
    );
    _log('Changed what ${c.name} can do: ${PermissionPolicy.describe(contact(contactId)!)}');
    _remote((b, fid) => b.saveAccess(fid, contactId, caps, trusted: trusted));
  }

  /// A single-use code for one contact tile. Online, the server creates it.
  Future<Invite> createInvite(String contactId) async {
    final invite = online
        ? await backend!.createInvite(_state.familyId!, contactId)
        : Invite(code: generateInviteCode(), createdAt: now, contactId: contactId);
    final withContact = Invite(code: invite.code, createdAt: invite.createdAt, contactId: contactId);
    _update(_state.copyWith(invites: [withContact, ..._state.invites]));
    _log('Created invite for ${contact(contactId)?.name ?? contactId}');
    return withContact;
  }

  void switchRole(Role role) => _update(_state.copyWith(role: role));

  /// Erases everything: on the server (online) and on this device.
  Future<void> deleteAllData() async {
    if (online) await backend!.deleteFamily(_state.familyId!);
    for (final s in _subs.values) {
      s.cancel();
    }
    _subs.clear();
    _update(FamilyState.demo());
  }

  // ---------- chat ----------

  void openChat(String id) {
    _viewing = id;
    markRead(id);
  }

  void closeChat(String id) {
    if (_viewing == id) _viewing = null;
  }

  void markRead(String id) {
    if (!_state.unread.contains(id)) return;
    _update(_state.copyWith(unread: {..._state.unread}..remove(id)));
  }

  void sendMessage(String contactId, ChatMessage message) {
    if (online && message.fromMe) {
      // Firestore shows our own write in the live stream immediately (even
      // offline), so there's no need to also add it to the list here.
      _remote((b, fid) => b.sendMessage(fid, _thread(contactId), message, iAmChild: _iAmChild));
      if (_iAmChild) _log('Sent a ${message.type.name} to ${contact(contactId)?.name ?? contactId}');
      return;
    }
    final list = [...messagesWith(contactId), message];
    _update(_state.copyWith(messages: {..._state.messages, contactId: list}));
    if (message.fromMe) {
      _log('Sent a ${message.type.name} to ${contact(contactId)?.name ?? contactId}');
    } else {
      _update(_state.copyWith(unread: {..._state.unread, contactId}));
    }
  }

  // ---------- calls ----------

  /// Rings the other phone (online only; offline the demo "answers" by itself).
  void ring(String contactId) => _remote((b, fid) => b.ring(fid, _thread(contactId), iAmChild: _iAmChild));

  /// What the call service needs to join the right room.
  ({String familyId, String threadId})? callTarget(String contactId) =>
      online ? (familyId: _state.familyId!, threadId: _thread(contactId)) : null;

  void logCall(String contactId, Duration length) =>
      _log('Video call with ${contact(contactId)?.name ?? contactId} (${length.inMinutes} min)');

  // ---------- parent notes (grown-ups only) ----------

  List<ParentNote> get notes => _state.notes;

  static const maxNoteLength = 2000; // same limit as firestore.rules

  /// Returns null on success, or a message to show. A note needs some text or a photo.
  String? addNote(String text, {NoteKind kind = NoteKind.general, String? photo}) {
    text = text.trim();
    if (text.isEmpty && photo == null) return 'Write something first';
    if (text.length > maxNoteLength) return 'That note is too long';
    if (!can(Capability.parentNotes)) return "The parent hasn't turned on notes for you";
    final author = isOwnerDevice ? 'Parent' : (myContact?.name ?? _state.me?.name ?? 'Family');

    if (online) {
      // Firestore shows our own write in the live stream right away.
      _remote((b, fid) => b.addNote(fid, text, authorName: author, kind: kind, photo: photo));
      return null;
    }
    final note = ParentNote(
      id: 'n${now.microsecondsSinceEpoch}',
      authorName: author,
      text: text,
      at: now,
      mine: true,
      kind: kind,
      photo: photo,
    );
    _update(_state.copyWith(notes: [note, ..._state.notes].take(200).toList()));
    return null;
  }

  // ---------- read receipts ----------

  /// How this phone appears in a note's `seenBy`: 'parent' for the parent's
  /// phone, otherwise the relative's contact id (the rules check the same thing).
  String get myReaderId => isOwnerDevice ? 'parent' : (_state.myContactId ?? 'me');

  /// "Parent", "Grandma", … for a `seenBy` entry.
  String readerName(String readerId) => readerId == 'parent' ? 'Parent' : (contact(readerId)?.name ?? 'Someone');

  /// Notes someone else wrote that this phone hasn't opened yet.
  int get newNotesCount => notes.where((n) => !n.mine && !n.seenBy.contains(myReaderId)).length;

  final _seenSent = <String>{}; // so a slow server doesn't get the same receipt twice

  /// Called while the notes screen is open: marks every new note as seen.
  void markNotesSeen() {
    final me = myReaderId;
    final fresh = [
      for (final n in notes)
        if (!n.mine && !n.seenBy.contains(me) && !_seenSent.contains(n.id)) n,
    ];
    if (fresh.isEmpty) return;
    if (online) {
      for (final n in fresh) {
        _seenSent.add(n.id);
        _remote((b, fid) => b.markNoteSeen(fid, n.id, me));
      }
      return;
    }
    final ids = {for (final n in fresh) n.id};
    _update(
      _state.copyWith(
        notes: [
          for (final n in notes) ids.contains(n.id) ? n.copyWith(seenBy: {...n.seenBy, me}) : n,
        ],
      ),
    );
  }
}
