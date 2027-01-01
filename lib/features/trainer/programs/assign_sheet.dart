import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import '../roster/roster_state.dart';
import '../roster/stand_in.dart';

/// Lets a trainer give [program] to several clients at once.
Future<void> assignProgram(
  BuildContext context,
  WidgetRef ref,
  Program program,
) async {
  final me = ref.read(sessionProvider).personId ?? '';
  final gym = ref.read(gymProvider);
  final store = ref.read(gymProvider.notifier);
  final clients = [
    for (final p in gym.clientsOf(me))
      if (program.forMember == null || program.forMember == p.id) p,
  ];
  if (program.forMember case final id? when clients.isEmpty) {
    // Written for someone who is not their client any more.
    if (gym.personOrNull(id) case final who?) clients.add(who);
  }
  final ids = await showKSheet<List<String>>(
    context,
    title: clients.isEmpty ? 'No clients yet' : 'Who gets ${program.name}?',
    builder: (_) => _AssignSheet(program: program, clients: clients),
  );
  if (ids == null || ids.isEmpty || !context.mounted) return;
  final names = [for (final id in ids) gym.person(id).firstName];
  attempt(
    context,
    () {
      for (final id in ids) {
        store.assignProgram(id, program.id);
      }
    },
    done:
        '${someOf(names)} ${ids.length == 1 ? 'starts' : 'start'} ${program.name}',
  );
}

/// How a client is doing without the new programme.
enum _State { none, finished, half, has }

class _AssignSheet extends ConsumerStatefulWidget {
  const _AssignSheet({required this.program, required this.clients});

  final Program program;
  final List<Person> clients;

  @override
  ConsumerState<_AssignSheet> createState() => _AssignSheetState();
}

class _AssignSheetState extends ConsumerState<_AssignSheet> {
  final Set<String> _picked = {};

  late final Map<String, (_State, String)> _states = {
    for (final p in widget.clients) p.id: _stateOf(p.id),
  };

  /// People who need one come first.
  late final List<Person> _order = [...widget.clients]
    ..sort((a, b) {
      final by = _states[a.id]!.$1.index.compareTo(_states[b.id]!.$1.index);
      return by != 0 ? by : a.name.compareTo(b.name);
    });

  (_State, String) _stateOf(String id) {
    final gym = ref.read(gymProvider);
    final a = gym.assignments[id];
    final p = gym.programOf(id);
    if (a == null || p == null || p.days.isEmpty) {
      return (_State.none, 'Has none');
    }
    final over = a.done >= p.weeks * p.days.length;
    if (p.id == widget.program.id && !over) return (_State.has, 'Has it now');
    if (over) return (_State.finished, 'Just finished');
    final week = math.min(a.done ~/ p.days.length + 1, p.weeks);
    return (_State.half, 'Week $week of ${p.weeks}');
  }

  void _toggle(String id) => setState(
    () => _picked.contains(id) ? _picked.remove(id) : _picked.add(id),
  );

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    if (widget.clients.isEmpty) {
      return Text(
        'The front desk pairs members with you. Then you can give them a programme here.',
        style: KType.body.tint(k.muted),
      );
    }
    final half = [
      for (final p in _order)
        if (_picked.contains(p.id) && _states[p.id]!.$1 == _State.half)
          p.firstName,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, box) {
            final columns = (box.maxWidth / 86).floor().clamp(3, 6);
            final cell = box.maxWidth / columns;
            return Wrap(
              runSpacing: 16,
              children: [
                for (final p in _order)
                  _Choice(
                    who: p,
                    width: cell,
                    state: _states[p.id]!,
                    picked: _picked.contains(p.id),
                    onTap: () => _toggle(p.id),
                  ),
              ],
            );
          },
        ),
        AnimatedSize(
          duration: Motion.base,
          curve: Motion.move,
          alignment: Alignment.topCenter,
          child: half.isEmpty
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.only(top: Gap.lg),
                  child: Text(
                    '${someOf(half)} ${half.length == 1 ? 'is' : 'are'} in the middle of another one. '
                    'They start over at week 1, and their past workouts stay.',
                    style: KType.body.size(14.5).tint(k.muted),
                  ),
                ),
        ),
        const V(Gap.xl),
        KButton(
          switch (_picked.length) {
            0 => 'Tick who gets it',
            1 =>
              'Give it to ${_order.firstWhere((p) => _picked.contains(p.id), orElse: () => _order.first).firstName}',
            final n => 'Give it to $n clients',
          },
          expand: true,
          haptic: Haptic.medium,
          onPressed: _picked.isEmpty
              ? null
              : () => Navigator.pop(context, [
                  for (final p in _order)
                    if (_picked.contains(p.id)) p.id,
                ]),
        ),
      ],
    );
  }
}

class _Choice extends StatelessWidget {
  const _Choice({
    required this.who,
    required this.width,
    required this.state,
    required this.picked,
    required this.onTap,
  });

  final Person who;
  final double width;
  final (_State, String) state;
  final bool picked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final (kind, words) = state;
    final has = kind == _State.has;
    return SizedBox(
      width: width,
      child: Pressable(
        onTap: has ? null : onTap,
        haptic: Haptic.medium,
        scale: .92,
        radius: 16,
        selected: picked || has,
        label: '${who.name}, ${words.toLowerCase()}',
        child: Column(
          children: [
            StandIn(
              look: who.look,
              here: picked || has,
              ticked: picked,
              size: math.min(66, width - 14),
              onFloor: false,
              dim: .62,
            ),
            const V(7),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(who.firstName, style: KType.label.tint(k.ink)),
              ),
            ),
            const V(1),
            Text(
              words,
              textAlign: TextAlign.center,
              style: KType.micro
                  .weight(520)
                  .tint(kind.index < _State.half.index ? k.accentInk : k.muted),
            ),
          ],
        ),
      ),
    );
  }
}
