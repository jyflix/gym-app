import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';

/// Books a class for someone, or takes them off one again.
Future<void> bookFor(BuildContext context, Person who) => showKSheet<void>(
  context,
  title: 'Classes for ${who.firstName}',
  builder: (_) => _Classes(who: who),
);

/// Puts [who] on the list of [session] and says how that went. Returns whether
/// it worked.
bool addToClass(
  BuildContext context,
  WidgetRef ref,
  Person who,
  ClassSession session,
) {
  final store = ref.read(gymProvider.notifier);
  final BookingResult result;
  try {
    result = store.bookClass(session.id, memberId: who.id);
  } on GymRule catch (rule) {
    KToast.show(
      context,
      rule.message,
      tone: Tone.warn,
      stay: const Duration(milliseconds: 4200),
    );
    return false;
  }
  final inLine = result == BookingResult.waitlisted;
  KToast.show(
    context,
    inLine
        ? '${who.firstName} is number ${session.waitlist.length + 1} in line'
        : '${who.firstName} has a spot',
    icon: inLine ? Ph.hourglassMediumFill : Ph.ticketFill,
  );
  return true;
}

class _Classes extends ConsumerStatefulWidget {
  const _Classes({required this.who});

  final Person who;

  @override
  ConsumerState<_Classes> createState() => _ClassesState();
}

class _ClassesState extends ConsumerState<_Classes> {
  late DateTime _day = _days.first;

  /// The days of the coming week that still have a class to join.
  List<DateTime> get _days {
    final gym = ref.read(gymProvider);
    final t = now();
    final days = [
      for (var i = 0; i < 7; i++) DateTime(t.year, t.month, t.day + i),
    ];
    final open = [
      for (final d in days)
        if (gym.sessionsOn(d).any((s) => s.isOpenAt(t))) d,
    ];
    return open.isEmpty ? [dayOf(t)] : open;
  }

  void _off(ClassSession s) => attempt(
    context,
    () => ref
        .read(gymProvider.notifier)
        .cancelBooking(s.id, memberId: widget.who.id),
    done: '${widget.who.firstName} is off the list',
  );

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    ref.watch(gymProvider.select((g) => g.sessions));
    final gym = ref.read(gymProvider);
    final id = widget.who.id;
    final open = [
      for (final s in gym.sessionsOn(_day))
        if (s.isOpenAt(now())) s,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: MediaQuery.textScalerOf(context).scale(20) + 32,
          child: OverflowBox(
            maxWidth: MediaQuery.sizeOf(context).width.clamp(0, 560),
            child: ChipBar<DateTime>(
              options: _days,
              value: _day,
              labelOf: Fmt.day,
              onChanged: (d) => setState(() => _day = d),
            ),
          ),
        ),
        const V(Gap.md),
        if (open.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: Gap.xl),
            child: Text(
              'No class is left to book this week.',
              textAlign: TextAlign.center,
              style: KType.body.tint(k.muted),
            ),
          )
        else
          KGroup(
            children: [
              for (final s in open)
                _ClassRow(
                  session: s,
                  name: gym.classType(s.typeId).name,
                  coach: gym.person(s.trainerId).firstName,
                  booked: s.booked.contains(id),
                  waiting: s.waitlist.contains(id),
                  onBook: () => addToClass(context, ref, widget.who, s),
                  onOff: () => _off(s),
                ),
            ],
          ),
      ],
    );
  }
}

class _ClassRow extends StatelessWidget {
  const _ClassRow({
    required this.session,
    required this.name,
    required this.coach,
    required this.booked,
    required this.waiting,
    required this.onBook,
    required this.onOff,
  });

  final ClassSession session;
  final String name;
  final String coach;
  final bool booked;
  final bool waiting;
  final VoidCallback onBook;
  final VoidCallback onOff;

  @override
  Widget build(BuildContext context) {
    final on = booked || waiting;
    return KRow(
      title: '${Fmt.time(session.start)}, $name',
      subtitle: switch (on) {
        true when waiting => 'In line with $coach',
        true => 'Has a spot with $coach',
        _ when session.isFull =>
          'With $coach, full, ${session.waitlist.length} in line',
        _ => 'With $coach, ${Fmt.count(session.spotsLeft, 'spot')} left',
      },
      subtitleTone: on ? Tone.good : null,
      trailing: KButton(
        on
            ? 'Take off'
            : session.isFull
            ? 'Get in line'
            : 'Book',
        size: KButtonSize.small,
        kind: on || session.isFull ? KButtonKind.tonal : KButtonKind.filled,
        onPressed: on ? onOff : onBook,
      ),
    );
  }
}
