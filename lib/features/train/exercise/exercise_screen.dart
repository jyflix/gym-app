import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import 'coach_stage.dart';
import 'exercise_cards.dart';
import 'fold.dart';
import 'my_progress.dart';
import 'rep_player.dart';
import 'step_list.dart';
import 'trouble_card.dart';
import 'where_card.dart';

/// How one exercise is done. For everyone in the club; members also see their
/// own numbers.
class ExerciseScreen extends ConsumerWidget {
  const ExerciseScreen(this.id, {super.key});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final exercise = exerciseLibrary.where((e) => e.id == id).firstOrNull;
    if (exercise != null) return _Exercise(exercise, key: ValueKey(id));
    final member = ref.watch(roleProvider) == Role.member;
    return KScreen(
      title: 'Exercise',
      children: [
        EmptyState(
          title: 'We can\'t find this one',
          body: 'It may have a new name.',
          action: member ? 'Look through all exercises' : 'Back to the start',
          onAction: () => member
              ? context.pushReplacement('/member/library')
              : context.go('/'),
        ),
      ],
    );
  }
}

class _Exercise extends ConsumerStatefulWidget {
  const _Exercise(this.exercise, {super.key});

  final Exercise exercise;

  @override
  ConsumerState<_Exercise> createState() => _ExerciseState();
}

class _ExerciseState extends ConsumerState<_Exercise>
    with SingleTickerProviderStateMixin {
  late final _player = RepPlayer(this, widget.exercise);

  /// The last trouble with the machine, so that it can fold away once fixed.
  Trouble? _trouble;
  Animation<double>? _arrival;
  Timer? _wait;
  bool _ready = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_ready) return;
    _ready = true;
    // With less motion the athlete waits for someone to press play.
    if (Motion.reduced(context)) return;
    final arrival = ModalRoute.of(context)?.animation;
    if (arrival == null || arrival.isCompleted) return _begin();
    _arrival = arrival..addStatusListener(_onArrival);
  }

  void _onArrival(AnimationStatus status) {
    if (status == AnimationStatus.completed) _begin();
  }

  /// The athlete lands, takes a breath and starts.
  void _begin() {
    _arrival?.removeStatusListener(_onArrival);
    _arrival = null;
    _wait = Timer(const Duration(milliseconds: 320), _player.play);
  }

  bool _onScroll(ScrollNotification n) {
    if (n.depth == 0 && n.metrics.axis == Axis.vertical) {
      _player.away = n.metrics.pixels > n.metrics.viewportDimension * .9;
    }
    return false;
  }

  @override
  void dispose() {
    _arrival?.removeStatusListener(_onArrival);
    _wait?.cancel();
    _player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final e = widget.exercise;
    final trouble = ref.watch(
      gymProvider.select((g) => equipmentTrouble(g, e)),
    );
    _trouble = trouble ?? _trouble;
    final me = ref.watch(meProvider.select((p) => (p?.id, p?.role)));
    final memberId = me.$2 == Role.member ? me.$1 : null;
    return NotificationListener<ScrollNotification>(
      onNotification: _onScroll,
      child: KScreen(
        title: e.name,
        subtitle: '${e.kit.label}, ${e.level.short.toLowerCase()}',
        hero: CoachStage(_player),
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Fold(
                open: trouble != null,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: Gap.xl),
                  child: _trouble == null ? null : TroubleCard(_trouble!),
                ),
              ),
              StepList(_player),
            ],
          ),
          WhereCard(e),
          if (e.mistakes.isNotEmpty) MistakesCard(e.mistakes),
          if (memberId != null) MyProgress(e, memberId: memberId),
          MusclesCard(e, canBrowse: memberId != null),
        ],
      ),
    );
  }
}
