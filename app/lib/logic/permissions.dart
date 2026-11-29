import '../data/models.dart';

/// Who may do what. Pure Dart, so it is easy to unit-test.
///
/// The app uses this to show or hide buttons. The **real** check is the same
/// rule in `firebase/firestore.rules` (`hasCap`), because a check that only
/// lives in the app can be skipped by a modified app.
abstract final class PermissionPolicy {
  /// The parent's phone (the owner) can do everything. A relative can only do
  /// what the parent turned on for their contact tile.
  static bool can({required bool isOwner, required Contact? me, required Capability cap}) =>
      isOwner || (me?.caps.contains(cap) ?? false);

  /// Things a relative makes for the child (a to-do list, a lesson) wait for
  /// approval, unless the parent marked that relative as trusted.
  static bool needsApproval({required bool isOwner, required Contact? me}) => !isOwner && !(me?.trusted ?? false);

  /// The parent, or a relative given the [Capability.approve] capability (e.g. a co-parent).
  static bool canApprove({required bool isOwner, required Contact? me}) =>
      can(isOwner: isOwner, me: me, cap: Capability.approve);

  /// The preset whose capabilities match exactly, or null for a custom mix.
  static MemberPreset? presetOf(Set<Capability> caps) {
    for (final p in MemberPreset.values) {
      if (p.caps.length == caps.length && p.caps.containsAll(caps)) return p;
    }
    return null;
  }

  /// "Co-parent · trusted", "Custom", … for the parent's contact list.
  static String describe(Contact c) {
    final name = presetOf(c.caps)?.label ?? 'Custom';
    return c.trusted ? '$name · trusted' : name;
  }
}
