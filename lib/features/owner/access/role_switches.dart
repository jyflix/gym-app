import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import 'permission_words.dart';

/// Switches one thing on or off. Gets the context of the switch, and returns
/// whether it worked.
typedef SetPermission = bool Function(
  Permission p, {
  required bool on,
  required BuildContext from,
});

/// Everything a role can be allowed to do, one block per area.
List<Widget> roleSwitches({
  required Role role,
  required GymState gym,
  required String? me,
  required SetPermission onChanged,
}) {
  final all = switchesOf(role);
  return [
    for (final group in PermissionGroup.values)
      if ([
            for (final p in all)
              if (p.group == group) p,
          ]
          case final rows when rows.isNotEmpty)
        Column(
          key: ValueKey(group),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Heading(
              group.label,
              on: rows.where((p) => gym.can(role, p)).length,
              of: rows.length,
            ),
            const V(10),
            KGroup(
              children: [
                for (final p in rows)
                  _Switch(
                    key: ValueKey(p),
                    permission: p,
                    on: gym.can(role, p),
                    trouble: whoIsLeft(gym, role, p, me: me),
                    onChanged: onChanged,
                  ),
              ],
            ),
          ],
        ),
    if (!role.isStaff)
      Builder(
        builder: (context) => Text(
          role == Role.member
              ? 'Their own bookings, plan, workouts and food log are always theirs. There is nothing else to give or take.'
              : 'New users can look around, try a class and pick a plan. There is nothing else to give or take.',
          style: KType.body.tint(context.k.muted),
        ),
      ),
  ];
}

class _Heading extends StatelessWidget {
  const _Heading(this.text, {required this.on, required this.of});

  final String text;
  final int on;
  final int of;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Expanded(
          child: Semantics(
            header: true,
            child: Text(text, style: KType.heading.tint(k.ink)),
          ),
        ),
        if (of > 1)
          Text('$on of $of', style: KType.caption.tabular.tint(k.muted)),
      ],
    );
  }
}

class _Switch extends StatefulWidget {
  const _Switch({
    super.key,
    required this.permission,
    required this.on,
    required this.trouble,
    required this.onChanged,
  });

  final Permission permission;
  final bool on;
  final String? trouble;
  final SetPermission onChanged;

  @override
  State<_Switch> createState() => _SwitchState();
}

class _SwitchState extends State<_Switch> {
  final _knob = GlobalKey();
  int _refused = 0;

  void _change(bool on) {
    final worked = widget.onChanged(
      widget.permission,
      on: on,
      from: _knob.currentContext ?? context,
    );
    if (!worked) setState(() => _refused++);
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final trouble = widget.trouble;
    return Shake(
      times: _refused,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(Gap.lg, 9, Gap.lg, 9),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // The switch has the same name.
                  ExcludeSemantics(
                    child: Text(
                      widget.permission.label,
                      style: KType.strong.tint(k.ink),
                    ),
                  ),
                  const V(2),
                  Text(
                    widget.permission.words,
                    style: KType.caption.tint(k.muted),
                  ),
                  AnimatedSize(
                    duration: Motion.base,
                    alignment: Alignment.topLeft,
                    child: trouble == null
                        ? const SizedBox(width: double.infinity)
                        : Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              trouble,
                              style: KType.caption.weight(620).tint(k.warn),
                            ),
                          ),
                  ),
                ],
              ),
            ),
            const H(Gap.md),
            KSwitch(
              key: _knob,
              value: widget.on,
              label: widget.permission.label,
              onChanged: _change,
            ),
          ],
        ),
      ),
    );
  }
}
