import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../domain/domain.dart';

/// Asks how someone pays, plays the payment and returns the method once it went
/// through. Returns null when it is closed before that. Once it says "Paid" it is
/// paid, however the sheet goes away.
///
/// [atDesk] is for staff taking money: it offers cash and says "Take".
Future<PayMethod?> payWith(
  BuildContext context, {
  required int amount,
  required String title,
  bool atDesk = false,
}) async {
  PayMethod? paid;
  await showKSheet<void>(
    context,
    title: title,
    builder: (context) => _PaySheet(
      amount: amount,
      atDesk: atDesk,
      onPaid: (method) => paid = method,
    ),
  );
  return paid;
}

enum _Stage { choose, working, paid }

class _PaySheet extends StatefulWidget {
  const _PaySheet({
    required this.amount,
    required this.atDesk,
    required this.onPaid,
  });

  final int amount;
  final bool atDesk;
  final ValueChanged<PayMethod> onPaid;

  @override
  State<_PaySheet> createState() => _PaySheetState();
}

class _PaySheetState extends State<_PaySheet> {
  PayMethod _method = PayMethod.upi;
  _Stage _stage = _Stage.choose;

  static IconData _icon(PayMethod m) => switch (m) {
    PayMethod.upi => Ph.deviceMobile,
    PayMethod.card => Ph.creditCard,
    PayMethod.cash => Ph.money,
  };

  String _hint(PayMethod m) => switch (m) {
    PayMethod.upi =>
      widget.atDesk ? 'They scan the code on the counter' : 'Any UPI app',
    PayMethod.card => widget.atDesk ? 'Tap or insert' : 'Card ending in 4412',
    PayMethod.cash => 'Count it into the till',
  };

  Future<void> _pay() async {
    final sheet = ModalRoute.of(context);
    setState(() => _stage = _Stage.working);
    await Future<void>.delayed(
      Duration(milliseconds: _method == PayMethod.cash ? 350 : 1100),
    );
    // It is still around for a moment while it slides away.
    if (!mounted || !(sheet?.isActive ?? true)) return;
    Haptics.fire(Haptic.heavy);
    widget.onPaid(_method);
    setState(() => _stage = _Stage.paid);
    await Future<void>.delayed(const Duration(milliseconds: 850));
    if (mounted && (sheet?.isCurrent ?? true)) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final methods = widget.atDesk
        ? PayMethod.values
        : const [PayMethod.upi, PayMethod.card];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: RollingNumber(
            widget.amount,
            format: Fmt.money,
            style: KType.hero.size(50).tint(k.ink),
          ),
        ),
        const V(Gap.xl),
        SmoothSize(
          duration: Motion.base,
          child: _stage == _Stage.choose
              ? KGroup(
                  indent: 70,
                  children: [
                    for (final m in methods)
                      KRow(
                        title: m.label,
                        subtitle: _hint(m),
                        leading: IconWell(
                          _icon(m),
                          tone: m == _method ? Tone.accent : Tone.neutral,
                        ),
                        trailing: _Radio(on: m == _method),
                        onTap: () {
                          Haptics.fire(Haptic.select);
                          setState(() => _method = m);
                        },
                      ),
                  ],
                )
              : SizedBox(
                  height: 132,
                  child: Center(child: _Progress(done: _stage == _Stage.paid)),
                ),
        ),
        const V(Gap.xl),
        KButton(
          switch (_stage) {
            _Stage.choose =>
              '${widget.atDesk ? 'Take' : 'Pay'} ${Fmt.money(widget.amount)}',
            _Stage.working => 'Working',
            _Stage.paid => 'Paid',
          },
          expand: true,
          busy: _stage == _Stage.working,
          onPressed: _stage == _Stage.choose ? _pay : () {},
        ),
        const V(Gap.sm),
        Text(
          'This is a demo. No money moves.',
          textAlign: TextAlign.center,
          style: KType.caption.tint(k.muted),
        ),
      ],
    );
  }
}

class _Radio extends StatelessWidget {
  const _Radio({required this.on});

  final bool on;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return SpringBuilder(
      to: on ? 1 : 0,
      builder: (context, v, _) => Container(
        width: 26,
        height: 26,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            width: 2,
            color: Color.lerp(k.line, k.accent, v.clamp(0, 1))!,
          ),
        ),
        child: Transform.scale(
          scale: v.clamp(0, 1.3),
          child: Container(
            width: 14,
            height: 14,
            decoration: BoxDecoration(shape: BoxShape.circle, color: k.accent),
          ),
        ),
      ),
    );
  }
}

/// A plate spins while the payment runs and stops upright with a tick.
class _Progress extends StatelessWidget {
  const _Progress({required this.done});

  final bool done;

  @override
  Widget build(BuildContext context) => CrossFade(
    duration: Motion.base,
    transitionBuilder: (child, a) => ScaleTransition(
      scale: CurvedAnimation(parent: a, curve: Curves.easeOutBack),
      child: FadeTransition(opacity: a, child: child),
    ),
    child: done
        ? const PlateMark(key: ValueKey('done'), icon: Ph.check, size: 84)
        : const SpinningPlate(key: ValueKey('run'), size: 64),
  );
}
