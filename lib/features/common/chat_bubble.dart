import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import 'chat_flight.dart';
import 'chat_lines.dart';

/// One message. Tap it for the time, hold it to copy the words.
///
/// With an [arrival] it plays how it got here once: lifted out of the field,
/// grown out of the typing bubble, or dropped in from above.
class ChatBubble extends StatefulWidget {
  const ChatBubble({
    super.key,
    required this.line,
    required this.name,
    required this.open,
    required this.latest,
    required this.onTap,
    this.arrival,
    this.onLanded,
  });

  final MessageLine line;

  /// Who wrote it, for screen readers.
  final String name;

  /// Shows the time.
  final bool open;

  /// The last thing you said. Shows whether it was seen.
  final bool latest;
  final VoidCallback onTap;
  final Arrival? arrival;
  final VoidCallback? onLanded;

  /// Space between a bubble and its text.
  static const inset = Offset(15, 10);

  @override
  State<ChatBubble> createState() => _ChatBubbleState();
}

/// Marks a message that came while the conversation was open.
class Arrival {
  const Arrival({this.from});

  final Launch? from;
}

class _ChatBubbleState extends State<ChatBubble>
    with SingleTickerProviderStateMixin {
  static const _inset = ChatBubble.inset;

  AnimationController? _flight;
  bool _started = false;

  /// Where it came from. Kept while it bounces, after the screen forgot it.
  late final Launch? _from = widget.arrival?.from;
  late bool _landed = widget.arrival == null;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (_landed) return;
    if (Motion.reduced(context)) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _land());
      return;
    }
    final flight = AnimationController.unbounded(vsync: this, value: 0);
    _flight = flight
      ..addListener(() {
        if (!_landed && flight.value >= 1) _land();
      })
      ..springTo(1, mass: weightOf(widget.line.message.text));
  }

  void _land() {
    if (!mounted) return;
    if (widget.line.mine) Haptics.fire(Haptic.select);
    setState(() => _landed = true);
    widget.onLanded?.call();
  }

  @override
  void dispose() {
    _flight?.dispose();
    super.dispose();
  }

  /// Corners that touch a neighbour of the same bunch are tight, like plates
  /// pushed together.
  BorderRadius get _radii {
    const loose = Radius.circular(20);
    const tight = Radius.circular(6);
    final line = widget.line;
    final top = line.opens ? loose : tight;
    final bottom = line.closes ? loose : tight;
    return line.mine
        ? BorderRadius.only(
            topLeft: loose,
            topRight: top,
            bottomLeft: loose,
            bottomRight: bottom,
          )
        : BorderRadius.only(
            topLeft: top,
            topRight: loose,
            bottomLeft: bottom,
            bottomRight: loose,
          );
  }

  String? get _under {
    final line = widget.line;
    final time = Fmt.time(line.message.at);
    if (!line.mine) return widget.open ? time : null;
    final state = line.seen ? 'Seen' : 'Sent';
    if (widget.open) return '$time, ${state.toLowerCase()}';
    return widget.latest && _landed ? state : null;
  }

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: widget.line.message.text));
    if (mounted) KToast.show(context, 'Copied', icon: Ph.copySimpleFill);
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final line = widget.line;
    final m = line.message;
    final ink = line.mine ? k.onAccent : k.ink;
    final style = KType.body.size(16).tint(ink);
    final flight = _flight ?? kAlwaysCompleteAnimation;
    return Column(
      crossAxisAlignment: line.mine
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
      children: [
        BubbleFlight(
          flight: flight,
          mine: line.mine,
          color: line.mine ? k.accent : k.surface,
          radii: _radii,
          inset: _inset,
          gap: line.opens ? 12 : 3,
          from: _from,
          child: Pressable(
            onTap: widget.onTap,
            onLongPress: _copy,
            scale: .985,
            haptic: Haptic.select,
            radius: 20,
            label: '${widget.name}, ${Fmt.time(m.at)}: ${m.text}',
            hint: 'Double tap and hold to copy',
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: _inset.dx,
                vertical: _inset.dy,
              ),
              child: AnimatedBuilder(
                animation: flight,
                builder: (context, _) => Text(
                  m.text,
                  textWidthBasis: TextWidthBasis.longestLine,
                  style: _onTheWay(style, flight.value),
                ),
              ),
            ),
          ),
        ),
        _Under(text: _under, mine: line.mine, seen: line.seen),
      ],
    );
  }

  /// The words change from how they looked where they came from.
  TextStyle _onTheWay(TextStyle style, double v) {
    final ink = style.color;
    final size = style.fontSize;
    if (v >= 1 || ink == null || size == null) return style;
    final t = v.clamp(0.0, 1.0);
    final before = _from?.ink;
    if (before == null) {
      return style.tint(ink.withValues(alpha: ink.a * (t * 1.6).clamp(0, 1)));
    }
    final was = _from?.textSize ?? size;
    return style
        // Turns over quickly, so the words stay readable on the way.
        .tint(Color.lerp(before, ink, (t * 5 - 1).clamp(0, 1)) ?? ink)
        .size(was + (size - was) * t);
  }
}

/// The line under a bubble: when it was sent, and whether it was seen.
class _Under extends StatefulWidget {
  const _Under({required this.text, required this.mine, required this.seen});

  final String? text;
  final bool mine;
  final bool seen;

  @override
  State<_Under> createState() => _UnderState();
}

class _UnderState extends State<_Under> {
  /// Stays readable while it folds away.
  late String _last = widget.text ?? '';

  @override
  void didUpdateWidget(_Under old) {
    super.didUpdateWidget(old);
    _last = widget.text ?? _last;
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return SpringBuilder(
      to: widget.text == null ? 0 : 1,
      mass: Mass.kg5,
      builder: (context, v, child) => v <= 0
          ? const SizedBox.shrink()
          : ClipRect(
              child: Align(
                alignment: widget.mine ? Alignment.topRight : Alignment.topLeft,
                heightFactor: math.max(0, v),
                child: Opacity(opacity: v.clamp(0, 1), child: child),
              ),
            ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(6, 5, 6, 2),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (widget.mine) ...[
              AnimatedSwitcher(
                duration: Motion.base,
                transitionBuilder: (child, a) => ScaleTransition(
                  scale: CurvedAnimation(parent: a, curve: Curves.easeOutBack),
                  child: child,
                ),
                child: Icon(
                  widget.seen ? Ph.checks : Ph.check,
                  key: ValueKey(widget.seen),
                  size: 14,
                  color: widget.seen ? k.accentInk : k.muted,
                ),
              ),
              const H(4),
            ],
            Text(_last, style: KType.caption.size(12.5).tint(k.muted)),
          ],
        ),
      ),
    );
  }
}

/// Names the day the next messages are from.
class DayMark extends StatelessWidget {
  const DayMark(this.day, {super.key, this.fresh = false});

  final DateTime day;

  /// Opens up instead of being there from the start.
  final bool fresh;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return SpringBuilder(
      from: fresh ? 0 : null,
      to: 1,
      mass: Mass.kg15,
      builder: (context, v, child) => Align(
        heightFactor: math.max(0, v),
        child: Opacity(opacity: v.clamp(0, 1), child: child),
      ),
      child: Padding(
        padding: const EdgeInsets.only(top: 22, bottom: 2),
        child: Semantics(
          header: true,
          child: Text(Fmt.day(day), style: KType.caption.tint(k.muted)),
        ),
      ),
    );
  }
}
