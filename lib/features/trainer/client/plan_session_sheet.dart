import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import '../clients/face_row.dart';
import '../today/duty.dart';
import '../today/flight.dart';
import '../today/words.dart';

/// A session that was planned in the sheet, and where its button was.
typedef Planned = ({Appointment session, Takeoff from});

/// Plans a one-to-one for the signed-in trainer: who, when and what for.
/// Returns null when it is closed.
///
/// Without a [client] the trainer picks one first. [at] is a time to start from.
Future<Planned?> planSession(
  BuildContext context,
  WidgetRef ref, {
  Person? client,
  DateTime? at,
}) async {
  final gym = ref.read(gymProvider);
  final me = ref.read(meProvider);
  if (me == null) return null;
  final clients = client == null ? gym.clientsOf(me.id) : [client];
  if (clients.isEmpty) {
    KToast.show(
      context,
      'You have no clients yet. The front desk adds them for you.',
      tone: Tone.warn,
    );
    return null;
  }
  final draft = _Draft(gym, me.id, clients, memberId: client?.id, at: at);
  return showKSheet<Planned>(
    context,
    title: client == null
        ? 'Plan a session'
        : 'Plan a session with ${client.firstName}',
    builder: (_) => _PlanForm(draft),
    footer: (_) => _PlanButton(draft),
  );
}

/// What has been chosen so far.
class _Draft extends ChangeNotifier {
  _Draft(
    GymState gym,
    this.trainerId,
    this.clients, {
    this.memberId,
    DateTime? at,
  }) {
    for (final day in daysAhead(now(), 14)) {
      final free = gym.freeTimes(trainerId, day);
      if (free.isNotEmpty) times[day] = free;
    }
    day =
        times.keys.where((d) => at != null && sameDay(d, at)).firstOrNull ??
        times.keys.firstOrNull;
    time = times[day]?.where((t) => t == at).firstOrNull;
  }

  final String trainerId;
  final List<Person> clients;

  /// Free start times by day. Days without any are left out.
  final Map<DateTime, List<DateTime>> times = {};
  String? memberId;
  DateTime? day;
  DateTime? time;
  String focus = '';

  void choose(VoidCallback change) {
    change();
    notifyListeners();
  }
}

class _PlanForm extends ConsumerStatefulWidget {
  const _PlanForm(this.draft);

  final _Draft draft;

  @override
  ConsumerState<_PlanForm> createState() => _PlanFormState();
}

class _PlanFormState extends ConsumerState<_PlanForm> {
  final _focus = TextEditingController();

  _Draft get _draft => widget.draft;

  @override
  void dispose() {
    _focus.dispose();
    _draft.dispose();
    super.dispose();
  }

  /// What this client is likely to work on, so nobody has to type. Long ones
  /// don't fit on a chip.
  List<String> _ideas(GymState gym, String? id) => id == null
      ? const []
      : {
          ?gym.nextWorkout(id)?.day.name,
          for (final a in gym.appointmentsFor(id).reversed)
            if (a.staffId == _draft.trainerId) a.focus,
        }.where((s) => s.isNotEmpty && s.length <= 24).take(3).toList();

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final gym = ref.read(gymProvider);
    return ListenableBuilder(
      listenable: _draft,
      builder: (context, _) {
        final d = _draft;
        final day = d.day;
        if (day == null) {
          return Padding(
            padding: const EdgeInsets.only(bottom: Gap.lg),
            child: Text(
              'You have no free hour in the next two weeks. Add working hours or move something first.',
              style: KType.body.tint(k.muted),
            ),
          );
        }
        final ideas = _ideas(gym, d.memberId);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (d.clients.length > 1) ...[
              FaceRow(
                people: [for (final p in d.clients) p.id],
                chosen: d.memberId ?? '',
                onTap: (id) => d.choose(() => d.memberId = id),
              ),
              const V(Gap.lg),
            ],
            _DayChoice(
              days: d.times.keys.toList(),
              value: day,
              onChanged: (v) => d.choose(() {
                d.day = v;
                d.time = null;
              }),
            ),
            const V(Gap.md),
            Wrap(
              spacing: Gap.sm,
              children: [
                for (final t in d.times[day]!)
                  KChip(
                    Fmt.time(t),
                    selected: t == d.time,
                    onTap: () => d.choose(() => d.time = t),
                  ),
              ],
            ),
            const V(Gap.lg),
            KField(
              label: 'What will you work on?',
              hint: 'Squat technique',
              controller: _focus,
              capitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.done,
              maxLength: 60,
              onChanged: (v) => d.choose(() => d.focus = v),
            ),
            if (ideas.isNotEmpty) ...[
              const V(6),
              Wrap(
                spacing: Gap.sm,
                children: [
                  for (final idea in ideas)
                    KChip(
                      idea,
                      selected: d.focus == idea,
                      onTap: () {
                        _focus.text = idea;
                        d.choose(() => d.focus = idea);
                      },
                    ),
                ],
              ),
            ],
          ],
        );
      },
    );
  }
}

/// The days with free time. Starts out scrolled to the chosen one.
class _DayChoice extends StatefulWidget {
  const _DayChoice({
    required this.days,
    required this.value,
    required this.onChanged,
  });

  final List<DateTime> days;
  final DateTime value;
  final ValueChanged<DateTime> onChanged;

  @override
  State<_DayChoice> createState() => _DayChoiceState();
}

class _DayChoiceState extends State<_DayChoice> {
  late final DateTime _first = widget.value;
  final _chip = GlobalKey();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final chip = _chip.currentContext;
      final box = chip?.findRenderObject();
      if (chip == null || box == null) return;
      // Only this row, not the sheet around it.
      Scrollable.of(chip).position.ensureVisible(box, alignment: .3);
    });
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    clipBehavior: Clip.none,
    child: Row(
      spacing: Gap.sm,
      children: [
        for (final d in widget.days)
          KChip(
            Fmt.day(d),
            key: d == _first ? _chip : null,
            selected: d == widget.value,
            onTap: () => widget.onChanged(d),
          ),
      ],
    ),
  );
}

class _PlanButton extends ConsumerWidget {
  const _PlanButton(this.draft);

  final _Draft draft;

  void _plan(BuildContext context, WidgetRef ref) {
    final member = draft.memberId;
    final time = draft.time;
    if (member == null || time == null) return;
    final box = context.findRenderObject();
    final from = box is RenderBox
        ? box.localToGlobal(box.size.topCenter(Offset.zero))
        : Offset.zero;
    final name = ref.read(gymProvider).person(member).firstName;
    Appointment? made;
    attempt(
      context,
      () => made = ref
          .read(gymProvider.notifier)
          .planAppointment(
            staffId: draft.trainerId,
            memberId: member,
            start: time,
            focus: draft.focus,
          ),
      done: 'Planned. $name has been told',
    );
    if (made case final session?) {
      Navigator.pop<Planned>(context, (
        session: session,
        from: (at: from, scale: 1.3),
      ));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => ListenableBuilder(
    listenable: draft,
    builder: (context, _) {
      if (draft.day == null) {
        return KButton(
          'Close',
          kind: KButtonKind.tonal,
          expand: true,
          onPressed: () => Navigator.pop(context),
        );
      }
      final k = context.k;
      final gym = ref.read(gymProvider);
      final member = draft.memberId;
      final time = draft.time;
      final ready = member != null && time != null;
      final (text, tone) = _terms(gym, member, time);
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            text,
            textAlign: TextAlign.center,
            style: KType.caption.tint(tone.ink(k)),
          ),
          const V(10),
          KButton(
            ready
                ? 'Plan ${Fmt.dayTime(time)}'
                : member == null
                ? 'Pick a client'
                : 'Pick a time',
            expand: true,
            haptic: Haptic.medium,
            onPressed: ready ? () => _plan(context, ref) : null,
          ),
        ],
      );
    },
  );

  /// What the session costs the client, or what is in the way.
  (String, Tone) _terms(GymState gym, String? member, DateTime? time) {
    if (member == null) {
      return ('They get a notice as soon as you plan it.', Tone.neutral);
    }
    final name = gym.person(member).firstName;
    if (time != null) {
      final plan = gym.memberships[member];
      if (plan != null &&
          plan.lastDay.isBefore(time) &&
          (!plan.autoRenew || plan.cancelled)) {
        return (
          plan.lastDay.isBefore(now())
              ? '${whose(name)} plan has ended, so the gate stays closed.'
              : '${whose(name)} plan ends ${dayWords(plan.lastDay)}, before this session.',
          Tone.warn,
        );
      }
      final end = time.add(const Duration(minutes: 60));
      final other = gym
          .bookingsOf(member)
          .where(
            (s) =>
                s.booked.contains(member) &&
                s.start.isBefore(end) &&
                s.end.isAfter(time),
          )
          .firstOrNull;
      if (other != null) {
        return (
          '$name is booked into ${gym.classType(other.typeId).name} at ${Fmt.time(other.start)}.',
          Tone.warn,
        );
      }
      final meeting = gym
          .appointmentsFor(member)
          .where(
            (a) => a.isOpen && a.start.isBefore(end) && a.end.isAfter(time),
          )
          .firstOrNull;
      if (meeting != null) {
        return (
          '$name has a session with ${gym.person(meeting.staffId).firstName} at ${Fmt.time(meeting.start)}.',
          Tone.warn,
        );
      }
    }
    final left = gym.profileOf(member).ptCredits;
    final rate = gym.staff[draft.trainerId]?.sessionRate ?? 0;
    if (left > 0) {
      return (
        left == 1
            ? 'Uses ${whose(name)} last prepaid session.'
            : 'Uses one of ${whose(name)} $left prepaid sessions.',
        Tone.neutral,
      );
    }
    return (
      rate == 0
          ? '$name has no prepaid sessions left.'
          : 'No prepaid sessions left, so ${Fmt.money(rate)} goes on ${whose(name)} bill.',
      Tone.neutral,
    );
  }
}
