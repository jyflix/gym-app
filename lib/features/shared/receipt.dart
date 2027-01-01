import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../data/data.dart';

/// A paper receipt with a torn edge.
///
/// With [printing] it comes out of a printer slot line by line.
class ReceiptPaper extends StatefulWidget {
  const ReceiptPaper({
    super.key,
    required this.payment,
    required this.club,
    this.cashier,
    this.printing = false,
  });

  final Payment payment;
  final GymInfo club;

  /// Who took the payment. Null when it was paid in the app.
  final String? cashier;
  final bool printing;

  @override
  State<ReceiptPaper> createState() => _ReceiptPaperState();
}

class _ReceiptPaperState extends State<ReceiptPaper>
    with SingleTickerProviderStateMixin {
  late final AnimationController _out = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  );
  bool _started = false;
  int _line = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (!widget.printing || Motion.reduced(context)) {
      _out.value = 1;
      return;
    }
    _out.addListener(() {
      // The printer clicks with every line.
      final line = (_out.value * 9).floor();
      if (line > _line) {
        _line = line;
        Haptics.fire(Haptic.select);
      }
    });
    _out.forward();
  }

  @override
  void dispose() {
    _out.dispose();
    super.dispose();
  }

  /// Paper moves in little steps, the way printers feed it.
  static double _feed(double t) {
    const steps = 9;
    final x = t * steps;
    final whole = x.floorToDouble();
    return (whole + Curves.easeInOut.transform(x - whole)) / steps;
  }

  @override
  Widget build(BuildContext context) {
    final paper = _Paper(
      payment: widget.payment,
      club: widget.club,
      cashier: widget.cashier,
    );
    if (!widget.printing) return paper;
    final k = context.k;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          height: 13,
          decoration: BoxDecoration(
            color: k.isDark ? k.raised : k.floor,
            borderRadius: BorderRadius.circular(7),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: ClipRect(
            child: AnimatedBuilder(
              animation: _out,
              builder: (context, child) => Align(
                alignment: Alignment.bottomCenter,
                heightFactor: _feed(_out.value).clamp(.001, 1),
                child: child,
              ),
              child: paper,
            ),
          ),
        ),
      ],
    );
  }
}

class _Paper extends StatelessWidget {
  const _Paper({
    required this.payment,
    required this.club,
    required this.cashier,
  });

  final Payment payment;
  final GymInfo club;
  final String? cashier;

  static const _ink = Color(0xFF1C2026);
  static const _soft = Color(0xFF5C6570);

  @override
  Widget build(BuildContext context) {
    Widget row(String a, String b, {TextStyle? style, Color color = _ink}) =>
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 3.5),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(a, style: (style ?? KType.caption).tint(color)),
              ),
              const H(12),
              Text(b, style: (style ?? KType.caption).tabular.tint(color)),
            ],
          ),
        );
    final p = payment;
    return PhysicalShape(
      clipper: const _TornEdge(),
      color: const Color(0xFFFDFDFB),
      elevation: 3,
      shadowColor: Colors.black.withValues(alpha: .5),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 30),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              club.name,
              textAlign: TextAlign.center,
              style: KType.title.flex(weight: 880, width: 125).tint(_ink),
            ),
            const V(3),
            for (final line in [
              club.address,
              [
                club.phone,
                club.email,
              ].where((way) => way.isNotEmpty).join(', '),
            ])
              if (line.isNotEmpty)
                Text(
                  line,
                  textAlign: TextAlign.center,
                  style: KType.micro.weight(460).tint(_soft),
                ),
            const V(14),
            row(
              '${Fmt.fullDate(p.at)}, ${Fmt.time(p.at)}',
              p.number,
              color: _soft,
            ),
            row(
              p.who,
              cashier == null ? 'In the app' : 'By $cashier',
              color: _soft,
            ),
            const _Dashes(),
            for (final l in p.lines)
              row(
                l.qty == 1 ? l.name : '${l.qty} × ${l.name}',
                Fmt.money(l.total),
                style: KType.strong.size(14.5),
              ),
            if (p.discount > 0)
              row(
                'Discount',
                Fmt.money(-p.discount),
                style: KType.strong.size(14.5),
              ),
            const _Dashes(),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Text(
                    p.refunded ? 'Refunded' : 'Paid by ${p.method.label}',
                    style: KType.label.tint(_ink),
                  ),
                ),
                Text(
                  Fmt.money(p.amount),
                  style: KType.figure
                      .tint(_ink)
                      .copyWith(
                        decoration: p.refunded
                            ? TextDecoration.lineThrough
                            : null,
                      ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Dashes extends StatelessWidget {
  const _Dashes();

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.symmetric(vertical: 10),
    child: CustomPaint(size: Size(double.infinity, 1), painter: _DashPainter()),
  );
}

class _DashPainter extends CustomPainter {
  const _DashPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = const Color(0xFFB8BFC7)
      ..strokeWidth = 1.2;
    for (var x = 0.0; x < size.width; x += 7) {
      canvas.drawLine(Offset(x, 0), Offset(x + 4, 0), p);
    }
  }

  @override
  bool shouldRepaint(_DashPainter old) => false;
}

class _TornEdge extends CustomClipper<Path> {
  const _TornEdge();

  @override
  Path getClip(Size size) {
    const tooth = 9.0;
    final path = Path()
      ..lineTo(size.width, 0)
      ..lineTo(size.width, size.height - tooth * .7);
    final n = math.max(1, (size.width / tooth).round());
    final w = size.width / n;
    for (var i = 0; i < n; i++) {
      final x = size.width - w * i;
      path
        ..lineTo(x - w / 2, size.height)
        ..lineTo(x - w, size.height - tooth * .7);
    }
    return path..close();
  }

  @override
  bool shouldReclip(_TornEdge old) => false;
}

/// Opens the receipt of [payment].
Future<void> openReceipt(
  BuildContext context,
  WidgetRef ref,
  Payment payment, {
  bool printing = false,
}) {
  final gym = ref.read(gymProvider);
  return showReceipt(
    context,
    payment: payment,
    club: gym.info,
    cashier: gym.personOrNull(payment.by)?.firstName,
    printing: printing,
  );
}

/// Says that a payment went through and offers its receipt.
void paidToast(
  BuildContext context,
  WidgetRef ref,
  String text,
  Payment payment,
) {
  final gym = ref.read(gymProvider);
  // The message may outlive the screen it came from.
  final app = Navigator.of(context, rootNavigator: true);
  KToast.show(
    context,
    text,
    action: 'Receipt',
    onAction: () {
      if (!app.mounted) return;
      showReceipt(
        app.context,
        payment: payment,
        club: gym.info,
        cashier: gym.personOrNull(payment.by)?.firstName,
        printing: true,
      );
    },
    stay: const Duration(seconds: 5),
  );
}

/// Opens a receipt in a sheet.
Future<void> showReceipt(
  BuildContext context, {
  required Payment payment,
  required GymInfo club,
  String? cashier,
  bool printing = false,
}) => showKSheet<void>(
  context,
  title: 'Receipt',
  builder: (context) => ReceiptPaper(
    payment: payment,
    club: club,
    cashier: cashier,
    printing: printing,
  ),
);
