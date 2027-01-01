import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../core/widgets/avatar.dart';
import '../../../data/data.dart';
import 'audit_words.dart';

/// One thing somebody did, on the line of the day. A [fresh] one slides in from
/// the side, pushes the older ones down and glows for a moment.
class AuditRow extends StatefulWidget {
  const AuditRow({
    super.key,
    required this.entry,
    required this.who,
    required this.first,
    required this.last,
    this.fresh = false,
  });

  final AuditEntry entry;
  final Person who;

  /// Of its day.
  final bool first;
  final bool last;
  final bool fresh;

  @override
  State<AuditRow> createState() => _AuditRowState();
}

class _AuditRowState extends State<AuditRow> with TickerProviderStateMixin {
  late final AnimationController _in = AnimationController.unbounded(
    vsync: this,
    value: widget.fresh ? 0 : 1,
  );
  late final AnimationController _glow = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2800),
    value: widget.fresh ? 0 : 1,
  );
  late final Listenable _moves = Listenable.merge([_in, _glow]);
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (!widget.fresh) return;
    if (Motion.reduced(context)) {
      _in.value = _glow.value = 1;
      return;
    }
    _in.springTo(1, mass: Mass.kg25);
    _glow.forward();
  }

  @override
  void dispose() {
    _in.dispose();
    _glow.dispose();
    super.dispose();
  }

  static const _portrait = 42.0;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final e = widget.entry;
    final name = widget.who.firstName;
    return AnimatedBuilder(
      animation: _moves,
      builder: (context, child) {
        final v = _in.value;
        final glow = 1 - Curves.easeIn.transform(_glow.value);
        return ClipRect(
          child: Align(
            alignment: Alignment.topCenter,
            heightFactor: v.clamp(0, 1),
            child: Transform.translate(
              offset: Offset(-90 * (1 - v), 0),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: k.accentSoft.withValues(alpha: k.accentSoft.a * glow),
                  borderRadius: BorderRadius.circular(Corner.control),
                ),
                child: child,
              ),
            ),
          ),
        );
      },
      child: Semantics(
        container: true,
        label: '$name, ${Fmt.time(e.at)}. ${e.text}. ${e.kind.label}',
        excludeSemantics: true,
        child: Stack(
          children: [
            // The line of the day, from portrait to portrait.
            Positioned(
              left: _portrait / 2 - 1,
              width: 2,
              top: widget.first ? _portrait / 2 : 0,
              bottom: widget.last ? null : 0,
              height: widget.last && !widget.first ? _portrait / 2 : null,
              child: widget.first && widget.last
                  ? const SizedBox.shrink()
                  : ColoredBox(color: k.line),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 9),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  PersonAvatar(look: widget.who.look, size: _portrait),
                  const H(Gap.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(e.text, style: KType.strong.tint(k.ink)),
                        const V(2),
                        Text(
                          '$name, ${Fmt.time(e.at)}',
                          style: KType.caption.size(13.5).tint(k.muted),
                        ),
                      ],
                    ),
                  ),
                  const H(Gap.md),
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Icon(e.kind.icon, size: 18, color: k.muted),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
