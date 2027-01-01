import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import '../../shared/amount_field.dart';
import '../control/parts.dart';
import 'perks_editor.dart';
import 'plan_preview.dart';
import 'plan_words.dart';

/// Changes one plan, or makes a new one. The plan stands on the floor the way
/// new users see it, and follows every change.
class PlanScreen extends ConsumerStatefulWidget {
  const PlanScreen({super.key, this.id});

  /// Without it, the screen makes a new plan.
  final String? id;

  @override
  ConsumerState<PlanScreen> createState() => _PlanScreenState();
}

class _PlanScreenState extends ConsumerState<PlanScreen> {
  static const _blank = Plan(
    id: '',
    name: '',
    tagline: '',
    price: 0,
    months: 1,
    perks: [],
    freezeDays: 7,
  );

  /// What was changed and not saved yet. Null before the first change.
  Plan? _draft;
  late final TextEditingController _name;
  late final TextEditingController _line;

  Plan? get _stored => ref.read(gymProvider).planById(widget.id);

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: _stored?.name);
    _line = TextEditingController(text: _stored?.tagline);
  }

  @override
  void dispose() {
    _name.dispose();
    _line.dispose();
    super.dispose();
  }

  void _edit(Plan Function(Plan plan) change) =>
      setState(() => _draft = change(_draft ?? _stored ?? _blank));

  void _save(Plan draft) {
    final old = _stored;
    final plan = draft.copyWith(
      name: draft.name.trim(),
      tagline: draft.tagline.trim(),
      // What nobody can pick can't be the one most people pick.
      popular: draft.popular && draft.active,
    );
    final saved = attempt(
      context,
      () => ref.read(gymProvider.notifier).savePlan(plan),
      done: switch (old) {
        _ when !plan.active => '${plan.name} is saved, and not on sale',
        null => '${plan.name} is on sale now',
        final o when o.price != plan.price =>
          '${plan.name} costs ${Fmt.money(plan.price)} from now on',
        _ => '${plan.name} is saved',
      },
    );
    if (saved) _close();
  }

  Future<void> _leave() async {
    final yes = await confirmSheet(
      context,
      title: 'Leave without saving?',
      body: widget.id == null
          ? 'This plan is not saved yet.'
          : 'What you changed about this plan is not saved yet.',
      confirm: 'Leave',
      cancel: 'Keep editing',
    );
    if (yes && mounted) _close();
  }

  /// Forgets the draft first, so nothing holds the screen back.
  void _close() {
    setState(() => _draft = null);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && context.canPop()) context.pop();
    });
  }

  @override
  Widget build(BuildContext context) {
    final stored = ref.watch(gymProvider.select((g) => g.planById(widget.id)));
    final may = ref.watch(canProvider(Permission.managePlans));
    final isNew = widget.id == null;
    if (!may || (stored == null && !isNew)) {
      return KScreen(
        title: isNew ? 'New plan' : 'Plan',
        children: [
          OwnerMay(
            Permission.managePlans,
            child: EmptyState(
              title: 'This plan is gone',
              body: 'The others are still there.',
              action: 'See all plans',
              onAction: () => context.canPop()
                  ? context.pop()
                  : context.pushReplacement('/owner/plans'),
            ),
          ),
        ],
      );
    }
    final plan = _draft ?? stored ?? _blank;
    final changed =
        _draft != null &&
        jsonEncode(plan.toJson()) != jsonEncode((stored ?? _blank).toJson());
    return PopScope(
      canPop: !changed,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _leave();
      },
      child: KScreen(
        title: isNew ? 'New plan' : 'Edit plan',
        hero: Padding(
          padding: const EdgeInsets.only(top: Gap.md),
          child: PlanPreview(plan: plan),
        ),
        bottom: KButton(
          isNew ? 'Add this plan' : 'Save plan',
          expand: true,
          haptic: Haptic.medium,
          onPressed: changed && plan.name.trim().isNotEmpty && plan.price > 0
              ? () => _save(plan)
              : null,
        ),
        children: [
          // First, so the price above stays in sight while it is typed.
          _Price(plan: plan, stored: stored, onChanged: _edit),
          Column(
            spacing: Gap.lg,
            children: [
              KField(
                label: 'Name',
                controller: _name,
                hint: 'Three months',
                maxLength: 24,
                capitalization: TextCapitalization.sentences,
                onChanged: (t) => _edit((p) => p.copyWith(name: t)),
              ),
              KField(
                label: 'Line under the price',
                controller: _line,
                hint: 'Who it is for, in a few words',
                maxLength: 48,
                capitalization: TextCapitalization.sentences,
                onChanged: (t) => _edit((p) => p.copyWith(tagline: t)),
              ),
            ],
          ),
          Section(
            title: 'What they get',
            child: PerksEditor(
              perks: plan.perks,
              onChanged: (perks) => _edit((p) => p.copyWith(perks: perks)),
            ),
          ),
          _Included(plan: plan, onChanged: _edit),
          _Sale(plan: plan, stored: stored, onChanged: _edit),
        ],
      ),
    );
  }
}

typedef _Edit = void Function(Plan Function(Plan plan) change);

/// What it costs and how long it runs, with what that does to members.
class _Price extends ConsumerWidget {
  const _Price({
    required this.plan,
    required this.stored,
    required this.onChanged,
  });

  final Plan plan;
  final Plan? stored;
  final _Edit onChanged;

  String? _effect(int members) {
    final old = stored;
    if (old == null || plan.price <= 0) return null;
    if (old.price == plan.price && old.months == plan.months) return null;
    if (members == 0) return 'New members and the front desk see it at once.';
    return 'New members pay this from now on. '
        '${Fmt.count(members, 'member')} on this plan ${members == 1 ? 'keeps' : 'keep'} '
        'what is paid for, and ${members == 1 ? 'pays' : 'pay'} the new price at '
        'the next renewal.';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(gymProvider.select((g) => g.memberships));
    return Section(
      title: 'Price and length',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AmountField(
            label: plan.months == 1
                ? 'Price for a month'
                : 'Price for all ${plan.months} months',
            hint: 'What they pay at once',
            value: plan.price,
            onChanged: (v) => onChanged((p) => p.copyWith(price: v)),
          ),
          const V(Gap.md),
          KGroup(
            children: [
              SettingRow(
                title: 'How many months',
                control: KStepper(
                  value: plan.months.toDouble(),
                  label: 'months',
                  min: 1,
                  max: 24,
                  compact: true,
                  onChanged: (v) =>
                      onChanged((p) => p.copyWith(months: v.round())),
                ),
              ),
            ],
          ),
          Effect(
            _effect(
              stored == null ? 0 : membersOn(ref.read(gymProvider), plan.id),
            ),
          ),
        ],
      ),
    );
  }
}

/// What the app hands out by itself when someone buys the plan.
class _Included extends StatelessWidget {
  const _Included({required this.plan, required this.onChanged});

  final Plan plan;
  final _Edit onChanged;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    Widget count(
      String title,
      String label,
      int value,
      int max,
      Plan Function(Plan plan, int value) put,
    ) => SettingRow(
      title: title,
      control: KStepper(
        value: value.toDouble(),
        label: label,
        max: max.toDouble(),
        compact: true,
        onChanged: (v) => onChanged((p) => put(p, v.round())),
      ),
    );
    return Section(
      title: 'Included',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          KGroup(
            children: [
              count(
                'Training sessions',
                'training sessions',
                plan.ptSessions,
                60,
                (p, v) => p.copyWith(ptSessions: v),
              ),
              count(
                'Guest passes',
                'guest passes',
                plan.guestPasses,
                30,
                (p, v) => p.copyWith(guestPasses: v),
              ),
              count(
                'Pause days',
                'pause days',
                plan.freezeDays,
                90,
                (p, v) => p.copyWith(freezeDays: v),
              ),
            ],
          ),
          const V(Gap.md),
          Text(
            'Sessions and pause days are theirs the moment they pay. Write '
            'them in the list above too, so people see them.',
            style: KType.caption.size(14).tint(k.muted),
          ),
        ],
      ),
    );
  }
}

/// Whether people can pick it, and whether it stands out.
class _Sale extends ConsumerWidget {
  const _Sale({
    required this.plan,
    required this.stored,
    required this.onChanged,
  });

  final Plan plan;
  final Plan? stored;
  final _Edit onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plans = ref.watch(gymProvider.select((g) => g.plans));
    final star = plans
        .where((p) => p.popular && p.active && p.id != plan.id)
        .firstOrNull;
    final wasOn = stored?.active ?? false;
    return Section(
      title: 'In the app',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          KGroup(
            children: [
              SettingRow(
                title: 'On sale',
                subtitle: 'New users and the front desk can pick it.',
                control: KSwitch(
                  value: plan.active,
                  label: 'On sale',
                  onChanged: (v) => onChanged((p) => p.copyWith(active: v)),
                ),
              ),
              SettingRow(
                title: 'Most picked',
                subtitle: 'People see it first. Only one plan can have this.',
                control: KSwitch(
                  value: plan.popular && plan.active,
                  label: 'Most picked',
                  onChanged: plan.active
                      ? (v) => onChanged((p) => p.copyWith(popular: v))
                      : null,
                ),
              ),
            ],
          ),
          Effect(
            wasOn && !plan.active
                ? 'Nobody can pick it any more. Who has it keeps it, also when it renews.'
                : plan.active && plan.popular && star != null
                ? 'It takes the place of ${star.name}.'
                : null,
          ),
        ],
      ),
    );
  }
}
