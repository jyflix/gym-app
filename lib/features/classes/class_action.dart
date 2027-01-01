import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'booking.dart';
import 'class_kind.dart';
import 'class_words.dart';
import 'free_class.dart';
import 'stamped_ticket.dart';

/// The one thing to do with a class right now: get a spot, give it back, or
/// look at the next one. Booking prints a ticket in place of the button.
class ClassAction extends ConsumerWidget {
  const ClassAction({
    super.key,
    required this.session,
    required this.type,
    required this.me,
    required this.spot,
  });

  final ClassSession session;
  final ClassType type;
  final Person me;
  final Spot spot;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = session;
    final child = switch (spot) {
      Spot.open => _Ask(
        key: const ValueKey('ask'),
        note: me.role == Role.guest ? _freeNote(ref) : null,
        label: 'Book a spot',
        onPressed: () => bookSpot(context, ref, s),
      ),
      Spot.full => _Ask(
        key: const ValueKey('ask'),
        note: s.waitlist.isEmpty
            ? 'Full. You would be first in line.'
            : 'Full, with ${Fmt.count(s.waitlist.length, 'person', 'people')} in line.',
        label: 'Join the waiting list',
        onPressed: () => bookSpot(context, ref, s),
      ),
      Spot.booked || Spot.waiting => _Held(
        key: const ValueKey('held'),
        session: s,
        place: spot == Spot.waiting ? s.waitlist.indexOf(me.id) + 1 : null,
        onGiveBack: () => giveSpotBack(context, ref, s),
      ),
      Spot.started || Spot.over || Spot.cancelled => _Next(
        key: const ValueKey('next'),
        note: switch (spot) {
          Spot.started when s.booked.contains(me.id) =>
            'You are in. On until ${Fmt.time(s.end)}.',
          Spot.started => 'On now, until ${Fmt.time(s.end)}.',
          _ => null,
        },
        next: nextClass(
          ref.read(gymProvider),
          me.id,
          from: now(),
          typeId: type.id,
        ),
      ),
    };
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 380),
      reverseDuration: const Duration(milliseconds: 120),
      transitionBuilder: (child, a) => FadeTransition(
        opacity: a.drive(CurveTween(curve: const Interval(0, .4))),
        child: SlideTransition(
          position: a.drive(
            Tween(
              begin: const Offset(0, .7),
              end: Offset.zero,
            ).chain(CurveTween(curve: const Cubic(.2, 1.15, .4, 1))),
          ),
          child: child,
        ),
      ),
      layoutBuilder: (child, old) =>
          Stack(alignment: Alignment.bottomCenter, children: [...old, ?child]),
      child: child,
    );
  }

  String? _freeNote(WidgetRef ref) =>
      ref.watch(gymProvider.select((g) => freeClassLeft(g, me.id)))
      ? 'Free for you. No plan, no payment.'
      : null;
}

/// What to know about the button above it.
class _Note extends StatelessWidget {
  const _Note(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 9),
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: KType.caption.weight(560).tint(context.k.muted),
    ),
  );
}

class _Ask extends StatelessWidget {
  const _Ask({
    super.key,
    required this.label,
    required this.onPressed,
    this.note,
  });

  final String label;
  final String? note;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      KButton(label, expand: true, onPressed: onPressed),
      if (note != null) _Note(note!),
    ],
  );
}

/// The ticket of someone who is in, or in line.
class _Held extends StatefulWidget {
  const _Held({
    super.key,
    required this.session,
    required this.place,
    required this.onGiveBack,
  });

  final ClassSession session;

  /// Place in line, from 1. Null with a spot.
  final int? place;
  final VoidCallback onGiveBack;

  @override
  State<_Held> createState() => _HeldState();
}

class _HeldState extends State<_Held> {
  /// The ticket comes out blank and is stamped once it is there.
  late bool _stamped;
  Timer? _wait;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final route = ModalRoute.of(context)?.animation;
    final fresh =
        !Motion.reduced(context) && (route == null || route.isCompleted);
    _stamped = !fresh;
    if (fresh) {
      _wait = Timer(const Duration(milliseconds: 260), () {
        if (mounted) setState(() => _stamped = true);
      });
    }
  }

  @override
  void dispose() {
    _wait?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final place = widget.place;
    return StampedTicket(
      stubColor: k.accentSoft,
      face: const SizedBox.shrink(),
      stamp: !_stamped
          ? null
          : place == null
          ? const TicketStamp('Booked')
          : TicketStamp('in line', mark: ordinal(place), bold: false),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 62),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        place == null ? 'You are in' : 'You are in line',
                        style: KType.heading.size(18).tint(k.ink),
                      ),
                    ),
                    const V(2),
                    Text(
                      place == null
                          ? Fmt.dayTime(widget.session.start)
                          : 'We tell you when a spot opens',
                      style: KType.caption.tint(k.muted),
                    ),
                  ],
                ),
              ),
              KButton(
                place == null ? 'Cancel' : 'Leave',
                kind: KButtonKind.ghost,
                size: KButtonSize.medium,
                onPressed: widget.onGiveBack,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// This one has gone. Points to the next of its kind.
class _Next extends StatelessWidget {
  const _Next({super.key, required this.note, required this.next});

  final String? note;
  final ClassSession? next;

  @override
  Widget build(BuildContext context) {
    final n = next;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        KButton(
          n == null ? 'See all classes' : 'Next one: ${atTime(n.start)}',
          kind: KButtonKind.tonal,
          expand: true,
          onPressed: () => n == null
              ? Navigator.maybePop(context)
              : context.pushReplacement('/class/${n.id}'),
        ),
        if (note != null) _Note(note!),
      ],
    );
  }
}
