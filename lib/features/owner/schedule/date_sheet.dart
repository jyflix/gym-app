import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import '../control/parts.dart';
import 'pickers.dart';
import 'schedule_words.dart';

/// One date of a class: hand it to another coach, or call it off.
Future<void> showDate(BuildContext context, String sessionId) =>
    showKSheet<void>(context, builder: (_) => _DateSheet(sessionId));

class _DateSheet extends ConsumerStatefulWidget {
  const _DateSheet(this.id);

  final String id;

  @override
  ConsumerState<_DateSheet> createState() => _DateSheetState();
}

class _DateSheetState extends ConsumerState<_DateSheet> {
  String? _coach;
  bool _calling = false;

  void _hand(ClassSession s, Person to) {
    final store = ref.read(gymProvider.notifier);
    final before = s.trainerId;
    final ok = attempt(
      context,
      () => store.swapTrainer(s.id, to.id),
      done: '${to.firstName} teaches on ${Fmt.date(s.start)}',
      icon: Ph.handshakeFill,
      action: 'Undo',
      onAction: () {
        try {
          store.swapTrainer(s.id, before);
        } on GymRule {
          // The date went away in the meantime: nothing to take back.
          return;
        }
      },
    );
    if (ok) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final s = ref.watch(gymProvider.select((g) => g.session(widget.id)));
    final g = ref.read(gymProvider);
    if (s == null || !s.isOpenAt(now())) {
      return Text(
        s == null
            ? 'This date is no longer in the timetable.'
            : s.isCancelled
            ? 'This date is cancelled.'
            : 'This class has started.',
        style: KType.body.tint(k.muted),
      );
    }
    final chosen = _coach ?? s.trainerId;
    final who = g.person(chosen);
    final trouble = dateTrouble(g, chosen, s);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          _calling ? 'Cancel ${Fmt.date(s.start)}?' : Fmt.date(s.start),
          style: KType.title.tint(k.ink),
        ),
        const V(4),
        Text(
          '${g.classType(s.typeId).name} at ${Fmt.time(s.start)}, ${s.booked.isEmpty ? 'nobody booked yet' : '${s.booked.length} booked'}',
          style: KType.body.tint(k.muted),
        ),
        const V(Gap.xl),
        SmoothSize(
          child: _calling
              ? _CallOff(
                  session: s,
                  onKeep: () => setState(() => _calling = false),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Who teaches this one?',
                      style: KType.label.tint(k.muted),
                    ),
                    const V(Gap.md),
                    CoachPicker(
                      people: coaches(g, and: s.trainerId),
                      value: chosen,
                      troubleOf: (id) => dateTrouble(g, id, s),
                      onChanged: (id) => setState(() => _coach = id),
                    ),
                    Effect(trouble?.long, tone: Tone.warn),
                    const V(Gap.xl),
                    KButton(
                      chosen == s.trainerId
                          ? 'Pick another coach'
                          : 'Hand it to ${who.firstName}',
                      expand: true,
                      haptic: Haptic.medium,
                      onPressed: chosen == s.trainerId
                          ? null
                          : () => _hand(s, who),
                    ),
                    const V(Gap.sm),
                    KButton(
                      'Cancel this date',
                      kind: KButtonKind.ghost,
                      expand: true,
                      onPressed: () => setState(() => _calling = true),
                    ),
                  ],
                ),
        ),
      ],
    );
  }
}

/// Why a class is called off. The people who booked read it.
enum _Reason {
  ill('Coach is ill', 'The coach is ill.'),
  room('Room is closed', 'The room is closed.'),
  holiday('Holiday', 'The club is on holiday.'),
  few('Too few people', 'Too few people signed up.'),
  other('Something else', '');

  const _Reason(this.label, this.text);

  final String label;
  final String text;
}

class _CallOff extends ConsumerStatefulWidget {
  const _CallOff({required this.session, required this.onKeep});

  final ClassSession session;
  final VoidCallback onKeep;

  @override
  ConsumerState<_CallOff> createState() => _CallOffState();
}

class _CallOffState extends ConsumerState<_CallOff> {
  _Reason? _reason;
  final _own = TextEditingController();

  String get _text =>
      _reason == _Reason.other ? _own.text.trim() : _reason?.text ?? '';

  @override
  void dispose() {
    _own.dispose();
    super.dispose();
  }

  void _cancel() {
    final s = widget.session;
    final n = s.booked.length + s.waitlist.length;
    final ok = attempt(
      context,
      () => ref.read(gymProvider.notifier).cancelClass(s.id, _text),
      done: n == 0
          ? '${Fmt.date(s.start)} is cancelled'
          : '${Fmt.date(s.start)} is cancelled. ${Fmt.count(n, 'person', 'people')} told',
      icon: Ph.calendarXFill,
    );
    if (ok) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final n = widget.session.booked.length + widget.session.waitlist.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          n == 0
              ? 'Only the coach gets a notice. It can\'t be undone.'
              : '${Fmt.count(n, 'person', 'people')} and the coach read your reason. It can\'t be undone.',
          style: KType.body.tint(k.ink),
        ),
        const V(Gap.md),
        Wrap(
          spacing: Gap.sm,
          runSpacing: Gap.sm,
          children: [
            for (final r in _Reason.values)
              KChip(
                r.label,
                selected: r == _reason,
                onTap: () => setState(() => _reason = r),
              ),
          ],
        ),
        SmoothSize(
          child: _reason == _Reason.other
              ? Padding(
                  padding: const EdgeInsets.only(top: Gap.md),
                  child: KField(
                    label: 'Reason',
                    controller: _own,
                    maxLength: 90,
                    capitalization: TextCapitalization.sentences,
                    onChanged: (_) => setState(() {}),
                  ),
                )
              : const SizedBox(width: double.infinity),
        ),
        const V(Gap.xl),
        KButton(
          _text.isEmpty ? 'Pick a reason' : 'Cancel this date',
          kind: KButtonKind.danger,
          expand: true,
          haptic: Haptic.medium,
          onPressed: _text.isEmpty ? null : _cancel,
        ),
        const V(Gap.sm),
        KButton(
          'Keep it',
          kind: KButtonKind.tonal,
          expand: true,
          onPressed: widget.onKeep,
        ),
      ],
    );
  }
}
