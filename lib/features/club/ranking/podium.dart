import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../core/widgets/avatar.dart';
import '../standings.dart';

/// The first three of a ranking, in the hubs of three plates: the heavier the
/// plate, the better the place. They rise in order, third place first.
class Podium extends StatefulWidget {
  const Podium({super.key, required this.top, required this.meId, this.myKey});

  /// Best first. Places nobody has taken yet stay empty.
  final List<Standing> top;
  final String meId;

  /// Sits on the signed-in person's plate.
  final Key? myKey;

  @override
  State<Podium> createState() => _PodiumState();
}

class _PodiumState extends State<Podium> with SingleTickerProviderStateMixin {
  static const _rail = 7.0;

  /// Seconds from the first plate to the last one standing still.
  static final double _length = .25 * 2 + Mass.kg25.settle;

  late final AnimationController _rise = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: (_length * 1000).round()),
    reverseDuration: const Duration(milliseconds: 170),
  );
  late List<Standing> _shown = widget.top;
  bool _started = false;

  /// Plates that have come up in this round.
  int _landed = 0;
  bool _clapped = false;

  @override
  void initState() {
    super.initState();
    _rise.addListener(_feel);
  }

  /// A plate can be felt when it comes up, the first one most of all. Your own
  /// first place gets chalk, once.
  void _feel() {
    if (_rise.status != AnimationStatus.forward || _landed > 2) return;
    final t = _rise.value * _length - .25 * _landed;
    if (t < .36) return;
    Haptics.fire(const [Haptic.light, Haptic.medium, Haptic.heavy][_landed]);
    _landed++;
    if (_landed < 3 ||
        _clapped ||
        _shown.firstOrNull?.person.id != widget.meId) {
      return;
    }
    _clapped = true;
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return;
    ChalkLayer.maybeOf(context)?.clap(
      box.localToGlobal(Offset(box.size.width / 2, box.size.height * .34)),
      power: 1.3,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    Motion.reduced(context) ? _rise.value = 1 : _play();
  }

  @override
  void didUpdateWidget(Podium old) {
    super.didUpdateWidget(old);
    String key(List<Standing> top) =>
        [for (final s in top) '${s.person.id}${s.text}'].join();
    if (key(old.top) == key(widget.top)) return;
    if (Motion.reduced(context)) {
      _shown = widget.top;
      return;
    }
    _swap();
  }

  /// Sinks the old three and brings up the new ones.
  Future<void> _swap() async {
    await _rise.animateBack(0, curve: Motion.exit).orCancel.catchError((_) {});
    if (!mounted) return;
    setState(() => _shown = widget.top);
    _play();
  }

  Future<void> _play() async {
    _landed = 0;
    await _rise.forward(from: 0).orCancel.catchError((_) {});
  }

  @override
  void dispose() {
    _rise.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final k = context.k;
      // Whole pixels, so the page below starts on one.
      final first = math.min(box.maxWidth * .385, 190.0).floorToDouble();
      final sizes = [first, first * .8, first * .68];
      final gap = math.min(
        (box.maxWidth - sizes.reduce((a, b) => a + b)) / 4,
        26.0,
      );
      Widget column(int place) => SizedBox(
        width: sizes[place] + gap,
        child: _Name(
          standing: place < _shown.length ? _shown[place] : null,
          meId: widget.meId,
        ),
      );
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Everything below the rail is hidden, so plates come out of it.
          ClipRect(
            child: SizedBox(
              height: first + 14,
              child: AnimatedBuilder(
                animation: _rise,
                builder: (context, _) => Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (final place in const [1, 0, 2])
                      SizedBox(
                        width: sizes[place] + gap,
                        child: Center(
                          heightFactor: 1,
                          child: _plate(place, sizes[place], k),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          Container(
            height: _rail,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(_rail / 2),
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color.lerp(Plate.steel.fill, Colors.white, .7)!,
                  Plate.steel.fill,
                  Color.lerp(Plate.steel.fill, Colors.black, .4)!,
                ],
              ),
            ),
          ),
          const V(Gap.md),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [column(1), column(0), column(2)],
          ),
        ],
      );
    },
  );

  Widget _plate(int place, double size, KPalette k) {
    final standing = place < _shown.length ? _shown[place] : null;
    final t = _rise.value * _length - .25 * (2 - place);
    final up = _rise.status == AnimationStatus.reverse
        ? _rise.value
        : Mass.kg25.at(t);
    final mine = standing?.person.id == widget.meId;
    final Widget disc;
    if (standing == null) {
      disc = Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: k.floorRaised, width: size * .1),
        ),
      );
    } else {
      disc = PlateDisc(
        plate: place == 0 ? k.plate : Plate.steel,
        size: size,
        top: const ['FIRST', 'SECOND', 'THIRD'][place],
        turn: (1 - up) * .12 * (place == 1 ? -1 : 1),
        child: PersonAvatar(
          look: standing.person.look,
          size: size * .52,
          label: standing.person.name,
        ),
      );
    }
    return Transform.translate(
      offset: Offset(0, (size + 14) * (1 - up)),
      child: KeyedSubtree(key: mine ? widget.myKey : null, child: disc),
    );
  }
}

class _Name extends StatelessWidget {
  const _Name({required this.standing, required this.meId});

  final Standing? standing;
  final String meId;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final s = standing;
    final mine = s?.person.id == meId;
    return AnimatedSwitcher(
      duration: Motion.slow,
      reverseDuration: const Duration(milliseconds: 90),
      switchInCurve: const Interval(.3, 1),
      child: Column(
        key: ValueKey(s?.person.id),
        children: [
          Text(
            s == null
                ? 'Free'
                : mine
                ? 'You'
                : s.person.firstName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: KType.strong.tint(
              s == null
                  ? k.onFloorMuted
                  : mine
                  ? k.floorAccent
                  : k.onFloor,
            ),
          ),
          Text(
            s?.text ?? '',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: KType.caption.tint(k.onFloorMuted),
          ),
        ],
      ),
    );
  }
}
