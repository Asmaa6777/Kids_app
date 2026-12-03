import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/family_store.dart';
import '../data/models.dart';
import '../services/app_services.dart';
import '../theme/app_theme.dart';
import 'router.dart';

/// The root widget: shares the store and services with every screen, plus theme + router.
///
/// Services are passed in (not created inside screens) so tests can hand in
/// fakes: `FamilyCallApp(store: ..., services: AppServices.fake())`.
class FamilyCallApp extends StatefulWidget {
  const FamilyCallApp({super.key, required this.store, required this.services, this.initialLocation});

  final FamilyStore store;
  final AppServices services;

  /// Where to start. If null: welcome until set up, then the child home or the relative's view.
  final String? initialLocation;

  @override
  State<FamilyCallApp> createState() => _FamilyCallAppState();
}

class _FamilyCallAppState extends State<FamilyCallApp> {
  // Created once, not on every rebuild (rebuilding a router resets navigation).
  late final GoRouter _router = buildRouter(
    initialLocation: widget.initialLocation ?? _startLocation(),
    store: widget.store,
  );

  StreamSubscription<Map<String, String>>? _pushSub;
  bool _tokenSent = false;

  @override
  void initState() {
    super.initState();
    widget.store.addListener(_registerPush);
    _registerPush();
    _pushSub = widget.services.push.messages.listen(_onPush);
  }

  @override
  void dispose() {
    widget.store.removeListener(_registerPush);
    _pushSub?.cancel();
    super.dispose();
  }

  /// Once this device belongs to a family on the server, tell the server where to send pushes.
  Future<void> _registerPush() async {
    final backend = widget.store.backend;
    if (_tokenSent || backend == null || !widget.store.online) return;
    _tokenSent = true;
    final token = await widget.services.push.token();
    if (token != null) await backend.registerPushToken(token);
  }

  final _messenger = GlobalKey<ScaffoldMessengerState>();

  /// A call push opens the ringing screen. Message pushes need nothing: the
  /// live Firestore stream already shows the new message and its dot.
  /// A note push shows a small bar, but never in child mode: notes are for the
  /// grown-ups only. (The push itself carries no note text, only that there is one.)
  void _onPush(Map<String, String> data) {
    final store = widget.store;
    final s = store.state;
    if (data['familyId'] != s.familyId) return;
    if (data['type'] == 'note') {
      if (store.childMode || !store.can(Capability.parentNotes)) return;
      _messenger.currentState?.showSnackBar(
        SnackBar(
          key: const Key('note-push'),
          content: const Text('New parent note'),
          action: SnackBarAction(label: 'Open', onPressed: () => _router.push('/notes')),
        ),
      );
      return;
    }
    if (data['type'] != 'call' || store.isQuiet) return;
    // On the child's device the caller is that contact; on a relative's device it's the child.
    final who = s.role == Role.family ? 'child' : data['contactId'];
    if (who != null) _router.push('/incoming/$who');
  }

  /// Welcome until set up. A relative's phone: their view. The parent's phone:
  /// the parent screen, or the child home if the child still has the phone.
  String _startLocation() {
    final s = widget.store.state;
    if (!s.isSetUp) return '/';
    if (s.role == Role.family) return '/family';
    return s.childMode ? '/home' : '/parent-home';
  }

  @override
  Widget build(BuildContext context) {
    // MultiProvider puts these objects above every screen:
    //   context.watch<FamilyStore>()  → read + rebuild when it changes
    //   context.read<Speaker>()       → just use it
    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: widget.store),
        Provider.value(value: widget.services.speaker),
        Provider.value(value: widget.services.kiosk),
        Provider.value(value: widget.services.recorder),
        Provider.value(value: widget.services.player),
        Provider.value(value: widget.services.calls),
        Provider.value(value: widget.services.photos),
      ],
      child: MaterialApp.router(
        title: 'Reemi',
        scaffoldMessengerKey: _messenger,
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(),
        routerConfig: _router,
      ),
    );
  }
}
