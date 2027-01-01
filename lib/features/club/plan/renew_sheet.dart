import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import '../../shared/pay_sheet.dart';
import '../../shared/plan_picker.dart';

/// Lets a member renew or switch plans and pays for it. Returns the payment, or
/// null when nothing was bought.
Future<Payment?> renewPlan(BuildContext context, WidgetRef ref) async {
  final gym = ref.read(gymProvider);
  final me = ref.read(meProvider);
  if (me == null) return null;
  final mine = gym.memberships[me.id];
  final left = mine == null ? 0 : daysBetween(now(), mine.end);
  final choice = _Choice(
    ref.read(gymProvider.notifier),
    gym.planById(mine?.planId) ??
        gym.plans.firstWhere((p) => p.popular, orElse: () => gym.plans.first),
  );
  final payment = await showKSheet<Payment>(
    context,
    title: mine == null ? 'Pick a plan' : 'Renew or change',
    subtitle: left > 0
        ? 'Your ${Fmt.count(left, 'day')} stay. The new time comes on top.'
        : null,
    builder: (context) => _Plans(
      choice: choice,
      plans: gym.plans,
      current: mine?.planId,
      left: left,
      base: left > 0 ? mine!.end : now(),
      lostWith: (plan) => gym.lostWith(plan.id, me.id).length,
    ),
    footer: (context) => _PayButton(choice: choice),
  );
  // The sheet still shows the choice while it slides away.
  Future.delayed(const Duration(milliseconds: 400), choice.dispose);
  return payment;
}

/// The picked plan and code, shared by the list and the button below it.
class _Choice extends ChangeNotifier {
  _Choice(this._store, this._plan);

  final GymStore _store;
  Plan _plan;
  String? _code;
  String? _problem;
  int _misses = 0;

  Plan get plan => _plan;

  /// A code that works.
  String? get code => _code;

  /// Why the last code did not work.
  String? get problem => _problem;
  int get misses => _misses;

  ({int price, int discount}) get quote {
    try {
      return _store.quote(_plan.id, code: _code);
    } on GymRule {
      // The code ran out while the sheet was open.
      return (price: _plan.price, discount: 0);
    }
  }

  void pick(Plan plan) {
    _plan = plan;
    notifyListeners();
  }

  /// Forgets a code once its text has changed.
  void edited(String text) {
    if (_code == null && _problem == null || text.trim() == _code) return;
    _code = _problem = null;
    notifyListeners();
  }

  void tryCode(String code) {
    _problem = null;
    _code = null;
    if (code.isNotEmpty) {
      try {
        _store.quote(_plan.id, code: code);
        _code = code;
      } on GymRule catch (rule) {
        _problem = rule.message;
        _misses++;
      }
    }
    notifyListeners();
  }
}

class _Plans extends StatefulWidget {
  const _Plans({
    required this.choice,
    required this.plans,
    required this.current,
    required this.left,
    required this.base,
    required this.lostWith,
  });

  final _Choice choice;
  final List<Plan> plans;
  final String? current;

  /// Days that are paid for already.
  final int left;

  /// The day the new time starts.
  final DateTime base;

  /// Booked classes that are outside the hours of a plan.
  final int Function(Plan plan) lostWith;

  @override
  State<_Plans> createState() => _PlansState();
}

class _PlansState extends State<_Plans> {
  final _code = TextEditingController();

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  void _apply() {
    FocusScope.of(context).unfocus();
    _code.text = _code.text.trim().toUpperCase();
    widget.choice.tryCode(_code.text);
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return ListenableBuilder(
      listenable: widget.choice,
      builder: (context, _) {
        final choice = widget.choice;
        final plan = choice.plan;
        final until = addMonths(widget.base, plan.months);
        final lost = widget.lostWith(plan);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PlanPicker(
              plans: widget.plans,
              value: plan.id,
              current: widget.current,
              onChanged: choice.pick,
            ),
            // The days that are left move over to the new plan.
            SmoothSize(
              duration: Motion.base,
              alignment: Alignment.topLeft,
              child: widget.left <= 0 || plan.id == widget.current
                  ? const SizedBox(width: double.infinity)
                  : Padding(
                      padding: const EdgeInsets.only(top: Gap.md),
                      child: Text(
                        [
                          '${plan.name} starts today. It also counts for the ${Fmt.count(widget.left, 'day')} you have left.',
                          if (lost > 0)
                            '${Fmt.count(lost, 'class you booked is', 'classes you booked are')} outside its hours and ${lost == 1 ? 'goes' : 'go'} to someone else.',
                        ].join(' '),
                        style: KType.caption.tint(k.warn),
                      ),
                    ),
            ),
            const V(Gap.xl),
            Shake(
              times: choice.misses,
              child: KField(
                label: 'Code',
                hint: 'Only if you have one',
                controller: _code,
                capitalization: TextCapitalization.characters,
                textInputAction: TextInputAction.done,
                inputFormatters: [LengthLimitingTextInputFormatter(20)],
                onChanged: choice.edited,
                onSubmitted: (_) => _apply(),
                suffix: Padding(
                  padding: const EdgeInsets.only(right: 5),
                  child: choice.code == null
                      ? KButton(
                          'Apply',
                          kind: KButtonKind.ghost,
                          size: KButtonSize.small,
                          onPressed: _apply,
                        )
                      : Padding(
                          padding: const EdgeInsets.all(8),
                          child: StatusTag(
                            '${Fmt.money(choice.quote.discount)} off',
                            tone: Tone.good,
                            icon: Ph.check,
                          ),
                        ),
                ),
              ),
            ),
            SmoothSize(
              duration: Motion.base,
              alignment: Alignment.topLeft,
              child: choice.problem == null
                  ? const SizedBox(width: double.infinity)
                  : Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        choice.problem!,
                        style: KType.caption.tint(k.bad),
                      ),
                    ),
            ),
            const V(Gap.lg),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Covers you until',
                    style: KType.body.tint(k.muted),
                  ),
                ),
                AnimatedSwitcher(
                  duration: Motion.base,
                  child: Text(
                    Fmt.fullDate(until),
                    key: ValueKey(until),
                    style: KType.heading.tint(k.ink),
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}

class _PayButton extends ConsumerStatefulWidget {
  const _PayButton({required this.choice});

  final _Choice choice;

  @override
  ConsumerState<_PayButton> createState() => _PayButtonState();
}

class _PayButtonState extends ConsumerState<_PayButton> {
  Future<void> _pay() async {
    final choice = widget.choice;
    final store = ref.read(gymProvider.notifier);
    // A code may run out while the sheet is open. They hear it before they pay.
    if (!attempt(
      context,
      () => store.quote(choice.plan.id, code: choice.code),
    )) {
      return choice.tryCode('');
    }
    final method = await payWith(
      context,
      amount: choice.quote.price,
      title: choice.plan.name,
    );
    if (method == null || !mounted) return;
    Payment? payment;
    final ok = attempt(
      context,
      () => payment = store.buyPlan(choice.plan.id, method, code: choice.code),
    );
    if (ok && mounted) Navigator.pop(context, payment);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.choice,
    builder: (context, _) => KButton(
      'Pay ${Fmt.money(widget.choice.quote.price)}',
      expand: true,
      onPressed: _pay,
    ),
  );
}
