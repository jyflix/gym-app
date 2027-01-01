import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../core/core.dart';
import 'control_state.dart';
import 'switchboard_row.dart';

/// Everything the owner can set, each with how it stands right now.
class ControlScreen extends ConsumerWidget {
  const ControlScreen({super.key});

  static const _groups = [
    ('Sales', [Setting.plans, Setting.stock]),
    ('People', [Setting.access, Setting.announce]),
    ('The club', [Setting.building, Setting.club, Setting.busy, Setting.audit]),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lit = Setting.values
        .where((s) => ref.watch(settingProvider(s)).lit)
        .length;
    return KScreen(
      title: 'Control',
      subtitle: switch (lit) {
        0 => 'Everything is set.',
        1 => 'One thing is waiting for you.',
        _ => '$lit things are waiting for you.',
      },
      leading: const MeButton(),
      actions: [bell(context, ref)],
      children: [
        for (final (title, settings) in _groups)
          Section(
            title: title,
            gap: Gap.sm,
            child: KGroup(
              indent: 70,
              children: [
                for (final s in settings)
                  SwitchboardRow(
                    setting: s,
                    onTap: () => context.push(s.route),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
