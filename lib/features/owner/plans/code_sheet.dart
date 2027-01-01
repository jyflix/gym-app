import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import '../control/parts.dart';

/// Makes a new discount code.
Future<void> newCode(BuildContext context) => showKSheet<void>(
  context,
  title: 'New code',
  builder: (context) => const _CodeSheet(code: null),
);

/// Changes what [code] takes off, how often and until when.
Future<void> editCode(BuildContext context, Promo code) => showKSheet<void>(
  context,
  title: code.id,
  builder: (context) => _CodeSheet(code: code),
);

class _CodeSheet extends ConsumerStatefulWidget {
  const _CodeSheet({required this.code});

  final Promo? code;

  @override
  ConsumerState<_CodeSheet> createState() => _CodeSheetState();
}

class _CodeSheetState extends ConsumerState<_CodeSheet> {
  final _text = TextEditingController();
  late int _percent = widget.code?.percent ?? 10;
  late int _limit = math.max(widget.code?.limit ?? 50, _least);
  late DateTime _ends = _running ?? _inDays(30);

  /// Leaves room for more uses than there were.
  late final int _least = (((widget.code?.used ?? 0) ~/ 10) + 1) * 10;

  /// When the code ends now, while that is still to come.
  DateTime? get _running => switch (widget.code?.ends) {
    final ends? when now().isBefore(ends) => ends,
    _ => null,
  };

  static DateTime _inDays(int days) {
    final t = now();
    return DateTime(t.year, t.month, t.day + days, 23, 59);
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  /// Why it can't be saved. Null when it can, or when nothing is typed yet.
  String? _wrong(String id) {
    if (widget.code != null || id.isEmpty) return null;
    if (ref.read(gymProvider).promo(id) != null) {
      return '$id is taken. Change that one, or think of another word.';
    }
    return null;
  }

  void _save(String id) {
    final old = widget.code;
    // Somebody may have used it while this was open.
    final used = old == null ? 0 : ref.read(gymProvider).promo(id)?.used ?? 0;
    final saved = attempt(
      context,
      () => ref
          .read(gymProvider.notifier)
          .savePromo(
            Promo(
              id: id,
              percent: _percent,
              ends: _ends,
              used: used,
              limit: _limit,
            ),
            fresh: old == null,
          ),
      done: '$id works until ${Fmt.fullDate(_ends)}',
    );
    if (saved) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final old = widget.code;
    final id = old?.id ?? _text.text.trim().toUpperCase();
    final wrong = _wrong(id);
    final plans = ref.watch(gymProvider.select((g) => g.plans));
    final sold = [
      for (final p in plans)
        if (p.active) p,
    ];
    final plan = sold.where((p) => p.popular).firstOrNull ?? sold.firstOrNull;
    final running = _running;
    final ends = [
      if (running != null) ('As it is', running),
      ('2 weeks', _inDays(14)),
      ('A month', _inDays(30)),
      ('3 months', _inDays(90)),
    ];
    final changed =
        old == null ||
        !old.worksAt(now()) ||
        _percent != old.percent ||
        _limit != old.limit ||
        _ends != old.ends;
    Widget line(String title, Widget control) => Row(
      children: [
        Expanded(child: Text(title, style: KType.strong.tint(k.ink))),
        control,
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (plan != null) ...[
          _Saving(plan: plan, percent: _percent),
          const V(Gap.xl),
        ],
        if (old == null) ...[
          KField(
            label: 'Code',
            controller: _text,
            hint: 'SPRING',
            helper: 'What people type. 3 letters or numbers at least.',
            maxLength: 16,
            capitalization: TextCapitalization.characters,
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp('[a-zA-Z0-9]')),
              const _Capitals(),
            ],
            onChanged: (_) => setState(() {}),
          ),
          Effect(
            wrong,
            tone: Tone.warn,
            padding: const EdgeInsets.only(top: Gap.sm),
          ),
          const V(Gap.lg),
        ],
        line(
          'Off the price',
          KStepper(
            value: _percent.toDouble(),
            label: 'percent off',
            min: 5,
            max: 90,
            step: 5,
            format: (v) => '${v.round()}%',
            onChanged: (v) => setState(() => _percent = v.round()),
          ),
        ),
        const V(Gap.md),
        line(
          'How many times',
          KStepper(
            value: _limit.toDouble(),
            label: 'uses',
            min: _least.toDouble(),
            max: 990,
            step: 10,
            onChanged: (v) => setState(() => _limit = v.round()),
          ),
        ),
        const V(Gap.lg),
        Text('How long', style: KType.strong.tint(k.ink)),
        const V(Gap.sm),
        Wrap(
          spacing: Gap.sm,
          children: [
            for (final (word, day) in ends)
              KChip(
                word,
                selected: _ends == day,
                onTap: () => setState(() => _ends = day),
              ),
          ],
        ),
        const V(4),
        Text(
          'The last day is ${Fmt.fullDate(_ends)}.',
          style: KType.caption.size(14).tint(k.muted),
        ),
        const V(Gap.xl),
        KButton(
          old == null
              ? 'Make this code'
              : old.worksAt(now())
              ? 'Save'
              : 'Save and switch on',
          expand: true,
          haptic: Haptic.medium,
          onPressed: id.length < 3 || wrong != null || !changed
              ? null
              : () => _save(id),
        ),
      ],
    );
  }
}

/// What the code does to the plan most people pick. The price rolls down.
class _Saving extends StatelessWidget {
  const _Saving({required this.plan, required this.percent});

  final Plan plan;
  final int percent;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    // The same sum as at the checkout.
    final price = plan.price - (plan.price * percent / 100).round();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FitLine(
          height: 54,
          alignment: Alignment.centerLeft,
          child: RollingNumber(
            price,
            format: Fmt.money,
            rollIn: false,
            style: KType.hero.size(52).tint(k.ink),
          ),
        ),
        const V(2),
        Text(
          'for ${plan.name}, instead of ${Fmt.money(plan.price)}',
          style: KType.body.tint(k.muted),
        ),
      ],
    );
  }
}

/// Codes are written in capitals, however they are typed.
class _Capitals extends TextInputFormatter {
  const _Capitals();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue old,
    TextEditingValue next,
  ) => next.copyWith(text: next.text.toUpperCase());
}
