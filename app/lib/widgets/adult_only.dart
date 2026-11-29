import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/family_store.dart';

/// Wraps a grown-up screen on the parent's phone.
///
/// The router already refuses to open grown-up screens in child mode. This is a
/// second lock: if child mode starts while a grown-up screen is still in the
/// navigation stack (and the child goes back to it), it jumps to the child home.
class AdultOnly extends StatelessWidget {
  const AdultOnly({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!context.watch<FamilyStore>().childMode) return child;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (context.mounted) context.go('/home');
    });
    return const Scaffold(body: SizedBox.shrink());
  }
}
