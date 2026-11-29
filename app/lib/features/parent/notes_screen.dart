import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../data/family_store.dart';
import '../../data/models.dart';
import '../../logic/quiet_hours.dart';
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
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _send() {
    final error = context.read<FamilyStore>().addNote(_text.text);
    setState(() => _error = error);
    if (error == null) {
      _text.clear();
      FocusScope.of(context).unfocus();
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<FamilyStore>();
    final kid = store.state.childName.isEmpty ? 'The child' : store.state.childName;

    return Scaffold(
      backgroundColor: AppColors.adultBackground,
      appBar: AppBar(
        backgroundColor: AppColors.adultBackground,
        title: const Text('Parent notes', style: TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: !store.can(Capability.parentNotes)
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
                    padding: const EdgeInsets.fromLTRB(16, 8, 12, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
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
                        FilledButton.icon(
                          key: const Key('send-note'),
                          onPressed: _send,
                          icon: const Icon(Icons.send_rounded),
                          label: const Text('Add note'),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                if (store.notes.isEmpty)
                  const Text('No notes yet', textAlign: TextAlign.center, style: TextStyle(color: AppColors.muted)),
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
    final at = note.at;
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
            spacing: 4,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(note.authorName, style: const TextStyle(fontWeight: FontWeight.w800)),
                  ),
                  Text(
                    '${at.day}/${at.month} ${formatMinutes(at.hour * 60 + at.minute)}',
                    style: const TextStyle(color: AppColors.muted, fontSize: 13),
                  ),
                ],
              ),
              Text(note.text, style: const TextStyle(fontSize: 16)),
            ],
          ),
        ),
      ),
    );
  }
}
