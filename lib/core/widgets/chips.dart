import 'package:material_ui/material_ui.dart';

import '../haptics.dart';
import '../motion/eased_text_style.dart';
import '../motion/pressable.dart';
import '../motion/spring_builder.dart';
import '../motion/springs.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../theme/type.dart';

/// A filter or a choice that can be on or off.
class KChip extends StatelessWidget {
  const KChip(
    this.label, {
    super.key,
    required this.selected,
    required this.onTap,
    this.icon,
    this.count,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final IconData? icon;
  final int? count;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final fg = selected ? k.onAccent : k.ink;
    return Pressable(
      onTap: onTap,
      selected: selected,
      haptic: Haptic.select,
      scale: .93,
      radius: 13,
      child: Padding(
        // Keeps the touch target at 48 without making the chip look tall.
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: SpringBuilder(
          to: selected ? 1 : 0,
          mass: Mass.kg1,
          builder: (context, v, child) => DecoratedBox(
            decoration: BoxDecoration(
              color: Color.lerp(k.sunken, k.accent, v.clamp(0, 1)),
              borderRadius: BorderRadius.circular(13),
            ),
            child: child,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 16, color: fg),
                  const H(7),
                ],
                EasedTextStyle(
                  duration: Motion.fast,
                  style: KType.label.tint(fg),
                  child: Text(label),
                ),
                if (count != null) ...[
                  const H(6),
                  Text(
                    '$count',
                    style: KType.label.tint(
                      selected ? k.onAccent.withValues(alpha: .75) : k.faint,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A row of [KChip]s where one is picked. Scrolls sideways and bleeds to the
/// edges of the screen.
class ChipBar<T> extends StatefulWidget {
  const ChipBar({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
    required this.labelOf,
    this.iconOf,
    this.countOf,
    this.padding = const EdgeInsets.symmetric(horizontal: Gap.page),
  });

  final List<T> options;
  final T value;
  final ValueChanged<T> onChanged;
  final String Function(T) labelOf;
  final IconData? Function(T)? iconOf;
  final int? Function(T)? countOf;
  final EdgeInsetsGeometry padding;

  @override
  State<ChipBar<T>> createState() => _ChipBarState<T>();
}

class _ChipBarState<T> extends State<ChipBar<T>> {
  final _chips = <T, GlobalKey>{};

  @override
  void initState() {
    super.initState();
    _follow(Duration.zero);
  }

  @override
  void didUpdateWidget(ChipBar<T> old) {
    super.didUpdateWidget(old);
    if (old.value != widget.value) _follow(Motion.slow);
  }

  /// Brings the chosen chip into view, with its neighbours peeking in.
  void _follow(Duration duration) =>
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final chip = _chips[widget.value]?.currentContext;
        if (!mounted || chip == null) return;
        final bar = Scrollable.maybeOf(chip, axis: Axis.horizontal)?.position;
        final box = chip.findRenderObject();
        if (bar == null || box == null || bar.maxScrollExtent <= 0) return;
        bar.ensureVisible(
          box,
          alignment: .5,
          duration: Motion.reduced(context) ? Duration.zero : duration,
          curve: Motion.move,
        );
      });

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    clipBehavior: Clip.none,
    padding: widget.padding,
    child: Row(
      spacing: Gap.sm,
      children: [
        for (final o in widget.options)
          KeyedSubtree(
            key: _chips[o] ??= GlobalKey(),
            child: KChip(
              widget.labelOf(o),
              selected: o == widget.value,
              icon: widget.iconOf?.call(o),
              count: widget.countOf?.call(o),
              onTap: () => widget.onChanged(o),
            ),
          ),
      ],
    ),
  );
}

/// Two to four exclusive options on one bar. The thumb stretches toward the new
/// option before its tail catches up.
class KSegmented<T> extends StatelessWidget {
  const KSegmented({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
    required this.labelOf,
    this.height = 48,
    this.onFloor = false,
  });

  final List<T> options;
  final T value;
  final ValueChanged<T> onChanged;
  final String Function(T) labelOf;
  final double height;

  /// Colours for use on the dark floor.
  final bool onFloor;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final index = options.indexOf(value).clamp(0, options.length - 1);
    final track = onFloor ? k.floorRaised : k.sunken;
    final thumb = onFloor ? k.onFloor : k.raised;
    return Semantics(
      container: true,
      child: Container(
        height: height,
        decoration: BoxDecoration(
          color: track,
          borderRadius: BorderRadius.circular(Corner.control),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: LayoutBuilder(
          builder: (context, box) {
            final w = box.maxWidth / options.length;
            return Stack(
              children: [
                _ElasticThumb(
                  index: index,
                  width: w,
                  // Inside the thumb, so the options answer over the full
                  // height.
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: thumb,
                        borderRadius: BorderRadius.circular(Corner.control - 4),
                      ),
                    ),
                  ),
                ),
                Row(
                  children: [
                    for (final (i, o) in options.indexed)
                      Expanded(
                        child: Pressable(
                          onTap: () => onChanged(o),
                          selected: i == index,
                          haptic: Haptic.select,
                          scale: .94,
                          radius: Corner.control - 4,
                          child: Center(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                              ),
                              child: EasedTextStyle(
                                duration: Motion.base,
                                style: KType.label.tint(
                                  i == index
                                      ? (onFloor ? k.floor : k.ink)
                                      : (onFloor ? k.onFloorMuted : k.muted),
                                ),
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(labelOf(o), maxLines: 1),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _ElasticThumb extends StatefulWidget {
  const _ElasticThumb({
    required this.index,
    required this.width,
    required this.child,
  });

  final int index;
  final double width;
  final Widget child;

  @override
  State<_ElasticThumb> createState() => _ElasticThumbState();
}

class _ElasticThumbState extends State<_ElasticThumb> {
  bool _forward = true;

  @override
  void didUpdateWidget(_ElasticThumb old) {
    super.didUpdateWidget(old);
    if (old.index != widget.index) _forward = widget.index > old.index;
  }

  @override
  Widget build(BuildContext context) {
    // The leading edge is light and the trailing edge is heavy.
    final left = _forward ? Mass.kg5 : Mass.kg1;
    final right = _forward ? Mass.kg1 : Mass.kg5;
    return SpringBuilder(
      to: widget.index.toDouble(),
      mass: left,
      builder: (context, l, _) => SpringBuilder(
        to: widget.index + 1,
        mass: right,
        builder: (context, r, child) => Positioned(
          left: l * widget.width,
          width: ((r - l) * widget.width).clamp(0, double.infinity),
          top: 0,
          bottom: 0,
          child: child!,
        ),
        child: widget.child,
      ),
    );
  }
}

/// On or off. The thumb is a little plate that rolls along the bar.
class KSwitch extends StatelessWidget {
  const KSwitch({
    super.key,
    required this.value,
    required this.onChanged,
    required this.label,
  });

  final bool value;
  final ValueChanged<bool>? onChanged;
  final String label;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Semantics(
      container: true,
      label: label,
      toggled: value,
      enabled: onChanged != null,
      onTap: onChanged == null ? null : () => onChanged!(!value),
      excludeSemantics: true,
      child: Pressable(
        onTap: onChanged == null ? null : () => onChanged!(!value),
        label: label,
        haptic: Haptic.select,
        scale: .93,
        radius: 16,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: SpringBuilder(
            to: value ? 1 : 0,
            mass: Mass.kg5,
            builder: (context, v, _) => CustomPaint(
              size: const Size(54, 32),
              painter: _SwitchPainter(
                v: v,
                track: Color.lerp(k.sunken, k.accent, v.clamp(0, 1))!,
                thumb: Color.lerp(k.faint, k.onAccent, v.clamp(0, 1))!,
                slot: Color.lerp(k.sunken, k.accent, v.clamp(0, 1))!,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SwitchPainter extends CustomPainter {
  _SwitchPainter({
    required this.v,
    required this.track,
    required this.thumb,
    required this.slot,
  });

  final double v;
  final Color track;
  final Color thumb;
  final Color slot;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.height / 2;
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(r)),
      Paint()..color = track,
    );
    final tr = r - 4.5;
    final travel = size.width - 2 * r;
    final c = Offset(r + travel * v, r);
    canvas.drawCircle(c, tr, Paint()..color = thumb);
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(travel * v / tr);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..color = slot.withValues(alpha: .7);
    for (var i = 0; i < 3; i++) {
      canvas.drawArc(
        Rect.fromCircle(center: Offset.zero, radius: tr * .58),
        i * 2.0944,
        .95,
        false,
        p,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SwitchPainter old) =>
      old.v != v || old.track != track || old.thumb != thumb;
}
