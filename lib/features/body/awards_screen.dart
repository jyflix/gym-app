import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/actions.dart';
import '../../app/new_day.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'award_art.dart';
import 'award_coin.dart';

/// The wall: what you earned hangs in full colour, the rest are empty pins.
/// Tap one to take it in your hand.
class AwardsScreen extends ConsumerStatefulWidget {
  const AwardsScreen({super.key, this.fresh = const {}});

  /// Awards that were earned a moment ago. They are hung up while you watch.
  final Set<Award> fresh;

  @override
  ConsumerState<AwardsScreen> createState() => _AwardsScreenState();
}

class _AwardsScreenState extends ConsumerState<AwardsScreen> with NewDay {
  /// Plates that someone is holding right now.
  Award? _inHand;

  late Set<Award> _fresh = widget.fresh;

  String get _me => ref.read(sessionProvider).personId ?? '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _hangNew());
  }

  /// Some rules are met without a workout, like a full week of food. Hang those
  /// up now.
  void _hangNew() {
    if (!mounted) return;
    var earned = const <Award>[];
    attempt(
      context,
      () =>
          earned = ref.read(gymProvider.notifier).checkAwards(_me, quiet: true),
    );
    if (earned.isEmpty || !mounted) return;
    setState(() => _fresh = {..._fresh, ...earned});
  }

  Future<void> _take(Award award, Rect from, DateTime? earned) async {
    setState(() => _inHand = award);
    await showAward(
      context,
      award: award,
      from: from,
      earned: earned,
      progress: progressOf(ref.read(gymProvider), _me, award),
    );
    if (mounted) setState(() => _inHand = null);
  }

  @override
  Widget build(BuildContext context) {
    final earned =
        ref.watch(gymProvider.select((g) => g.awards[_me])) ?? const {};
    ref.watch(gymProvider.select((g) => g.workouts));
    final gym = ref.read(gymProvider);
    final got = earned.keys.toList()
      ..sort((a, b) => earned[b]!.compareTo(earned[a]!));
    final missing = [
      for (final a in Award.values)
        if (!earned.containsKey(a)) (a, progressOf(gym, _me, a)),
    ]..sort((a, b) => b.$2.share.compareTo(a.$2.share));
    return KScreen(
      title: 'Awards',
      subtitle:
          '${got.length} of ${Award.values.length} on your wall'
          '${_fresh.isEmpty ? '' : ', ${_fresh.length} just now'}.',
      children: [
        FloorCard(
          padding: const EdgeInsets.fromLTRB(14, 22, 14, 22),
          radius: 26,
          child: LayoutBuilder(
            builder: (context, box) {
              final columns = math.max(3, box.maxWidth ~/ 128);
              final cell = box.maxWidth / columns;
              final size = math.min(96.0, cell - 12);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _Grid(
                    columns: columns,
                    children: [
                      for (final (i, a) in got.indexed)
                        _Hook(
                          key: ValueKey(a),
                          award: a,
                          size: size,
                          index: i,
                          earned: earned[a],
                          share: 1,
                          fresh: _fresh.contains(a),
                          away: _inHand == a,
                          onTake: (rect) => _take(a, rect, earned[a]),
                        ),
                    ],
                  ),
                  if (missing.isNotEmpty) ...[
                    if (got.isNotEmpty) const V(Gap.xl),
                    Padding(
                      padding: const EdgeInsets.only(left: 6, bottom: 16),
                      child: Text(
                        'Still to come',
                        style: KType.title.tint(context.k.onFloor),
                      ),
                    ),
                    _Grid(
                      columns: columns,
                      children: [
                        for (final (i, (a, p)) in missing.indexed)
                          _Hook(
                            key: ValueKey(a),
                            award: a,
                            size: size,
                            index: i,
                            earned: null,
                            share: p.share,
                            fresh: false,
                            away: _inHand == a,
                            onTake: (rect) => _take(a, rect, null),
                          ),
                      ],
                    ),
                  ],
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

/// Rows of equal cells, each as tall as it needs.
class _Grid extends StatelessWidget {
  const _Grid({required this.columns, required this.children});

  final int columns;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    spacing: 20,
    children: [
      for (var i = 0; i < children.length; i += columns)
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var j = i; j < i + columns; j++)
              Expanded(
                child: j < children.length
                    ? children[j]
                    : const SizedBox.shrink(),
              ),
          ],
        ),
    ],
  );
}

/// A pin in the wall, with or without its plate.
class _Hook extends StatefulWidget {
  const _Hook({
    super.key,
    required this.award,
    required this.size,
    required this.index,
    required this.earned,
    required this.share,
    required this.fresh,
    required this.away,
    required this.onTake,
  });

  final Award award;
  final double size;
  final int index;
  final DateTime? earned;
  final double share;
  final bool fresh;

  /// The plate is off its pin.
  final bool away;
  final ValueChanged<Rect> onTake;

  @override
  State<_Hook> createState() => _HookState();
}

class _HookState extends State<_Hook> {
  final _spot = GlobalKey();

  void _take() {
    final box = _spot.currentContext?.findRenderObject();
    if (box is! RenderBox) return;
    widget.onTake(box.localToGlobal(Offset.zero) & box.size);
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final earned = widget.earned;
    return Pressable(
      onTap: _take,
      scale: .94,
      radius: 16,
      label:
          '${widget.award.label}, '
          '${earned == null ? 'not earned yet' : 'earned ${Fmt.fullDate(earned)}'}',
      hint: 'Shows the rule',
      child: Column(
        children: [
          SizedBox.square(
            key: _spot,
            dimension: widget.size,
            child: CustomPaint(
              painter: _PinPainter(
                share: widget.share,
                outline: k.onFloor.withValues(alpha: .34),
                done: k.floorAccent,
                steel: Plate.steel.fill,
              ),
              child: earned == null
                  ? null
                  // Stays where it is while it is away, so it does not have to
                  // be hung up again.
                  : Opacity(
                      opacity: widget.away ? 0 : 1,
                      child: _Hung(
                        index: widget.index,
                        fresh: widget.fresh,
                        child: AwardPlate(widget.award, size: widget.size),
                      ),
                    ),
            ),
          ),
          const V(9),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              widget.award.label,
              textAlign: TextAlign.center,
              style: KType.label
                  .size(13)
                  .tint(earned == null ? k.onFloorMuted : k.onFloor),
            ),
          ),
          if (earned != null)
            Text(
              '${earned.day} ${Fmt.shortMonth(earned)}',
              textAlign: TextAlign.center,
              style: KType.caption.size(12.5).tint(k.onFloorMuted),
            ),
        ],
      ),
    );
  }
}

/// Hangs its plate on the pin: it comes from your side and settles on the wall.
class _Hung extends StatelessWidget {
  const _Hung({required this.index, required this.fresh, required this.child});

  final int index;
  final bool fresh;
  final Widget child;

  @override
  Widget build(BuildContext context) => SpringBuilder(
    from: 0,
    to: 1,
    mass: fresh ? Mass.kg25 : Mass.kg15,
    delay: Duration(
      milliseconds: fresh ? 380 + index * 160 : 120 + math.min(index, 9) * 45,
    ),
    onRest: fresh ? () => ChalkLayer.clapFrom(context) : null,
    builder: (context, v, child) => Opacity(
      opacity: (v * 2).clamp(0, 1),
      child: Transform.scale(
        scale: 1 + (fresh ? 1.3 : .45) * (1 - v),
        child: child,
      ),
    ),
    child: DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: .4),
            blurRadius: 10,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: child,
    ),
  );
}

/// A steel pin, and the outline of the plate that belongs on it. The part of
/// the outline that is solid shows how far along it is.
class _PinPainter extends CustomPainter {
  const _PinPainter({
    required this.share,
    required this.outline,
    required this.done,
    required this.steel,
  });

  final double share;
  final Color outline;
  final Color done;
  final Color steel;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2 - 2;
    final box = Rect.fromCircle(center: c, radius: r);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..color = outline;
    const dashes = 30;
    for (var i = 0; i < dashes; i++) {
      if ((i + .5) / dashes < share) continue;
      canvas.drawArc(
        box,
        -math.pi / 2 + i * 2 * math.pi / dashes,
        math.pi / dashes,
        false,
        line,
      );
    }
    if (share > 0) {
      canvas.drawArc(
        box,
        -math.pi / 2,
        share * 2 * math.pi,
        false,
        line
          ..strokeWidth = 3.4
          ..strokeCap = StrokeCap.round
          ..color = done,
      );
    }
    final pin = Rect.fromCircle(center: c, radius: size.shortestSide * .085);
    canvas.drawCircle(
      c + const Offset(0, 3),
      pin.width / 2,
      Paint()..color = Colors.black.withValues(alpha: .4),
    );
    canvas.drawOval(
      pin,
      Paint()
        ..shader = ui.Gradient.linear(
          pin.topLeft,
          pin.bottomRight,
          [
            Color.lerp(steel, Colors.white, .7)!,
            steel,
            Color.lerp(steel, Colors.black, .45)!,
          ],
          const [0, .5, 1],
        ),
    );
  }

  @override
  bool shouldRepaint(_PinPainter old) =>
      old.share != share || old.outline != outline || old.done != done;
}
