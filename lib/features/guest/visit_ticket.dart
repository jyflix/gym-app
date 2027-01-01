import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import 'fit_line.dart';
import 'mono.dart';

/// A line on a [VisitTicket], such as the address.
typedef TicketLine = ({IconData icon, String text, VoidCallback? onTap});

/// A paper ticket for the free first visit: when it is on the upper part, what
/// to know and do on the stub below the perforation.
class VisitTicket extends StatelessWidget {
  const VisitTicket({
    super.key,
    required this.label,
    required this.title,
    required this.detail,
    this.turning,
    this.lines = const [],
    this.change,
    this.onChange,
    this.action,
    this.onAction,
  });

  final String label;
  final String title;
  final String detail;

  /// Lets the digits of [title] roll like a counter whenever this changes.
  final num? turning;
  final List<TicketLine> lines;

  /// Quiet action in the corner.
  final String? change;
  final VoidCallback? onChange;

  /// The main thing to do with this ticket.
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Paper(
    child: Builder(
      builder: (context) {
        final k = context.k;
        final stub = lines.isNotEmpty || action != null;
        final big = KType.display.size(27).tint(k.ink);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ClipPath(
              clipper: _Notched(bottom: stub),
              child: ColoredBox(
                color: k.surface,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              label,
                              style: KType.label.tint(k.muted),
                            ),
                          ),
                          if (change != null)
                            Pressable(
                              onTap: onChange,
                              scale: .94,
                              radius: 10,
                              child: Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  14,
                                  13,
                                  0,
                                  13,
                                ),
                                child: Text(
                                  change!,
                                  style: KType.label.tint(k.ink),
                                ),
                              ),
                            )
                          else
                            const V(44),
                        ],
                      ),
                      FitLine(
                        height: 30,
                        alignment: Alignment.centerLeft,
                        child: turning == null
                            ? Text(title, style: big)
                            : RollingNumber(
                                turning!,
                                format: (_) => title,
                                rollIn: false,
                                mass: Mass.kg5,
                                style: big,
                              ),
                      ),
                      const V(4),
                      Text(detail, style: KType.body.tint(k.muted)),
                    ],
                  ),
                ),
              ),
            ),
            if (stub)
              // A hair of overlap, so no gap shines through between the parts.
              Transform.translate(
                offset: const Offset(0, -1),
                child: ClipPath(
                  clipper: const _Notched(top: true),
                  child: ColoredBox(
                    color: k.surface,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const _Perforation(),
                        Padding(
                          padding: EdgeInsets.fromLTRB(
                            20,
                            8,
                            20,
                            action == null ? 12 : 18,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              for (final line in lines) _Line(line),
                              if (action != null) ...[
                                const V(10),
                                KButton(
                                  action!,
                                  expand: true,
                                  haptic: Haptic.medium,
                                  onPressed: onAction,
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    ),
  );
}

class _Line extends StatelessWidget {
  const _Line(this.line);

  final TicketLine line;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final row = Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(line.icon, size: 19, color: k.ink),
          const H(10),
          Expanded(
            child: Text(line.text, style: KType.caption.size(14).tint(k.ink)),
          ),
          if (line.onTap != null) Icon(Ph.caretRight, size: 14, color: k.faint),
        ],
      ),
    );
    if (line.onTap == null) return row;
    return Pressable(
      onTap: line.onTap,
      scale: .98,
      radius: 10,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Center(child: row),
      ),
    );
  }
}

class _Perforation extends StatelessWidget {
  const _Perforation();

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: const Size(double.infinity, 2),
    painter: _Dots(context.k.line),
  );
}

class _Dots extends CustomPainter {
  _Dots(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final dash = Paint()
      ..color = color
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    for (var x = 20.0; x < size.width - 18; x += 9) {
      canvas.drawLine(Offset(x, 0), Offset(x + 4, 0), dash);
    }
  }

  @override
  bool shouldRepaint(_Dots old) => old.color != color;
}

/// A rounded card with a half-round bite out of its [top] or [bottom] corners,
/// where the ticket is meant to tear.
class _Notched extends CustomClipper<Path> {
  const _Notched({this.top = false, this.bottom = false});

  final bool top;
  final bool bottom;

  static const _bite = 10.0;

  @override
  Path getClip(Size size) {
    const round = Radius.circular(Corner.card);
    final card = Path()
      ..addRRect(
        RRect.fromRectAndCorners(
          Offset.zero & size,
          topLeft: top ? Radius.zero : round,
          topRight: top ? Radius.zero : round,
          bottomLeft: bottom ? Radius.zero : round,
          bottomRight: bottom ? Radius.zero : round,
        ),
      );
    final bites = Path();
    for (final y in [if (top) 0.0, if (bottom) size.height]) {
      for (final x in [0.0, size.width]) {
        bites.addOval(Rect.fromCircle(center: Offset(x, y), radius: _bite));
      }
    }
    return Path.combine(PathOperation.difference, card, bites);
  }

  @override
  bool shouldReclip(_Notched old) => old.top != top || old.bottom != bottom;
}
