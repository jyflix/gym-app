import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../core/widgets/avatar.dart';
import '../../../data/data.dart';
import '../client/program_sheet.dart';
import '../today/words.dart';
import 'client_board.dart';
import 'client_row.dart';

/// The client who needs the trainer most, as a plate with their name cast into
/// it. Once they are taken care of, the next plate rolls in.
class FirstInLine extends ConsumerWidget {
  const FirstInLine({
    super.key,
    required this.client,
    required this.more,
    required this.onLater,
    required this.onlyOne,
  });

  final Glance client;

  /// Their face is nowhere else on this screen, so it can carry over to the
  /// next one.
  final bool onlyOne;

  /// Whether someone else is waiting behind them.
  final bool more;
  final VoidCallback onLater;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    final c = client;
    final name = c.who.firstName;
    final writes = ref.watch(canProvider(Permission.writePrograms));
    final program =
        writes && (c.need == Need.noProgram || c.need == Need.finished);
    return Padding(
      padding: KScreen.pagePadding(context).copyWith(top: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Front(
            client: c,
            size: MediaQuery.sizeOf(context).width < 360 ? 128 : 158,
            onlyOne: onlyOne,
          ),
          const V(Gap.xl),
          Row(
            children: [
              Expanded(
                child: KButton(
                  program ? 'Pick a programme' : 'Write to $name',
                  kind: KButtonKind.floor,
                  expand: true,
                  onPressed: () => program
                      ? giveProgram(context, ref, c.who)
                      : context.push('/chat/${c.who.id}'),
                ),
              ),
              if (more) ...[
                const H(10),
                KIconButton(
                  Ph.arrowRight,
                  label: 'Later, show who is next',
                  size: 56,
                  color: k.onFloor,
                  background: k.floorRaised,
                  onPressed: onLater,
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

/// The plate in front and what is going on with them. When the person changes
/// it rolls off to the left and the next one rolls in from the right, turning
/// exactly as far as it travels. It leaves the words behind as it passes.
class _Front extends StatefulWidget {
  const _Front({
    required this.client,
    required this.size,
    required this.onlyOne,
  });

  final Glance client;
  final double size;
  final bool onlyOne;

  @override
  State<_Front> createState() => _FrontState();
}

class _FrontState extends State<_Front> with SingleTickerProviderStateMixin {
  /// 0 while the plate is off to the right, 1 when it stands in place.
  late final AnimationController _roll = AnimationController.unbounded(
    vsync: this,
    value: 0,
  );
  Glance? _leaving;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _in();
  }

  @override
  void didUpdateWidget(_Front old) {
    super.didUpdateWidget(old);
    if (old.client.who.id == widget.client.who.id) return;
    _leaving = old.client;
    _roll.value = 0;
    _in();
  }

  void _in() {
    if (Motion.reduced(context)) {
      _roll.value = 1;
      _leaving = null;
      return;
    }
    _roll.springTo(1, mass: Mass.kg25).whenComplete(() {
      if (mounted && _leaving != null) setState(() => _leaving = null);
    });
  }

  @override
  void dispose() {
    _roll.dispose();
    super.dispose();
  }

  Widget _plate(Glance c, double x, {bool carries = false}) {
    final size = widget.size;
    final face = size * .47;
    return Transform.translate(
      offset: Offset(x, 0),
      child: PlateDisc(
        plate: context.k.plate,
        size: size,
        top: c.who.firstName.toUpperCase(),
        bottom: switch (c.need) {
          Need.quiet => 'QUIET',
          Need.ended => 'NO PLAN',
          Need.ending => 'PLAN ENDS',
          Need.noProgram => 'NEW',
          Need.finished => 'FINISHED',
          null => 'ON TRACK',
        },
        turn: x / (math.pi * size),
        child: carries
            ? ClientFace(who: c.who, size: face)
            : PersonAvatar(look: c.who.look, size: face),
      ),
    );
  }

  void _open() => context.push('/trainer/client/${widget.client.who.id}');

  @override
  Widget build(BuildContext context) {
    final travel = MediaQuery.sizeOf(context).width;
    final size = widget.size;
    final beside = size + 18;
    return AnimatedBuilder(
      animation: _roll,
      builder: (context, words) {
        final v = _roll.value;
        final x = travel * (1 - v);
        return Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.centerLeft,
          children: [
            if (_leaving case final gone?)
              Positioned(
                left: beside,
                right: 0,
                child: Opacity(
                  opacity: (1 - v * 3).clamp(0, 1),
                  child: _Words(client: gone),
                ),
              ),
            ClipRect(clipper: _Passed(x + size / 2), child: words),
            Semantics(
              button: true,
              label: 'Open ${widget.client.who.name}',
              onTap: _open,
              excludeSemantics: true,
              child: GestureDetector(
                onTap: () {
                  Haptics.fire(Haptic.light);
                  _open();
                },
                child: SizedBox.square(
                  dimension: size,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      if (_leaving case final gone?)
                        _plate(gone, -travel * v.clamp(0, 2)),
                      _plate(widget.client, x, carries: widget.onlyOne),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
      child: Padding(
        padding: EdgeInsets.only(left: beside),
        child: _Words(client: widget.client),
      ),
    );
  }
}

/// What is going on with them, and when you meet.
class _Words extends StatelessWidget {
  const _Words({required this.client});

  final Glance client;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final c = client;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(needSentence(c), style: KType.title.tint(k.onFloor)),
        const V(7),
        Text(
          [
            if (c.inside) 'In the club now.',
            c.next == null
                ? 'No session planned.'
                : 'You meet ${whenWords(c.next!)}.',
          ].join(' '),
          style: KType.caption.size(14).tint(k.onFloorMuted),
        ),
      ],
    );
  }
}

/// Everything the plate has already rolled over: right of its middle, [from].
class _Passed extends CustomClipper<Rect> {
  const _Passed(this.from);

  final double from;

  @override
  Rect getClip(Size size) => Rect.fromLTRB(
    from.clamp(0, size.width + 40),
    -40,
    size.width + 40,
    size.height + 40,
  );

  @override
  bool shouldReclip(_Passed old) => old.from != from;
}
