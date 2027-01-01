import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../core/figure/exercise_figure.dart';
import '../../../data/data.dart';
import '../control/parts.dart';
import '../control/time_stepper.dart';
import 'pickers.dart';
import 'schedule_moves.dart';
import 'schedule_words.dart';
import 'week_plan.dart';

/// Plans a weekly class, or changes [slot]. Returns what it should be, or null
/// when nothing was decided. Saving is up to the caller, so the block can be
/// seen moving.
Future<ClassSlot?> planClass(
  BuildContext context,
  GymState gym, {
  ClassSlot? slot,
  int weekday = 1,
  int? minute,
}) {
  final draft = _Draft(gym, slot, weekday, minute);
  return showKSheet<ClassSlot>(
    context,
    title: slot == null ? 'Add a class' : 'Change this class',
    builder: (_) => _Form(draft),
    footer: (_) => _SaveButton(draft),
  );
}

/// What has been chosen so far.
class _Draft extends ChangeNotifier {
  _Draft(this.gym, this.old, int weekday, int? minute) {
    final slot = old;
    _slot =
        slot ??
        ClassSlot(
          id: freeSlotId(gym),
          typeId: gym.classTypes.first.id,
          trainerId: '',
          weekday: weekday,
          minute: minute ?? bestGap(gym, weekday),
        );
    people = coaches(gym, and: slot?.trainerId);
    if (slot == null) _freeCoach();
  }

  final GymState gym;
  final ClassSlot? old;
  late final List<Person> people;
  late ClassSlot _slot;

  /// A coach somebody tapped stays. Until then the first free one is taken.
  late bool _picked = old != null;

  late final _crowd = gym.typicalWeek;

  /// People who are on the next dates.
  late final int ahead = old == null ? 0 : peopleAhead(gym, _slot.id);

  ClassSlot get slot => _slot;
  ClassType get type => gym.classType(_slot.typeId);

  /// Classes end when the timetable does.
  int get latest => (dayTo - type.minutes) ~/ 30 * 30;

  bool get ready =>
      people.any((p) => p.id == _slot.trainerId) &&
      !(old?.sameAs(_slot) ?? false);

  Trouble? troubleOf(String id) => weeklyTrouble(
    gym,
    id,
    weekday: _slot.weekday,
    minute: _slot.minute,
    minutes: type.minutes,
    exceptSlot: _slot.id,
  );

  void set({String? typeId, String? trainerId, int? weekday, int? minute}) {
    final kind = gym.classType(typeId ?? _slot.typeId);
    final last = (dayTo - kind.minutes) ~/ 30 * 30;
    final at = minute ?? _slot.minute;
    _slot = ClassSlot(
      id: _slot.id,
      typeId: kind.id,
      trainerId: trainerId ?? _slot.trainerId,
      weekday: weekday ?? _slot.weekday,
      minute: at > last ? last : at,
    );
    if (trainerId != null) _picked = true;
    if (!_picked) _freeCoach();
    notifyListeners();
  }

  void _freeCoach() {
    final free = people.where((p) => troubleOf(p.id) == null).firstOrNull;
    _slot = ClassSlot(
      id: _slot.id,
      typeId: _slot.typeId,
      trainerId: (free ?? people.firstOrNull)?.id ?? '',
      weekday: _slot.weekday,
      minute: _slot.minute,
    );
  }

  /// How busy the floor is then, as a hint for a good time.
  String? get crowd {
    final n = _crowd[_slot.weekday - 1][(_slot.minute ~/ 60).clamp(0, 23)]
        .round();
    if (n == 0) return null;
    return 'About ${Fmt.count(n, 'person is', 'people are')} usually in at that time.';
  }

  /// What a change means for the people on the next dates.
  String? get note {
    final before = old;
    if (before == null || ahead == 0 || before.sameAs(_slot)) return null;
    final who = ahead == 1 ? 'One person has' : '$ahead people have';
    return keepsPeople(before, _slot)
        ? '$who booked the next dates. They keep their spots.'
        : '$who booked the next dates. We tell them, and they can book again.';
  }
}

class _Form extends ConsumerWidget {
  const _Form(this.draft);

  final _Draft draft;

  @override
  Widget build(BuildContext context, WidgetRef ref) => ListenableBuilder(
    listenable: draft,
    builder: (context, _) {
      final k = context.k;
      final slot = draft.slot;
      final type = draft.type;
      final trouble = draft.troubleOf(slot.trainerId);
      Widget label(String text) => Padding(
        padding: const EdgeInsets.only(bottom: Gap.sm),
        child: Text(text, style: KType.label.tint(k.muted)),
      );
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FloorCard(
            padding: const EdgeInsets.fromLTRB(Gap.lg, 0, Gap.sm, 0),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FlexText(
                        type.name,
                        key: ValueKey(type.id),
                        style: KType.title.tint(k.onFloor),
                      ),
                      const V(3),
                      Text(
                        '${type.minutes} min, ${type.capacity} spots',
                        style: KType.caption.tint(k.onFloorMuted),
                      ),
                    ],
                  ),
                ),
                ExcludeSemantics(
                  child: SizedBox(
                    width: 138,
                    child: ExerciseFigure(
                      type.motion,
                      key: ValueKey(type.motion),
                      height: 132,
                      showFloor: false,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const V(Gap.md),
          ChipBar<String>(
            padding: EdgeInsets.zero,
            options: [for (final t in draft.gym.classTypes) t.id],
            value: slot.typeId,
            labelOf: (id) => draft.gym.classType(id).name,
            onChanged: (id) => draft.set(typeId: id),
          ),
          const V(Gap.xl),
          DayPicker(
            value: slot.weekday,
            onChanged: (d) => draft.set(weekday: d),
          ),
          const V(Gap.md),
          Row(
            children: [
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    dayName(slot.weekday),
                    style: KType.heading.tint(k.ink),
                  ),
                ),
              ),
              const H(Gap.sm),
              TimeStepper(
                minute: slot.minute,
                label: 'start',
                min: dayFrom,
                max: draft.latest,
                onChanged: (m) => draft.set(minute: m),
              ),
            ],
          ),
          Effect(draft.crowd, padding: const EdgeInsets.only(top: Gap.sm)),
          const V(Gap.xl),
          if (draft.people.isEmpty)
            Text(
              'There is no coach on the team yet. Hire one under People.',
              style: KType.body.tint(k.warn),
            )
          else ...[
            label('Coach'),
            CoachPicker(
              people: draft.people,
              value: slot.trainerId,
              troubleOf: draft.troubleOf,
              onChanged: (id) => draft.set(trainerId: id),
            ),
            Effect(trouble?.long, tone: Tone.warn),
          ],
        ],
      );
    },
  );
}

class _SaveButton extends StatelessWidget {
  const _SaveButton(this.draft);

  final _Draft draft;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: draft,
    builder: (context, _) {
      final old = draft.old;
      final slot = draft.slot;
      final moved =
          old != null &&
          (old.weekday != slot.weekday || old.minute != slot.minute);
      final when =
          '${Fmt.shortWeekday(DateTime(2024, 1, slot.weekday))} ${Fmt.minuteOfDay(slot.minute)}';
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Effect(draft.note, padding: const EdgeInsets.only(bottom: 10)),
          KButton(
            old == null
                ? 'Add on $when'
                : moved
                ? 'Move to $when'
                : 'Save change',
            expand: true,
            haptic: Haptic.medium,
            onPressed: draft.ready ? () => Navigator.pop(context, slot) : null,
          ),
        ],
      );
    },
  );
}
