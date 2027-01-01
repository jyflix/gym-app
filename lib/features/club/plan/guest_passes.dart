import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';

/// Guest passes, and the friends who are coming along. Hidden for plans without
/// any.
class GuestPasses extends ConsumerWidget {
  const GuestPasses({super.key, required this.membership});

  final Membership membership;

  Future<void> _invite(BuildContext context, WidgetRef ref) async {
    final info = ref.read(gymProvider).info;
    final friend = await showKSheet<_Friend>(
      context,
      title: 'Who comes along?',
      subtitle: 'The front desk puts them on the list. It is free for them.',
      builder: (_) => _FriendForm(info: info),
    );
    if (friend == null || !context.mounted) return;
    attempt(
      context,
      () => ref
          .read(gymProvider.notifier)
          .inviteFriend(name: friend.name, phone: friend.phone, at: friend.at),
      done: '${Fmt.firstName(friend.name)} is on the list',
      icon: Ph.ticketFill,
    );
  }

  Future<void> _drop(BuildContext context, WidgetRef ref, Lead guest) async {
    final name = guest.firstName;
    final sure = await confirmSheet(
      context,
      title: '$name can\'t make it?',
      body: 'They come off the list and you get the pass back.',
      confirm: 'Take $name off',
      cancel: 'Keep it',
    );
    if (!sure || !context.mounted) return;
    attempt(
      context,
      () => ref.read(gymProvider.notifier).cancelInvite(guest.id),
      done: 'You have the pass back',
      icon: Ph.ticketFill,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    final left = membership.guestPassesLeft;
    ref.watch(gymProvider.select((g) => g.leads));
    final gym = ref.read(gymProvider);
    final guests = gym.guestsOf(membership.memberId);
    final had = gym.planById(membership.planId)?.guestPasses ?? 0;
    if (left == 0 && guests.isEmpty && had == 0) return const SizedBox.shrink();
    return Section(
      title: 'Bring a friend',
      child: KCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _PassRoll(left: left, of: math.max(had, left)),
            const V(14),
            Text(
              left == 0
                  ? 'You have used them all. New ones come with your next plan.'
                  : '${Fmt.count(left, 'guest pass', 'guest passes')} left. Free for them, and 200 points for you if they join.',
              style: KType.body.tint(k.muted),
            ),
            for (final g in guests) ...[
              const V(14),
              Row(
                children: [
                  const PlateMark(icon: Ph.userFill, size: 40),
                  const H(Gap.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          g.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: KType.strong.tint(k.ink),
                        ),
                        Text(
                          Fmt.dayTime(g.trialAt!),
                          style: KType.caption.tint(k.muted),
                        ),
                      ],
                    ),
                  ),
                  KIconButton(
                    Ph.x,
                    label: 'Take ${g.firstName} off the list',
                    onPressed: () => _drop(context, ref, g),
                  ),
                ],
              ),
            ],
            if (left > 0) ...[
              const V(Gap.lg),
              KButton(
                'Put a friend on the list',
                kind: KButtonKind.tonal,
                expand: true,
                onPressed: membership.stateAt(now()).canEnter
                    ? () => _invite(context, ref)
                    : null,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// The passes as a roll of tickets. One that is used tears off and drops.
class _PassRoll extends StatelessWidget {
  const _PassRoll({required this.left, required this.of});

  final int left;
  final int of;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final accent = k.accent;
    return Semantics(
      label: Fmt.count(left, 'guest pass', 'guest passes'),
      child: SpringBuilder(
        from: 0,
        to: left.toDouble(),
        mass: Mass.kg15,
        builder: (context, v, _) => CustomPaint(
          size: const Size(double.infinity, 56),
          painter: _RollPainter(
            left: v,
            of: of,
            color: accent,
            ink: k.onAccent,
            empty: k.line,
            style: KType.figure,
          ),
        ),
      ),
    );
  }
}

class _RollPainter extends CustomPainter {
  _RollPainter({
    required this.left,
    required this.of,
    required this.color,
    required this.ink,
    required this.empty,
    required this.style,
  });

  final double left;
  final int of;
  final Color color;
  final Color ink;
  final Color empty;
  final TextStyle style;

  @override
  void paint(Canvas canvas, Size size) {
    final n = math.max(1, of);
    final w = math.min(92.0, size.width / n);
    final h = math.min(size.height, w * .64);
    final shape = _ticket(Size(w, h));
    final plusOne = TextPainter(
      text: TextSpan(text: '+1', style: style.size(h * .44).tint(ink)),
      textDirection: TextDirection.ltr,
    )..layout();
    for (var i = 0; i < n; i++) {
      // 1 hangs on the roll, 0 is gone.
      final on = (left - i).clamp(0.0, 1.0);
      final at = Offset(w * i, 0);
      if (on < 1) {
        canvas.drawPath(
          shape.shift(at),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5
            ..color = empty.withValues(alpha: empty.a * (1 - on)),
        );
      }
      if (on == 0) continue;
      final off = 1 - on;
      canvas
        ..save()
        ..translate(at.dx + w / 2 + 34 * off, h / 2 + 58 * off * off)
        ..rotate(.7 * off)
        ..translate(-w / 2, -h / 2)
        ..drawPath(shape, Paint()..color = color.withValues(alpha: on));
      if (on > .5) {
        plusOne.paint(
          canvas,
          Offset((w - plusOne.width) / 2, (h - plusOne.height) / 2),
        );
      }
      canvas.restore();
    }
    plusOne.dispose();
  }

  /// A ticket with half a hole on both sides, where it hangs on to the next.
  static Path _ticket(Size s) {
    const r = Radius.circular(9);
    final hole = s.height * .11;
    final paper = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(1.5, 1, s.width - 3, s.height - 2),
          r,
        ),
      );
    final holes = Path();
    for (final x in [1.5, s.width - 1.5]) {
      holes.addOval(
        Rect.fromCircle(center: Offset(x, s.height / 2), radius: hole),
      );
    }
    return Path.combine(PathOperation.difference, paper, holes);
  }

  @override
  bool shouldRepaint(_RollPainter old) =>
      old.left != left ||
      old.of != of ||
      old.color != color ||
      old.empty != empty;
}

typedef _Friend = ({String name, String phone, DateTime at});

class _FriendForm extends StatefulWidget {
  const _FriendForm({required this.info});

  final GymInfo info;

  @override
  State<_FriendForm> createState() => _FriendFormState();
}

class _FriendFormState extends State<_FriendForm> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  late DateTime _day = _days.first;
  late int _hour = _hours.contains(18) ? 18 : _hours.first;

  /// The next seven days on which someone is at the desk for long enough.
  late final List<DateTime> _days = [
    for (var i = 0; i < 8; i++)
      if (_hoursOn(_today.add(Duration(days: i, hours: 12))).isNotEmpty)
        dayOf(_today.add(Duration(days: i, hours: 12))),
  ];

  static DateTime get _today => dayOf(now());

  List<int> get _hours => _hoursOn(_day);

  /// Full hours with someone at the desk that are still ahead.
  List<int> _hoursOn(DateTime day) {
    final GymInfo(:staffedFrom, :staffedTo) = widget.info;
    final (from, to) = staffedTo > staffedFrom
        ? (staffedFrom, staffedTo)
        : (480, 1260);
    return [
      for (var h = (from / 60).ceil(); h * 60 < to; h++)
        if (DateTime(day.year, day.month, day.day, h).isAfter(now())) h,
    ];
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  void _pick(DateTime day) => setState(() {
    _day = day;
    if (!_hours.contains(_hour)) _hour = _hours.first;
  });

  void _send() => Navigator.pop<_Friend>(context, (
    name: _name.text.trim(),
    phone: _phone.text.trim(),
    at: DateTime(_day.year, _day.month, _day.day, _hour),
  ));

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      KField(
        label: 'Name',
        controller: _name,
        autofocus: true,
        capitalization: TextCapitalization.words,
        keyboardType: TextInputType.name,
        onChanged: (_) => setState(() {}),
      ),
      const V(14),
      KField(
        label: 'Phone, if you like',
        controller: _phone,
        keyboardType: TextInputType.phone,
        textInputAction: TextInputAction.done,
      ),
      const V(18),
      ChipBar<DateTime>(
        padding: EdgeInsets.zero,
        options: _days,
        value: _day,
        labelOf: Fmt.day,
        onChanged: _pick,
      ),
      ChipBar<int>(
        padding: EdgeInsets.zero,
        options: _hours,
        value: _hour,
        labelOf: (h) => Fmt.time(DateTime(2024, 1, 1, h)),
        onChanged: (h) => setState(() => _hour = h),
      ),
      const V(Gap.lg),
      KButton(
        'Put them on the list',
        expand: true,
        onPressed: _name.text.trim().isEmpty ? null : _send,
      ),
    ],
  );
}
