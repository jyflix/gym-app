import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/actions.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import '../shared/pay_sheet.dart';

/// A bar loaded with prepaid sessions: one plate for each, bigger ones for five
/// and ten.
class _SessionBar extends StatelessWidget {
  const _SessionBar(this.sessions, {required this.delay});

  final int sessions;
  final Duration delay;

  /// More do not fit on the bar.
  static const _most = 9;

  @override
  Widget build(BuildContext context) {
    final plates = [
      for (var i = 0; i < sessions ~/ 10; i++) 25.0,
      if (sessions % 10 >= 5) 15.0,
      for (var i = 0; i < sessions % 5; i++) 10.0,
    ].take(_most).toList();
    return ExcludeSemantics(
      child: Barbell(
        perSide: plates,
        colors: List.filled(plates.length, context.k.plate),
        height: 74,
        delay: delay,
      ),
    );
  }
}

/// Prepaid hours with a coach, as plates on a bar. Buy more and they slide on.
class Prepaid extends ConsumerWidget {
  const Prepaid({super.key, required this.coach, required this.memberId});

  final Person coach;
  final String memberId;

  Future<void> _buy(BuildContext context, WidgetRef ref) async {
    final choice = await showKSheet<_Pack>(
      context,
      title: 'Hours with ${coach.firstName}',
      subtitle: 'Paid now, used whenever you like.',
      builder: (context) => _Packs(coach: coach, memberId: memberId),
    );
    if (choice == null || !context.mounted) return;
    final method = await payWith(
      context,
      amount: choice.price,
      title: Fmt.count(choice.sessions, 'session'),
    );
    if (method == null || !context.mounted) return;
    attempt(
      context,
      () => ref
          .read(gymProvider.notifier)
          .buyTraining(coach.id, choice.sessions, method),
      done: '${Fmt.count(choice.sessions, 'session')} on your account',
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    final left = ref.watch(
      gymProvider.select((g) => g.profileOf(memberId).ptCredits),
    );
    final sells = ref.watch(
      gymProvider.select((g) => (g.staff[coach.id]?.sessionRate ?? 0) > 0),
    );
    return KCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SessionBar(left, delay: const Duration(milliseconds: 420)),
          const V(Gap.lg),
          Row(
            children: [
              RollingNumber(
                left,
                style: KType.figure.tint(k.ink),
                semanticLabel: '$left',
              ),
              const H(10),
              Expanded(
                child: Text(
                  left == 1 ? 'prepaid session left' : 'prepaid sessions left',
                  style: KType.body.tint(k.muted),
                ),
              ),
              if (sells)
                KButton(
                  'Get more',
                  size: KButtonSize.small,
                  kind: KButtonKind.tonal,
                  onPressed: () => _buy(context, ref),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

typedef _Pack = ({int sessions, int price, int saved});

/// One, five or ten. The bar shows what you will have.
class _Packs extends ConsumerStatefulWidget {
  const _Packs({required this.coach, required this.memberId});

  final Person coach;
  final String memberId;

  @override
  ConsumerState<_Packs> createState() => _PacksState();
}

class _PacksState extends ConsumerState<_Packs> {
  late final List<_Pack> _packs = [
    for (final n in const [1, 5, 10]) _pack(n),
  ];
  late _Pack _pick = _packs[1];

  /// Ten or more are 10% off.
  _Pack _pack(int n) {
    final rate = ref.read(gymProvider).staff[widget.coach.id]?.sessionRate ?? 0;
    final sum = rate * n;
    final saved = n >= 10 ? (sum * .1).round() : 0;
    return (sessions: n, price: sum - saved, saved: saved);
  }

  @override
  Widget build(BuildContext context) {
    final left = ref.read(gymProvider).profileOf(widget.memberId).ptCredits;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SessionBar(
          left + _pick.sessions,
          delay: const Duration(milliseconds: 260),
        ),
        const V(Gap.lg),
        for (final p in _packs) ...[
          _PackTile(
            pack: p,
            selected: p == _pick,
            onTap: () => setState(() => _pick = p),
          ),
          const V(Gap.sm),
        ],
        const V(Gap.sm),
        KButton(
          'Continue',
          expand: true,
          onPressed: () => Navigator.pop(context, _pick),
        ),
      ],
    );
  }
}

class _PackTile extends StatelessWidget {
  const _PackTile({
    required this.pack,
    required this.selected,
    required this.onTap,
  });

  final _Pack pack;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Pressable(
      onTap: onTap,
      selected: selected,
      haptic: Haptic.select,
      scale: .98,
      radius: Corner.card,
      child: AnimatedContainer(
        duration: Motion.base,
        padding: const EdgeInsets.fromLTRB(16, 13, 16, 13),
        decoration: BoxDecoration(
          color: selected ? k.accentSoft : k.surface,
          borderRadius: BorderRadius.circular(Corner.card),
          border: Border.all(
            width: 2,
            color: selected ? k.accentInk : Colors.transparent,
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    Fmt.count(pack.sessions, 'session'),
                    style: KType.heading.tint(k.ink),
                  ),
                  if (pack.saved > 0)
                    StatusTag(
                      'Save ${Fmt.money(pack.saved)}',
                      tone: Tone.accent,
                    ),
                ],
              ),
            ),
            const H(Gap.md),
            Text(Fmt.money(pack.price), style: KType.heading.tint(k.ink)),
          ],
        ),
      ),
    );
  }
}
