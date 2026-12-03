import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../data/family_store.dart';
import '../../services/kiosk.dart';
import '../../theme/colors.dart';
import '../../widgets/bubbly_button.dart';

/// The parent's screen. The app lives on the parent's own phone (the child has
/// no phone), so this is what opens normally. "Give to …" hands the phone over:
/// child mode on, app pinned, child home showing. The parent gate brings it back here.
class ParentHomeScreen extends StatelessWidget {
  const ParentHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<FamilyStore>();
    final s = store.state;
    final kid = s.childName.isEmpty ? 'Mia' : s.childName;
    final waiting = [
      for (final c in s.contacts)
        if (s.unread.contains(c.id)) c.name,
    ];

    return Scaffold(
      backgroundColor: AppColors.adultBackground,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Text('Your phone', style: TextStyle(color: AppColors.muted)),
            Text("$kid's app", style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800)),
            const SizedBox(height: 16),
            BubblyButton(
              key: const Key('give-to-child'),
              semanticLabel: 'Give the phone to $kid',
              color: FamilyColor.green,
              borderRadius: BorderRadius.circular(40),
              padding: const EdgeInsets.all(14),
              onPressed: () {
                store.startChildMode();
                context.read<Kiosk>().lock();
                context.go('/home');
              },
              child: Row(
                children: [
                  const CircleAvatar(
                    radius: 32,
                    backgroundColor: Colors.white,
                    child: Icon(Icons.child_care_rounded, size: 36, color: AppColors.ink),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text('Give to $kid', style: const TextStyle(fontSize: 26)),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'The app pins itself. To get your phone back, hold the top-left corner for 3 seconds and type your PIN.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.muted, fontSize: 14),
            ),
            const SizedBox(height: 18),
            if (waiting.isNotEmpty)
              _Card(
                key: const Key('waiting-messages'),
                icon: Icons.mark_chat_unread_rounded,
                color: FamilyColor.blue,
                title: 'New for $kid',
                subtitle: 'From ${waiting.join(', ')}. $kid sees them in child mode.',
              ),
            _Card(
              key: const Key('open-notes'),
              icon: Icons.sticky_note_2_rounded,
              color: FamilyColor.yellow,
              title: store.newNotesCount > 0 ? 'Parent notes · ${store.newNotesCount} new' : 'Parent notes',
              subtitle: 'Private notes between the grown-ups. $kid never sees them.',
              onTap: () => context.push('/notes'),
            ),
            _Card(
              key: const Key('open-settings'),
              icon: Icons.settings_rounded,
              color: FamilyColor.purple,
              title: 'Settings',
              subtitle: 'Family members and what they can do, invite codes, safety, quiet hours',
              onTap: () => context.push('/parent'),
            ),
          ],
        ),
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({
    super.key,
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    this.onTap,
  });

  final IconData icon;
  final FamilyColor color;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(24),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        leading: CircleAvatar(
          backgroundColor: color.main,
          child: Icon(icon, color: AppColors.ink),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
        subtitle: Text(subtitle),
        trailing: onTap == null ? null : const Icon(Icons.chevron_right_rounded),
        onTap: onTap,
      ),
    ),
  );
}
