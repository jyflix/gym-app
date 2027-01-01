import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import '../../shared/pay_sheet.dart';
import '../member/renew_sheet.dart';
import 'counter_plate.dart';
import 'join_welcome.dart';
import 'plan_step.dart';
import 'who_step.dart';

enum _Step { who, plan }

/// Signs someone up who stands at the desk: who, which plan, pay. Their plate
/// waits behind the counter meanwhile, and comes up when they are a member.
class JoinScreen extends ConsumerStatefulWidget {
  const JoinScreen({super.key, this.leadId, this.name = '', this.phone = ''});

  /// Continues from someone who asked before.
  final String? leadId;

  /// What was typed into the search already.
  final String name;
  final String phone;

  @override
  ConsumerState<JoinScreen> createState() => _JoinScreenState();
}

class _JoinScreenState extends ConsumerState<JoinScreen> {
  final _form = GlobalKey<FormState>();
  final _plate = GlobalKey();
  late final _name = TextEditingController(text: widget.name);
  late final _phone = TextEditingController(text: widget.phone);
  Goal _goal = Goal.fitter;
  Lead? _lead;
  _Step _step = _Step.who;
  String? _planId;
  String? _code;
  Joined? _joined;

  @override
  void initState() {
    super.initState();
    final gym = ref.read(gymProvider);
    _planId = _firstChoice;
    final lead = widget.leadId == null ? null : gym.lead(widget.leadId!);
    if (lead != null) _use(lead);
  }

  String? get _firstChoice {
    final plans = ref.read(gymProvider).plans.where((p) => p.active);
    return (plans.where((p) => p.popular).firstOrNull ?? plans.firstOrNull)?.id;
  }

  void _use(Lead lead) {
    _lead = lead;
    _name.text = _account?.name ?? lead.name;
    if (ref.read(canProvider(Permission.viewContacts))) {
      _phone.text = _onFile;
    }
    _goal = lead.goal;
    // There is no day pass for them, so it can't stay picked.
    _planId ??= _firstChoice;
  }

  /// The account of the contact, when they have one already.
  Person? get _account => ref.read(gymProvider).personOrNull(_lead?.personId);

  /// The number of the contact that we know.
  String get _onFile => switch (_account?.phone) {
    final phone? when phone.isNotEmpty => phone,
    _ => _lead?.phone ?? '',
  };

  /// What was typed, or what we know when they may not see it.
  String get _number =>
      _phone.text.trim().isEmpty ? _onFile : _phone.text.trim();

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  String get _first => Fmt.firstName(_name.text.trim());

  void _toPlan() {
    if (!(_form.currentState?.validate() ?? false)) {
      Haptics.fire(Haptic.heavy);
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _step = _Step.plan);
  }

  Plan? get _plan => ref.read(gymProvider).planById(_planId);

  int get _price => switch (_plan) {
    final plan? => priceOf(ref, plan, _code),
    _ => ref.read(gymProvider).info.dayPass,
  };

  Future<void> _take() async {
    final plan = _plan;
    final method = await payWith(
      context,
      amount: _price,
      title: '${plan?.name ?? 'Day pass'} for $_first',
      atDesk: true,
    );
    if (method == null || !mounted) return;
    final store = ref.read(gymProvider.notifier);
    Joined? joined;
    attempt(context, () {
      if (plan == null) {
        final payment = store.sellDayPass(
          name: _name.text,
          phone: _number,
          method: method,
        );
        joined = (personId: payment.personId ?? '', payment: payment);
        return;
      }
      // What they put right at the counter goes into their account.
      final name = _name.text.trim();
      if (_account case final who?
          when who.name != name || who.phone != _number) {
        store.savePerson(who.copyWith(name: name, phone: _number));
      }
      final person = store.registerMember(
        name: name,
        phone: _number,
        email: _lead?.email ?? '',
        planId: plan.id,
        method: method,
        goal: _goal,
        code: _code,
        leadId: _lead?.id,
      );
      joined = (
        personId: person.id,
        payment: ref.read(gymProvider).paymentsOf(person.id).first,
      );
    });
    if (joined != null) setState(() => _joined = joined);
  }

  Rect? get _plateRect {
    final box = _plate.currentContext?.findRenderObject();
    return box is RenderBox && box.hasSize
        ? box.localToGlobal(Offset.zero) & box.size
        : null;
  }

  @override
  Widget build(BuildContext context) {
    final joined = _joined;
    final paidByRole = ref.watch(canProvider(Permission.takePayments));
    final may = paidByRole && ref.watch(canProvider(Permission.editMembers));
    if (joined != null) {
      return JoinWelcome(joined: joined, from: _plateRect);
    }
    if (!may) {
      return KScreen(
        children: [
          Needs(
            paidByRole ? Permission.editMembers : Permission.takePayments,
            child: const SizedBox.shrink(),
          ),
        ],
      );
    }
    final member = ref.watch(
      gymProvider.select((g) => g.personOrNull(_lead?.personId)),
    );
    if (member?.role == Role.member) return _Already(who: member!);

    final who = _step == _Step.who;
    final months = _plan?.months;
    return PopScope(
      canPop: who,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) setState(() => _step = _Step.who);
      },
      child: KScreen(
        title: who ? 'Who is joining?' : 'Pick a plan',
        hero: ListenableBuilder(
          listenable: _name,
          builder: (context, _) => Padding(
            padding: const EdgeInsets.only(top: 18),
            child: CounterPlate(
              plateKey: _plate,
              name: _first,
              bottom: months == null
                  ? 'DAY PASS'
                  : months == 1
                  ? '1 MONTH'
                  : '$months MONTHS',
            ),
          ),
        ),
        bottom: who
            ? KButton('Pick a plan', expand: true, onPressed: _toPlan)
            : KButton(
                'Take ${Fmt.money(_price)}',
                expand: true,
                onPressed: _take,
              ),
        children: [
          Reveal(
            key: ValueKey(_step),
            from: Offset(who ? -40 : 40, 0),
            scale: 1,
            child: who
                ? WhoStep(
                    form: _form,
                    name: _name,
                    phone: _phone,
                    goal: _goal,
                    lead: _lead,
                    hidden:
                        _onFile.isNotEmpty &&
                        !ref.watch(canProvider(Permission.viewContacts)),
                    onGoal: (g) => setState(() => _goal = g),
                    onLead: (lead) => setState(() => _use(lead)),
                    onDone: _toPlan,
                  )
                : PlanStep(
                    planId: _planId,
                    code: _code,
                    // A contact would turn up twice in the list with a day pass.
                    dayPass: _lead == null,
                    onPlan: (p) => setState(() => _planId = p.id),
                    onDayPass: () => setState(() => _planId = null),
                    onCode: (c) => setState(() => _code = c),
                  ),
          ),
        ],
      ),
    );
  }
}

/// Somebody else was faster, or the link is an old one.
class _Already extends StatelessWidget {
  const _Already({required this.who});

  final Person who;

  @override
  Widget build(BuildContext context) => KScreen(
    children: [
      EmptyState(
        title: '${who.firstName} is a member already',
        body: 'Joined on ${Fmt.fullDate(who.joined)}.',
        action: 'Open their file',
        onAction: () => context.pushReplacement('/desk/member/${who.id}'),
      ),
    ],
  );
}
