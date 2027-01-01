import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import 'day_disc.dart';
import 'draft.dart';
import 'program_math.dart';

/// The days of a programme as plates on a rail, to switch between them. A plate
/// grows with the length of its day. New ones roll in from the right.
class DayRail extends StatefulWidget {
  const DayRail({
    super.key,
    required this.days,
    required this.open,
    required this.onOpen,
    required this.onAdd,
  });

  final List<DraftDay> days;

  /// Key of the day on show.
  final int open;
  final ValueChanged<int> onOpen;

  /// Null when no more days fit, or when nothing can be changed.
  final VoidCallback? onAdd;

  @override
  State<DayRail> createState() => _DayRailState();
}

class _DayRailState extends State<DayRail> {
  final _scroll = ScrollController();

  /// Days that were there from the start. The others roll in.
  late final Set<int> _first = {for (final d in widget.days) d.key};

  double _cell = 0;

  @override
  void didUpdateWidget(DayRail old) {
    super.didUpdateWidget(old);
    if (old.open == widget.open && old.days.length == widget.days.length) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _reveal());
  }

  /// Brings the open day into view, with a bit of the next one.
  void _reveal() {
    if (!mounted || !_scroll.hasClients) return;
    final i = widget.days.indexWhere((d) => d.key == widget.open);
    final page = _scroll.position;
    final to = (_cell * (i + .5) - page.viewportDimension / 2).clamp(
      0.0,
      page.maxScrollExtent,
    );
    Motion.reduced(context)
        ? _scroll.jumpTo(to)
        : _scroll.animateTo(to, duration: Motion.slow, curve: Motion.move);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  static const _rail = 7.0;

  /// Names have the width of a plate, so they only grow a little.
  TextScaler get _scaler =>
      MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.12);

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final edge = KScreen.pagePadding(context).left - 8;
    final days = widget.days;
    final cells = days.length + (widget.onAdd == null ? 0 : 1);
    final text = _scaler.scale(13.5) * 1.35;
    return LayoutBuilder(
      builder: (context, box) {
        final room = box.maxWidth - edge * 2;
        _cell = (room / math.max(1, cells)).clamp(DayDisc.most + 6, 92.0);
        final width = math.max(box.maxWidth, _cell * cells + edge * 2);
        return SingleChildScrollView(
          controller: _scroll,
          scrollDirection: Axis.horizontal,
          physics: width > box.maxWidth
              ? const BouncingScrollPhysics()
              : const NeverScrollableScrollPhysics(),
          child: SizedBox(
            width: width,
            height: DayDisc.most + 6 + _rail + 7 + text,
            child: Stack(
              children: [
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 7 + text,
                  child: const SteelRail(),
                ),
                for (final (i, d) in days.indexed)
                  _plate(d, i, edge, width, 7 + text + _rail),
                if (widget.onAdd != null)
                  _gliding(
                    key: const ValueKey('add'),
                    to:
                        edge +
                        _cell * days.length +
                        (_cell - DayDisc.least) / 2,
                    size: DayDisc.least,
                    rail: 7 + text + _rail,
                    builder: (_) => DecoratedBox(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          width: 2,
                          color: k.onFloor.withValues(alpha: .4),
                        ),
                      ),
                      child: Icon(Ph.plus, size: 20, color: k.onFloor),
                    ),
                  ),
                for (final (i, d) in days.indexed)
                  _button(
                    at: i,
                    edge: edge,
                    text: text,
                    words: d.name,
                    label:
                        '${d.name}, ${d.items.isEmpty ? 'empty' : Fmt.minutes(minutesOf(d.plan))}',
                    selected: d.key == widget.open,
                    onTap: () => widget.onOpen(d.key),
                  ),
                if (widget.onAdd != null)
                  _button(
                    at: days.length,
                    edge: edge,
                    text: text,
                    words: 'Add',
                    label: 'Add a day',
                    selected: false,
                    onTap: widget.onAdd!,
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _plate(DraftDay d, int i, double edge, double width, double rail) {
    final minutes = minutesOf(d.plan);
    final open = d.key == widget.open;
    return SpringBuilder(
      key: ValueKey(d.key),
      to: DayDisc.sizeFor(minutes),
      mass: Mass.kg15,
      builder: (context, size, _) => Stack(
        fit: StackFit.expand,
        children: [
          _gliding(
            to: edge + _cell * i + (_cell - size) / 2,
            from: _first.contains(d.key) ? null : width,
            size: size,
            rail: rail,
            builder: (x) => SpringBuilder(
              to: open ? 1 : 0,
              mass: Mass.kg5,
              builder: (context, lit, _) => DayDisc(
                minutes: minutes,
                size: size,
                lit: lit,
                // Rolls as far as it travels. The number stays upright.
                turn: lit * .5 + x / (math.pi * size),
                onFloor: true,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Something that moves along the rail to its place.
  Widget _gliding({
    required double to,
    required double size,
    required double rail,
    required Widget Function(double x) builder,
    double? from,
    Key? key,
  }) => SpringBuilder(
    key: key,
    from: from,
    to: to,
    mass: Mass.kg15,
    builder: (context, x, _) => Positioned(
      left: x,
      bottom: rail,
      width: size,
      height: size,
      child: builder(x),
    ),
  );

  /// The name under a plate. The whole column can be tapped.
  Widget _button({
    required int at,
    required double edge,
    required double text,
    required String words,
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final k = context.k;
    return Positioned(
      left: edge + _cell * at,
      width: _cell,
      top: 0,
      bottom: 0,
      child: Pressable(
        onTap: onTap,
        haptic: Haptic.select,
        radius: 14,
        selected: selected,
        label: label,
        child: Align(
          alignment: Alignment.bottomCenter,
          child: SizedBox(
            height: text,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Text(
                words,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textScaler: _scaler,
                style: KType.caption
                    .size(13.5)
                    .weight(selected ? 680 : 520)
                    .tint(selected ? k.onFloor : k.onFloorMuted),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
