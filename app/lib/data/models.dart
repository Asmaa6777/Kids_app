import 'package:material_ui/material_ui.dart';

import '../theme/colors.dart';

/// Plain data classes. Each one can turn itself into JSON and back, so the same
/// classes work with local storage today and Firestore later.

/// Which side of the family this device is.
///
/// [child] = the family owner: the **parent's own phone**. The child has no
/// phone; they use this one in child mode (see [FamilyState.childMode]).
/// [family] = a relative's phone (grandma, dad abroad, an aunt…).
enum Role { child, family }

/// Extra things a relative may do. Calling, messaging and playing are always
/// allowed: being a contact tile is the permission for those.
/// Everything here is off until the parent turns it on.
///
/// The names are stored in Firestore and checked by `firebase/firestore.rules`;
/// change both together.
enum Capability {
  parentNotes('Parent notes', 'Read and write private notes between the grown-ups'),
  calendar('Calendar', 'See and add school events, exams and visits'),
  homeworkHour('Homework hour', 'Have a regular homework time by video'),
  progress('Weekly summary', 'See what the child did this week'),
  approve('Approve', 'Approve what other relatives make for the child');

  const Capability(this.label, this.help);
  final String label;
  final String help;
}

/// Ready-made sets of capabilities, so the parent doesn't have to tick every box.
enum MemberPreset {
  relative('Relative', {}),
  helper('Helper', {Capability.homeworkHour}),
  coParent('Co-parent', {
    Capability.parentNotes,
    Capability.calendar,
    Capability.homeworkHour,
    Capability.progress,
    Capability.approve,
  });

  const MemberPreset(this.label, this.caps);
  final String label;
  final Set<Capability> caps;
}

/// A person the child is allowed to talk to.
class Contact {
  const Contact({
    required this.id,
    required this.name,
    required this.color,
    this.caps = const {},
    this.trusted = false,
  });

  final String id;
  final String name;
  final FamilyColor color;

  /// What the parent turned on for this person (see [Capability]).
  final Set<Capability> caps;

  /// Things this person makes for the child show without the parent approving each one.
  final bool trusted;

  Contact copyWith({String? name, FamilyColor? color, Set<Capability>? caps, bool? trusted}) => Contact(
    id: id,
    name: name ?? this.name,
    color: color ?? this.color,
    caps: caps ?? this.caps,
    trusted: trusted ?? this.trusted,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'color': color.name,
    'caps': [for (final c in caps) c.name],
    'trusted': trusted,
  };

  factory Contact.fromJson(Map<String, Object?> j) => Contact(
    id: j['id'] as String,
    name: j['name'] as String,
    color: FamilyColor.byName(j['color'] as String? ?? 'coral'),
    caps: capsFromNames(j['caps'] as List?),
    trusted: j['trusted'] as bool? ?? false,
  );

  /// Unknown names (from a newer app version) are skipped instead of crashing.
  static Set<Capability> capsFromNames(List<Object?>? names) => {
    for (final n in names ?? const []) ?Capability.values.asNameMap()[n],
  };
}

/// What a parent note is about. Stored by name; `firebase/firestore.rules`
/// accepts exactly these names, so change both together.
enum NoteKind {
  general('Note', Icons.sticky_note_2_rounded, FamilyColor.yellow),
  school('School', Icons.school_rounded, FamilyColor.blue),
  health('Health', Icons.healing_rounded, FamilyColor.green),
  important('Important', Icons.priority_high_rounded, FamilyColor.coral);

  const NoteKind(this.label, this.icon, this.color);
  final String label;
  final IconData icon;
  final FamilyColor color;

  /// Unknown names (from a newer app version) show as a plain note.
  static NoteKind byName(Object? name) => values.asNameMap()[name] ?? general;
}

/// A private note between the grown-ups (school news, a teacher's message…).
/// The child never sees these.
class ParentNote {
  const ParentNote({
    required this.id,
    required this.authorName,
    required this.text,
    required this.at,
    this.mine = false,
    this.kind = NoteKind.general,
    this.photo,
    this.seenBy = const {},
  });

  final String id;
  final String authorName;
  final String text;
  final DateTime at;

  /// Written on this phone (shown on the right / highlighted).
  final bool mine;
  final NoteKind kind;

  /// A photo URL (online) or a local path (offline, or before the upload finishes).
  final String? photo;

  /// Who has read it: 'parent', or the contact id of a relative. Read receipts.
  final Set<String> seenBy;

  ParentNote copyWith({Set<String>? seenBy}) => ParentNote(
    id: id,
    authorName: authorName,
    text: text,
    at: at,
    mine: mine,
    kind: kind,
    photo: photo,
    seenBy: seenBy ?? this.seenBy,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'author': authorName,
    'text': text,
    'at': at.millisecondsSinceEpoch,
    'mine': mine,
    'kind': kind.name,
    'photo': photo,
    'seenBy': seenBy.toList(),
  };

  factory ParentNote.fromJson(Map<String, Object?> j) => ParentNote(
    id: j['id'] as String,
    authorName: j['author'] as String,
    text: j['text'] as String,
    at: DateTime.fromMillisecondsSinceEpoch(j['at'] as int),
    mine: j['mine'] as bool? ?? false,
    kind: NoteKind.byName(j['kind']),
    photo: j['photo'] as String?,
    seenBy: {...((j['seenBy'] as List?) ?? const []).cast<String>()},
  );
}

enum MessageType { voice, sticker, drawing, photo, text }

/// One chat bubble. [data] depends on [type]: a sticker key, a text, or
/// (later) a Firebase Storage URL for voice notes, drawings and photos.
class ChatMessage {
  const ChatMessage({required this.fromMe, required this.type, this.data, this.durationSeconds, required this.sentAt});

  final bool fromMe;
  final MessageType type;
  final String? data;
  final int? durationSeconds;
  final DateTime sentAt;

  Map<String, Object?> toJson() => {
    'fromMe': fromMe,
    'type': type.name,
    'data': data,
    'dur': durationSeconds,
    'at': sentAt.millisecondsSinceEpoch,
  };

  factory ChatMessage.fromJson(Map<String, Object?> j) => ChatMessage(
    fromMe: j['fromMe'] as bool,
    type: MessageType.values.byName(j['type'] as String),
    data: j['data'] as String?,
    durationSeconds: j['dur'] as int?,
    sentAt: DateTime.fromMillisecondsSinceEpoch(j['at'] as int),
  );
}

/// Parent-controlled switches (prototype: `S.settings`).
class AppSettings {
  const AppSettings({
    this.typingAllowed = false,
    this.filtersAllowed = true,
    this.quietOn = false,
    this.quietFromMinutes = 20 * 60, // 20:00
    this.quietToMinutes = 7 * 60, //    07:00
  });

  final bool typingAllowed;
  final bool filtersAllowed;
  final bool quietOn;

  /// Minutes after midnight. Storing an int avoids time-zone and format bugs.
  final int quietFromMinutes;
  final int quietToMinutes;

  AppSettings copyWith({
    bool? typingAllowed,
    bool? filtersAllowed,
    bool? quietOn,
    int? quietFromMinutes,
    int? quietToMinutes,
  }) => AppSettings(
    typingAllowed: typingAllowed ?? this.typingAllowed,
    filtersAllowed: filtersAllowed ?? this.filtersAllowed,
    quietOn: quietOn ?? this.quietOn,
    quietFromMinutes: quietFromMinutes ?? this.quietFromMinutes,
    quietToMinutes: quietToMinutes ?? this.quietToMinutes,
  );

  Map<String, Object?> toJson() => {
    'typing': typingAllowed,
    'filters': filtersAllowed,
    'quietOn': quietOn,
    'quietFrom': quietFromMinutes,
    'quietTo': quietToMinutes,
  };

  factory AppSettings.fromJson(Map<String, Object?> j) => AppSettings(
    typingAllowed: j['typing'] as bool? ?? false,
    filtersAllowed: j['filters'] as bool? ?? true,
    quietOn: j['quietOn'] as bool? ?? false,
    quietFromMinutes: j['quietFrom'] as int? ?? 20 * 60,
    quietToMinutes: j['quietTo'] as int? ?? 7 * 60,
  );
}

/// A single-use code the parent sends to a relative.
class Invite {
  const Invite({required this.code, required this.createdAt, this.usedBy, this.contactId});

  final String code;

  /// The home-screen tile this code is for (the relative joins *as* that contact).
  final String? contactId;
  final DateTime createdAt;
  final String? usedBy;

  bool get used => usedBy != null;

  /// Codes expire after 48 hours so an old message can't be reused.
  bool isValidAt(DateTime now) => !used && now.difference(createdAt) < const Duration(hours: 48);

  Invite markUsed(String by) => Invite(code: code, createdAt: createdAt, usedBy: by, contactId: contactId);

  Map<String, Object?> toJson() => {
    'code': code,
    'at': createdAt.millisecondsSinceEpoch,
    'by': usedBy,
    'cid': contactId,
  };

  factory Invite.fromJson(Map<String, Object?> j) => Invite(
    code: j['code'] as String,
    createdAt: DateTime.fromMillisecondsSinceEpoch(j['at'] as int),
    usedBy: j['by'] as String?,
    contactId: j['cid'] as String?,
  );
}

class ActivityEntry {
  const ActivityEntry(this.at, this.text);
  final DateTime at;
  final String text;

  Map<String, Object?> toJson() => {'at': at.millisecondsSinceEpoch, 'text': text};
  factory ActivityEntry.fromJson(Map<String, Object?> j) =>
      ActivityEntry(DateTime.fromMillisecondsSinceEpoch(j['at'] as int), j['text'] as String);
}

/// Everything the app remembers on this device.
class FamilyState {
  const FamilyState({
    this.isSetUp = false,
    this.role,
    this.childName = '',
    this.pinHash,
    this.me,
    this.settings = const AppSettings(),
    this.contacts = const [],
    this.unread = const {},
    this.messages = const {},
    this.invites = const [],
    this.activity = const [],
    this.familyId,
    this.myContactId,
    this.joined = const {},
    this.childMode = false,
    this.notes = const [],
  });

  final bool isSetUp;
  final Role? role;

  /// The parent handed their phone to the child: the child home is showing and
  /// the app is pinned. Saved, so restarting the app doesn't unlock the phone.
  /// Only the parent PIN turns it off.
  final bool childMode;

  /// Private notes between the grown-ups, newest first.
  final List<ParentNote> notes;
  final String childName;

  /// "salt:hash" — see `logic/pin.dart`. Never the PIN itself.
  final String? pinHash;

  /// The relative using this device (only when [role] is [Role.family]).
  final Contact? me;
  final AppSettings settings;
  final List<Contact> contacts;
  final Set<String> unread;
  final Map<String, List<ChatMessage>> messages;
  final List<Invite> invites;
  final List<ActivityEntry> activity;

  /// Set once this device is connected to a family on the server (null = offline demo).
  final String? familyId;

  /// For a relative: which contact tile they joined as (their chat thread id).
  final String? myContactId;

  /// Contact ids whose relative has joined with their invite code.
  final Set<String> joined;

  /// The demo family the prototype starts with.
  factory FamilyState.demo() => const FamilyState(
    contacts: [
      Contact(id: 'g', name: 'Grandma', color: FamilyColor.coral),
      Contact(id: 'p', name: 'Grandpa', color: FamilyColor.yellow),
      Contact(id: 'd', name: 'Aunt Dina', color: FamilyColor.green),
      Contact(id: 'u', name: 'Uncle Omar', color: FamilyColor.blue),
      Contact(id: 'l', name: 'Lina', color: FamilyColor.purple),
      Contact(id: 'h', name: 'Aunt Hala', color: FamilyColor.pink),
    ],
    unread: {'g', 'u'},
  );

  FamilyState copyWith({
    bool? isSetUp,
    Role? role,
    String? childName,
    String? pinHash,
    Contact? me,
    AppSettings? settings,
    List<Contact>? contacts,
    Set<String>? unread,
    Map<String, List<ChatMessage>>? messages,
    List<Invite>? invites,
    List<ActivityEntry>? activity,
    String? familyId,
    String? myContactId,
    Set<String>? joined,
    bool? childMode,
    List<ParentNote>? notes,
  }) => FamilyState(
    isSetUp: isSetUp ?? this.isSetUp,
    role: role ?? this.role,
    childName: childName ?? this.childName,
    pinHash: pinHash ?? this.pinHash,
    me: me ?? this.me,
    settings: settings ?? this.settings,
    contacts: contacts ?? this.contacts,
    unread: unread ?? this.unread,
    messages: messages ?? this.messages,
    invites: invites ?? this.invites,
    activity: activity ?? this.activity,
    familyId: familyId ?? this.familyId,
    myContactId: myContactId ?? this.myContactId,
    joined: joined ?? this.joined,
    childMode: childMode ?? this.childMode,
    notes: notes ?? this.notes,
  );

  Map<String, Object?> toJson() => {
    'isSetUp': isSetUp,
    'role': role?.name,
    'childName': childName,
    'pinHash': pinHash,
    'me': me?.toJson(),
    'settings': settings.toJson(),
    'contacts': [for (final c in contacts) c.toJson()],
    'unread': unread.toList(),
    'messages': {
      for (final e in messages.entries) e.key: [for (final m in e.value) m.toJson()],
    },
    'invites': [for (final i in invites) i.toJson()],
    'activity': [for (final a in activity) a.toJson()],
    'familyId': familyId,
    'myContactId': myContactId,
    'joined': joined.toList(),
    'childMode': childMode,
    'notes': [for (final n in notes) n.toJson()],
  };

  factory FamilyState.fromJson(Map<String, Object?> j) {
    List<Map<String, Object?>> list(String k) => ((j[k] as List?) ?? const []).cast<Map<String, Object?>>();
    final rawMessages = (j['messages'] as Map?)?.cast<String, Object?>() ?? const {};
    return FamilyState(
      isSetUp: j['isSetUp'] as bool? ?? false,
      role: j['role'] == null ? null : Role.values.byName(j['role'] as String),
      childName: j['childName'] as String? ?? '',
      pinHash: j['pinHash'] as String?,
      me: j['me'] == null ? null : Contact.fromJson((j['me'] as Map).cast()),
      settings: AppSettings.fromJson((j['settings'] as Map?)?.cast() ?? const {}),
      contacts: [for (final c in list('contacts')) Contact.fromJson(c)],
      unread: {...((j['unread'] as List?) ?? const []).cast<String>()},
      messages: {
        for (final e in rawMessages.entries)
          e.key: [for (final m in (e.value as List).cast<Map<String, Object?>>()) ChatMessage.fromJson(m)],
      },
      invites: [for (final i in list('invites')) Invite.fromJson(i)],
      activity: [for (final a in list('activity')) ActivityEntry.fromJson(a)],
      familyId: j['familyId'] as String?,
      myContactId: j['myContactId'] as String?,
      joined: {...((j['joined'] as List?) ?? const []).cast<String>()},
      childMode: j['childMode'] as bool? ?? false,
      notes: [for (final n in list('notes')) ParentNote.fromJson(n)],
    );
  }
}
