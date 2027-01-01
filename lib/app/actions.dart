import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/core.dart';
import '../core/widgets/avatar.dart';
import '../data/data.dart';
import 'role_style.dart';

/// Runs a store command from a tap. Shows [done] when it worked, or the reason
/// when a rule stopped it. Returns whether it worked.
///
/// ```dart
/// attempt(context, () => store.bookClass(id), done: 'You are in');
/// ```
bool attempt(
  BuildContext context,
  void Function() run, {
  String? done,
  IconData? icon,
  String? action,
  VoidCallback? onAction,
}) {
  try {
    run();
  } on GymRule catch (rule) {
    KToast.show(
      context,
      rule.message,
      tone: Tone.warn,
      stay: const Duration(milliseconds: 4200),
    );
    return false;
  }
  if (done != null) {
    KToast.show(context, done, icon: icon, action: action, onAction: onAction);
  }
  return true;
}

/// Opens a link that came from somewhere else, such as a notification.
///
/// Tabs are jumped to, other screens open on top, and routes that belong to
/// another role are ignored. Returns whether it went anywhere.
bool openRoute(BuildContext context, WidgetRef ref, String route) {
  final role = ref.read(meProvider)?.role;
  if (role == null) return false;
  final path = Uri.parse(route).path;
  if (role.tabs.any((t) => t.$1 == path)) {
    context.go(route);
    return true;
  }
  for (final other in Role.values) {
    if (other != role && path.startsWith('${other.path}/')) return false;
  }
  context.push(route);
  return true;
}

/// Opens someone's account with the plate transition and goes to their home.
/// Used by log-in, sign-up and the role switcher.
Future<void> enterAs(
  BuildContext context,
  WidgetRef ref,
  String personId, {
  Offset? from,
  double? fromRadius,
}) {
  final router = GoRouter.of(context);
  final session = ref.read(sessionProvider.notifier);
  final role = ref.read(gymProvider).person(personId).role;
  return _wipe(context, role, from, fromRadius, () {
    session.enter(personId);
    router.go(role.home);
  });
}

/// Like [enterAs], but runs [change] while the screen is covered. Use it when a
/// command changes the role of the signed-in person, such as joining.
Future<void> changeRole(
  BuildContext context,
  Role to,
  VoidCallback change, {
  String? route,
}) {
  final router = GoRouter.of(context);
  return _wipe(context, to, null, null, () {
    change();
    router.go(route ?? to.home);
  });
}

Future<void> _wipe(
  BuildContext context,
  Role role,
  Offset? from,
  double? fromRadius,
  VoidCallback onCovered,
) async {
  final wipe = PlateWipe.maybeOf(context);
  if (wipe == null) return onCovered();
  await wipe.run(
    plate: role.plate,
    top: role.plateText,
    bottom: role.kg,
    from: from,
    fromRadius: fromRadius,
    onCovered: onCovered,
  );
}

/// The signed-in person's portrait for the start of a tab's top bar. Opens
/// their profile and settings.
class MeButton extends ConsumerStatefulWidget {
  const MeButton({super.key});

  @override
  ConsumerState<MeButton> createState() => _MeButtonState();
}

class _MeButtonState extends ConsumerState<MeButton> {
  /// Every tab has its own, so the portrait always flies back to where it came
  /// from.
  late final _tag = 'me-${identityHashCode(this)}';

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(meProvider);
    if (me == null) return const SizedBox.shrink();
    return Pressable(
      onTap: () => context.push('/me', extra: _tag),
      label: 'Your profile and settings',
      scale: .9,
      radius: 23,
      child: Hero(
        tag: _tag,
        child: PersonAvatar(look: me.look, size: 46),
      ),
    );
  }
}

/// The bell for a tab's top bar, with the number of unread notices.
BarAction bell(BuildContext context, WidgetRef ref) {
  final id = ref.watch(sessionProvider.select((s) => s.personId)) ?? '';
  final unread = ref.watch(gymProvider.select((g) => g.unreadNotices(id)));
  return BarAction(
    unread > 0 ? Ph.bellRinging : Ph.bell,
    'Notifications',
    () => context.push('/notices'),
    badge: unread,
  );
}

/// Shows [child] only when the signed-in role may do [permission]. Otherwise it
/// says who can change that.
class Needs extends ConsumerWidget {
  const Needs(
    this.permission, {
    super.key,
    required this.child,
    this.hide = false,
  });

  final Permission permission;
  final Widget child;

  /// Leave no trace instead of explaining.
  final bool hide;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(canProvider(permission))) return child;
    if (hide) return const SizedBox.shrink();
    return EmptyState(
      title: 'Not part of your role',
      body:
          '"${permission.label}" is switched off for you. The owner can switch it on under Control, Roles.',
      picture: const IconWell(Ph.lockKeyFill, size: 72),
    );
  }
}
