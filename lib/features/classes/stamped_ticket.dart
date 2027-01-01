import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import 'paper_ticket.dart';

/// What a stamp says: a tick or a few letters in a ring, and a word below.
class TicketStamp {
  const TicketStamp(this.word, {this.mark, this.bold = true});

  final String word;

  /// Letters in the ring, such as "3rd". Null for a tick.
  final String? mark;

  /// Floods the stub with the role's colour. Otherwise a quiet tint.
  final bool bold;
}

/// A ticket whose stub can be stamped.
///
/// When [stamp] appears it comes down hard: the ticket gives under it, ink soaks
/// into the stub and the stub slides out, ready to hand in. When it goes away
/// everything slides back.
class StampedTicket extends StatefulWidget {
  const StampedTicket({
    super.key,
    required this.child,
    required this.face,
    required this.stamp,
    this.stubColor,
    this.onTap,
    this.onStub,
    this.stubLabel,
    this.stubWidth = PaperTicket.stubSize,
  });

  final Widget child;

  /// What the stub shows before it is stamped.
  final Widget face;
  final TicketStamp? stamp;
  final Color? stubColor;

  /// Opens what the ticket is for.
  final VoidCallback? onTap;
  final VoidCallback? onStub;

  /// What tapping the stub does, for screen readers.
  final String? stubLabel;
  final double stubWidth;

  @override
  State<StampedTicket> createState() => _StampedTicketState();
}

class _StampedTicketState extends State<StampedTicket>
    with SingleTickerProviderStateMixin {
  /// Time the stamp needs to come down.
  static const _way = Duration(milliseconds: 165);

  /// How far the ticket is pushed down. Rests at 0.
  late final AnimationController _push = AnimationController.unbounded(
    vsync: this,
    value: 0,
  );
  late bool _hit = widget.stamp != null;

  /// Stays to fade out after it was taken away.
  late TicketStamp _last = widget.stamp ?? const TicketStamp('');
  Timer? _wait;

  @override
  void didUpdateWidget(StampedTicket old) {
    super.didUpdateWidget(old);
    _last = widget.stamp ?? _last;
    if ((old.stamp == null) == (widget.stamp == null)) return;
    _wait?.cancel();
    if (widget.stamp == null) {
      _hit = false;
    } else if (Motion.reduced(context)) {
      _hit = true;
      Haptics.fire(Haptic.medium);
    } else {
      _wait = Timer(_way, () {
        Haptics.fire(Haptic.medium);
        setState(() => _hit = true);
        _push.springTo(0, mass: Mass.kg5, velocity: 20);
      });
    }
  }

  @override
  void dispose() {
    _wait?.cancel();
    _push.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final stamp = _last;
    final on = widget.stamp != null;
    final ink = stamp.bold ? k.accent : k.accentSoft;
    final color = stamp.bold ? k.onAccent : k.accentInk;

    final face = AnimatedOpacity(
      opacity: on ? 0 : 1,
      duration: on ? const Duration(milliseconds: 90) : Motion.base,
      child: ExcludeSemantics(excluding: on, child: widget.face),
    );
    final ring = SpringBuilder(
      to: on ? 1 : 0,
      mass: on ? Mass.kg5 : Mass.kg1,
      builder: (context, v, child) => Opacity(
        opacity: (v * 2.4).clamp(0, 1),
        child: Transform.scale(scale: 2.5 - 1.5 * v, child: child),
      ),
      child: _Ring(mark: stamp.mark, color: color, ink: ink),
    );

    final ticket = SpringBuilder(
      to: _hit ? 1 : 0,
      mass: _hit ? Mass.kg15 : Mass.kg5,
      builder: (context, v, _) {
        Widget stub = Stack(
          fit: StackFit.expand,
          children: [
            face,
            IgnorePointer(
              child: Center(
                child: Transform.rotate(
                  angle: -.14,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ring,
                      const V(4),
                      Opacity(
                        opacity: (v * 2.5 - 1.2).clamp(0, 1),
                        child: Text(
                          stamp.word,
                          textScaler: MediaQuery.textScalerOf(context)
                              .clamp(maxScaleFactor: 1.2),
                          style: KType.label
                              .flex(weight: 760, width: 112)
                              .tint(color),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
        if (widget.onStub != null) {
          stub = Pressable(
            onTap: widget.onStub,
            scale: .93,
            label: widget.stubLabel,
            child: stub,
          );
        }
        return PaperTicket(
          stubWidth: widget.stubWidth,
          stubColor: widget.stubColor,
          ink: ink,
          spread: v,
          loose: v,
          stub: stub,
          child: widget.child,
        );
      },
    );
    final pushed = AnimatedBuilder(
      animation: _push,
      builder: (context, child) => Transform.translate(
        offset: Offset(0, 3.2 * _push.value),
        child: Transform.rotate(
          angle: .012 * _push.value,
          alignment: Alignment.centerLeft,
          child: child,
        ),
      ),
      child: ticket,
    );
    if (widget.onTap == null) return pushed;
    return Pressable(onTap: widget.onTap, scale: .98, child: pushed);
  }
}

class _Ring extends StatelessWidget {
  const _Ring({required this.mark, required this.color, required this.ink});

  final String? mark;
  final Color color;
  final Color ink;

  @override
  Widget build(BuildContext context) => Container(
    width: PaperPainter.stampSize,
    height: PaperPainter.stampSize,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: ink,
      border: Border.all(color: color, width: 2.6),
    ),
    child: mark == null
        ? Icon(Ph.check, size: 21, color: color)
        : Text(
            mark!,
            textScaler: TextScaler.noScaling,
            style: KType.heading.size(14.5).tint(color),
          ),
  );
}
