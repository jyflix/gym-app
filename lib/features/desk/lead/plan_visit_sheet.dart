import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import '../leads/lead_words.dart';
import 'lead_moves.dart';

/// Asks when someone comes for the first time: a tour at a full hour, or a class
/// with free spots. Returns whether a visit was planned.
Future<bool> planFirstVisit(
  BuildContext context,
  WidgetRef ref,
  Lead lead,
) async {
  final draft = _Draft(ref.read(gymProvider), lead);
  final done = await showKSheet<bool>(
    context,
    title: 'When does ${firstNameOf(lead)} come by?',
    builder: (_) => _VisitForm(draft),
    footer: (_) => _PlanButton(draft),
  );
  return done ?? false;
}

enum _Kind {
  tour('A tour'),
  klass('A class');

  const _Kind(this.label);

  final String label;
}

/// What has been chosen so far.
class _Draft extends ChangeNotifier {
  _Draft(this.gym, this.lead) {
    final t = now();
    days = [
      for (var i = 0; i < 8; i++)
        if (DateTime(t.year, t.month, t.day + i) case final d
            when hoursOf(d).isNotEmpty || classesOf(d).isNotEmpty)
          d,
    ];
    final planned = lead.trialAt;
    final old = trialClass(gym, lead);
    day =
        days.where((d) => planned != null && sameDay(d, planned)).firstOrNull ??
        days.firstOrNull;
    if (planned == null || planned.isBefore(t)) return;
    if (old != null && old.isOpenAt(t)) {
      kind = _Kind.klass;
      session = old;
    } else {
      time = planned;
    }
  }

  final GymState gym;
  final Lead lead;
  late final List<DateTime> days;
  DateTime? day;
  _Kind kind = _Kind.tour;
  DateTime? time;
  ClassSession? session;

  /// When they would come, once that is clear.
  DateTime? get at => kind == _Kind.tour ? time : session?.start;

  /// Full hours on [day] with someone at the desk for the whole visit.
  List<DateTime> hoursOf(DateTime day) => [
    for (
      var h = (gym.info.staffedFrom / 60).ceil();
      (h + 1) * 60 <= gym.info.staffedTo;
      h++
    )
      if (DateTime(day.year, day.month, day.day, h) case final t
          when t.isAfter(now()))
        t,
  ];

  /// Classes on [day] with room for one more.
  List<ClassSession> classesOf(DateTime day) => [
    for (final s in gym.sessionsOn(day))
      if (s.isOpenAt(now()) && (!s.isFull || s.booked.contains(lead.personId)))
        s,
  ];

  void choose(VoidCallback change) {
    change();
    notifyListeners();
  }
}

class _VisitForm extends StatefulWidget {
  const _VisitForm(this.draft);

  final _Draft draft;

  @override
  State<_VisitForm> createState() => _VisitFormState();
}

class _VisitFormState extends State<_VisitForm> {
  @override
  void dispose() {
    widget.draft.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.draft,
    builder: (context, _) {
      final d = widget.draft;
      final day = d.day;
      if (day == null) {
        return Text(
          'Nobody is at the desk in the next days. Change the opening hours first.',
          style: KType.body.tint(context.k.muted),
        );
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          KSegmented<_Kind>(
            options: _Kind.values,
            value: d.kind,
            labelOf: (v) => v.label,
            onChanged: (v) => d.choose(() => d.kind = v),
          ),
          const V(Gap.md),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            child: Row(
              spacing: Gap.sm,
              children: [
                for (final v in d.days)
                  KChip(
                    Fmt.day(v),
                    selected: v == day,
                    onTap: () => d.choose(() {
                      d.day = v;
                      d.session = null;
                      final hour = d.time?.hour;
                      d.time = d
                          .hoursOf(v)
                          .where((t) => t.hour == hour)
                          .firstOrNull;
                    }),
                  ),
              ],
            ),
          ),
          const V(Gap.md),
          AnimatedSize(
            duration: Motion.base,
            curve: Motion.move,
            alignment: Alignment.topCenter,
            child: switch (d.kind) {
              _Kind.tour => _Hours(d, day),
              _Kind.klass => _Classes(d, day),
            },
          ),
        ],
      );
    },
  );
}

class _Hours extends StatelessWidget {
  const _Hours(this.draft, this.day);

  final _Draft draft;
  final DateTime day;

  @override
  Widget build(BuildContext context) {
    final hours = draft.hoursOf(day);
    if (hours.isEmpty) {
      return const _Nothing('The desk closes soon. Pick another day.');
    }
    return Wrap(
      spacing: Gap.sm,
      children: [
        for (final t in hours)
          KChip(
            Fmt.time(t),
            selected: t == draft.time,
            onTap: () => draft.choose(() => draft.time = t),
          ),
      ],
    );
  }
}

class _Classes extends StatelessWidget {
  const _Classes(this.draft, this.day);

  final _Draft draft;
  final DateTime day;

  @override
  Widget build(BuildContext context) {
    final gym = draft.gym;
    final classes = draft.classesOf(day);
    if (classes.isEmpty) {
      return _Nothing('No class with a free spot. Pick another day.');
    }
    return KGroup(
      children: [
        for (final s in classes)
          KRow(
            title: gym.classType(s.typeId).name,
            subtitle: [
              Fmt.time(s.start),
              'with ${gym.person(s.trainerId).firstName},',
              Fmt.count(s.spotsLeft, 'spot'),
              'left',
            ].join(' '),
            trailing: _Dot(on: s.id == draft.session?.id),
            onTap: () => draft.choose(() => draft.session = s),
          ),
      ],
    );
  }
}

class _Nothing extends StatelessWidget {
  const _Nothing(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: Gap.lg),
    child: Text(text, style: KType.body.tint(context.k.muted)),
  );
}

/// Shows which row is picked.
class _Dot extends StatelessWidget {
  const _Dot({required this.on});

  final bool on;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return SpringBuilder(
      to: on ? 1 : 0,
      mass: Mass.kg1,
      builder: (context, v, _) => Container(
        width: 26,
        height: 26,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            width: 2,
            color: Color.lerp(k.line, k.accentInk, v.clamp(0, 1))!,
          ),
        ),
        child: Transform.scale(
          scale: v.clamp(0, 1.3),
          child: Container(
            width: 14,
            height: 14,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: k.accentInk,
            ),
          ),
        ),
      ),
    );
  }
}

class _PlanButton extends ConsumerWidget {
  const _PlanButton(this.draft);

  final _Draft draft;

  void _plan(BuildContext context, WidgetRef ref) {
    final at = draft.at;
    if (at == null) return;
    final ok = attempt(
      context,
      () => saveVisit(
        ref,
        draft.lead.id,
        at,
        classId: draft.kind == _Kind.klass ? draft.session?.id : null,
      ),
      done: '${firstNameOf(draft.lead)} comes ${onDay(at)} at ${Fmt.time(at)}',
      icon: Ph.calendarCheckFill,
    );
    if (ok) Navigator.pop(context, true);
  }

  static String _dayName(DateTime d) =>
      daysBetween(now(), d) <= 1 ? Fmt.day(d).toLowerCase() : Fmt.day(d);

  @override
  Widget build(BuildContext context, WidgetRef ref) => ListenableBuilder(
    listenable: draft,
    builder: (context, _) {
      final at = draft.at;
      final name = firstNameOf(draft.lead);
      final account = draft.gym.personOrNull(draft.lead.personId) != null;
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            account
                ? '$name gets a notice in the app.'
                : draft.kind == _Kind.klass
                ? 'Without an account we can\'t hold the spot. Tell $name to come early.'
                : 'The first visit is free and takes about an hour.',
            textAlign: TextAlign.center,
            style: KType.caption.tint(context.k.muted),
          ),
          const V(10),
          KButton(
            at == null
                ? (draft.kind == _Kind.tour ? 'Pick a time' : 'Pick a class')
                : 'Plan it for ${_dayName(at)}, ${Fmt.time(at)}',
            expand: true,
            haptic: Haptic.medium,
            onPressed: at == null ? null : () => _plan(context, ref),
          ),
        ],
      );
    },
  );
}
