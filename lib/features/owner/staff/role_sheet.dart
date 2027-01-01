import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import '../people/words.dart';
import 'role_rack.dart';

/// Lets the owner pick another role for someone, and says what changes with it.
/// Returns the role, or null when it was closed.
Future<Role?> pickRole(BuildContext context, Person person) => showKSheet<Role>(
  context,
  title: 'What does ${person.firstName} do?',
  builder: (_) => _RoleSheet(person: person),
);

/// What a role may do more, and what less, than another one.
({List<Permission> more, List<Permission> less}) roleDifference(
  GymState g,
  Role from,
  Role to,
) => (
  more: [
    for (final p in Permission.values)
      if (g.can(to, p) && !g.can(from, p)) p,
  ],
  less: [
    for (final p in Permission.values)
      if (g.can(from, p) && !g.can(to, p)) p,
  ],
);

/// What someone leaves behind when they get another role, or null.
String? leftBehind(GymState g, Person p, DateTime t) {
  final clients = g.clientsOf(p.id).length;
  final classes = g.sessions
      .where((s) => s.trainerId == p.id && s.isOpenAt(t))
      .length;
  final sessions = g
      .appointmentsOf(p.id)
      .where((a) => a.isOpen && a.end.isAfter(t))
      .length;
  final parts = [
    if (clients > 0) Fmt.count(clients, 'client'),
    if (classes > 0) Fmt.count(classes, 'class', 'classes'),
    if (sessions > 0) Fmt.count(sessions, 'session'),
  ];
  if (parts.isEmpty) return null;
  final one = clients + classes + sessions == 1;
  return '${inWords(parts)} ${one ? 'stays' : 'stay'} with ${p.firstName} '
      'until you give ${one ? 'it' : 'them'} to someone else.';
}

String _confirm(String name, Role role) => switch (role) {
  Role.reception => 'Move $name to the front desk',
  Role.owner => 'Make $name an owner',
  _ => 'Make $name a ${role.label.toLowerCase()}',
};

class _RoleSheet extends ConsumerStatefulWidget {
  const _RoleSheet({required this.person});

  final Person person;

  @override
  ConsumerState<_RoleSheet> createState() => _RoleSheetState();
}

class _RoleSheetState extends ConsumerState<_RoleSheet> {
  late Role _role = widget.person.role;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final gym = ref.watch(gymProvider);
    final p = widget.person;
    final same = _role == p.role;
    final (:more, :less) = roleDifference(gym, p.role, _role);
    final behind = same ? null : leftBehind(gym, p, now());
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        RoleRack(value: _role, onTap: (r) => setState(() => _role = r)),
        const V(Gap.lg),
        AnimatedSize(
          duration: Motion.base,
          curve: Motion.move,
          alignment: Alignment.topCenter,
          child: same
              ? Padding(
                  padding: const EdgeInsets.symmetric(vertical: Gap.sm),
                  child: Text(
                    '${_role.label}: ${_role.blurb}',
                    textAlign: TextAlign.center,
                    style: KType.body.tint(k.muted),
                  ),
                )
              : Column(
                  key: ValueKey(_role),
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (more.isNotEmpty) _Changes('Can now', more, good: true),
                    if (less.isNotEmpty)
                      _Changes('Can\'t any more', less, good: false),
                    if (behind != null) ...[
                      const V(Gap.sm),
                      Text(behind, style: KType.body.tint(k.ink)),
                    ],
                  ],
                ),
        ),
        const V(Gap.xl),
        KButton(
          same ? 'Pick another plate' : _confirm(p.firstName, _role),
          expand: true,
          haptic: Haptic.medium,
          onPressed: same ? null : () => Navigator.pop(context, _role),
        ),
      ],
    );
  }
}

/// A few permissions that come or go.
class _Changes extends StatelessWidget {
  const _Changes(this.title, this.permissions, {required this.good});

  final String title;
  final List<Permission> permissions;
  final bool good;

  static const _most = 4;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final rest = permissions.length - _most;
    return Padding(
      padding: const EdgeInsets.only(bottom: Gap.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 5,
        children: [
          Text(title, style: KType.label.tint(k.muted)),
          for (final p in permissions.take(_most))
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Icon(
                    good ? Ph.plusCircleFill : Ph.minusCircleFill,
                    size: 17,
                    color: good ? k.good : k.bad,
                  ),
                ),
                const H(Gap.sm),
                Expanded(child: Text(p.label, style: KType.body.tint(k.ink))),
              ],
            ),
          if (rest > 0)
            Padding(
              padding: const EdgeInsets.only(left: 25),
              child: Text(
                'and ${Fmt.count(rest, 'more thing')}',
                style: KType.caption.tint(k.muted),
              ),
            ),
        ],
      ),
    );
  }
}
