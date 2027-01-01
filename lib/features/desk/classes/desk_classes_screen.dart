import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import 'class_card.dart';

/// The classes of today and tomorrow: where is room, and who is on the list.
class DeskClassesScreen extends ConsumerStatefulWidget {
  const DeskClassesScreen({super.key});

  @override
  ConsumerState<DeskClassesScreen> createState() => _DeskClassesScreenState();
}

class _DeskClassesScreenState extends ConsumerState<DeskClassesScreen> {
  /// Days from today. Late at night it opens on tomorrow.
  late int _ahead = _sessions(0).isEmpty && _sessions(1).isNotEmpty ? 1 : 0;

  List<ClassSession> _sessions(int ahead) {
    final t = now();
    final day = DateTime(t.year, t.month, t.day + ahead);
    return [
      for (final s in ref.read(gymProvider).sessionsOn(day))
        if (s.end.isAfter(t)) s,
    ];
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(gymProvider.select((g) => g.sessions));
    final sessions = _sessions(_ahead);
    final t = now();
    final free = sessions
        .where((s) => s.isOpenAt(t))
        .fold(0, (n, s) => n + s.spotsLeft);
    return KScreen(
      title: 'Classes',
      subtitle: switch ((sessions.isEmpty, free)) {
        (true, _) => null,
        (_, 0) => 'Every spot is taken.',
        _ =>
          '${Fmt.count(free, 'free spot')} ${_ahead == 0 ? 'today' : 'tomorrow'}',
      },
      gap: Gap.md,
      children: [
        KSegmented<int>(
          options: const [0, 1],
          value: _ahead,
          labelOf: (d) => d == 0 ? 'Today' : 'Tomorrow',
          onChanged: (d) => setState(() => _ahead = d),
        ),
        if (!ref.watch(canProvider(Permission.checkIn)))
          const Needs(Permission.checkIn, child: SizedBox.shrink()),
        if (sessions.isEmpty)
          EmptyState(
            title: _ahead == 0 ? 'No more classes today' : 'Nothing tomorrow',
            body: _ahead == 0
                ? 'Have a look at tomorrow.'
                : 'The timetable is empty that day.',
            action: _ahead == 0 ? 'Show tomorrow' : 'Show today',
            onAction: () => setState(() => _ahead = 1 - _ahead),
          ),
        for (final s in sessions) ClassCard(key: ValueKey(s.id), session: s),
      ],
    );
  }
}
