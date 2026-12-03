import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../data/family_store.dart';
import '../../data/models.dart';
import '../../logic/quiet_hours.dart';
import '../../services/photos.dart';
import '../../theme/colors.dart';

/// Private notes between the grown-ups: school news, a teacher's message, what
/// needs extra help. Open to the parent and to relatives the parent allowed
/// ([Capability.parentNotes]), never to the child.
class NotesScreen extends StatefulWidget {
  const NotesScreen({super.key});

  @override
  State<NotesScreen> createState() => _NotesScreenState();
}

class _NotesScreenState extends State<NotesScreen> {
  final _text = TextEditingController();
  NoteKind _kind = NoteKind.general;
  String? _photo;
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    final path = await context.read<PhotoPicker>().pick();
    if (path != null && mounted) setState(() => _photo = path);
  }

  void _send() {
    final error = context.read<FamilyStore>().addNote(_text.text, kind: _kind, photo: _photo);
    setState(() => _error = error);
    if (error == null) {
      _text.clear();
      setState(() {
        _photo = null;
        _kind = NoteKind.general;
      });
      FocusScope.of(context).unfocus();
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<FamilyStore>();
    final kid = store.state.childName.isEmpty ? 'The child' : store.state.childName;
    final allowed = store.can(Capability.parentNotes);

    // Opening the screen is what "seen" means. After the frame, because a
    // store update during build would rebuild this screen mid-build.
    if (allowed && store.newNotesCount > 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) => store.markNotesSeen());
    }

    return Scaffold(
      backgroundColor: AppColors.adultBackground,
      appBar: AppBar(
        backgroundColor: AppColors.adultBackground,
        title: const Text('Parent notes', style: TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: !allowed
          ? const Center(
              key: Key('notes-off'),
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  "The parent hasn't turned on notes for you.",
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.muted, fontSize: 18),
                ),
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  'Only the grown-ups the parent chooses can read these. $kid never sees them.',
                  style: const TextStyle(color: AppColors.muted),
                ),
                const SizedBox(height: 12),
                Material(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(24),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          children: [
                            for (final k in NoteKind.values)
                              ChoiceChip(
                                key: Key('kind-${k.name}'),
                                avatar: Icon(k.icon, size: 18),
                                label: Text(k.label),
                                selected: _kind == k,
                                selectedColor: k.color.light,
                                onSelected: (_) => setState(() => _kind = k),
                              ),
                          ],
                        ),
                        TextField(
                          key: const Key('note-text'),
                          controller: _text,
                          minLines: 2,
                          maxLines: 6,
                          maxLength: FamilyStore.maxNoteLength,
                          decoration: InputDecoration(
                            hintText: "School news, a teacher's message, what needs extra help…",
                            border: InputBorder.none,
                            errorText: _error,
                          ),
                        ),
                        if (_photo != null)
                          Stack(
                            children: [
                              NotePhoto(_photo!, height: 120),
                              Positioned(
                                top: 4,
                                right: 4,
                                child: IconButton.filledTonal(
                                  key: const Key('remove-photo'),
                                  tooltip: 'Remove photo',
                                  onPressed: () => setState(() => _photo = null),
                                  icon: const Icon(Icons.close_rounded),
                                ),
                              ),
                            ],
                          ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            IconButton(
                              key: const Key('note-photo'),
                              tooltip: 'Add a photo',
                              onPressed: _pickPhoto,
                              icon: const Icon(Icons.add_photo_alternate_rounded),
                            ),
                            const Spacer(),
                            FilledButton.icon(
                              key: const Key('send-note'),
                              onPressed: _send,
                              icon: const Icon(Icons.send_rounded),
                              label: const Text('Add note'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                if (store.notes.isEmpty)
                  const Text(
                    'No notes yet',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.muted),
                  ),
                for (final n in store.notes) _NoteCard(n),
              ],
            ),
    );
  }
}

class _NoteCard extends StatelessWidget {
  const _NoteCard(this.note);
  final ParentNote note;

  @override
  Widget build(BuildContext context) {
    final store = context.read<FamilyStore>();
    final at = note.at;
    final readers = [for (final id in note.seenBy) store.readerName(id)];
    return Padding(
      key: Key('note-${note.id}'),
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: note.mine ? FamilyColor.yellow.light : Colors.white,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 6,
            children: [
              Row(
                spacing: 8,
                children: [
                  CircleAvatar(
                    radius: 14,
                    backgroundColor: note.kind.color.main,
                    child: Icon(note.kind.icon, size: 16, color: AppColors.ink),
                  ),
                  Expanded(
                    child: Text(
                      note.kind == NoteKind.general ? note.authorName : '${note.authorName} · ${note.kind.label}',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Text(
                    '${at.day}/${at.month} ${formatMinutes(at.hour * 60 + at.minute)}',
                    style: const TextStyle(color: AppColors.muted, fontSize: 13),
                  ),
                ],
              ),
              if (note.text.isNotEmpty) Text(note.text, style: const TextStyle(fontSize: 16)),
              if (note.photo != null) NotePhoto(note.photo!, key: Key('note-photo-${note.id}')),
              // Read receipts: only on your own notes ("did Dad see the school letter?").
              if (note.mine)
                Row(
                  key: Key('seen-${note.id}'),
                  spacing: 4,
                  children: [
                    Icon(
                      readers.isEmpty ? Icons.done_rounded : Icons.done_all_rounded,
                      size: 16,
                      color: AppColors.muted,
                    ),
                    Expanded(
                      child: Text(
                        readers.isEmpty ? 'Not seen yet' : 'Seen by ${readers.join(', ')}',
                        style: const TextStyle(color: AppColors.muted, fontSize: 13),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}
