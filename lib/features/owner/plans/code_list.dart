import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import 'code_sheet.dart';
import 'plan_words.dart';

/// Every discount code. The ring fills up as people use it, and the switch
/// stops it at once.
class CodeList extends ConsumerWidget {
  const CodeList({super.key});

  void _switch(BuildContext context, WidgetRef ref, Promo p, bool on) {
    void set(bool on) => ref
        .read(gymProvider.notifier)
        .savePromo(
          // What was used in the meantime counts.
          (ref.read(gymProvider).promo(p.id) ?? p).copyWith(active: on),
        );
    attempt(
      context,
      () => set(on),
      done: on ? '${p.id} works again' : '${p.id} stops working now',
      action: 'Undo',
      onAction: () => set(!on),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final promos = codesInOrder(ref.watch(gymProvider.select((g) => g.promos)));
    if (promos.isEmpty) {
      return EmptyState(
        title: 'No codes yet',
        body: 'A code takes some of the price off, for a while.',
        action: 'Make a code',
        onAction: () => newCode(context),
      );
    }
    return KGroup(
      indent: 82,
      children: [
        for (final p in promos)
          _Code(
            key: ValueKey(p.id),
            promo: p,
            onSwitch: (on) => _switch(context, ref, p, on),
          ),
      ],
    );
  }
}

class _Code extends StatelessWidget {
  const _Code({super.key, required this.promo, required this.onSwitch});

  final Promo promo;
  final ValueChanged<bool> onSwitch;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final p = promo;
    final over = !now().isBefore(p.ends) || p.used >= p.limit;
    final works = p.worksAt(now());
    return Pressable(
      onTap: () => editCode(context, p),
      scale: .985,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: Gap.lg,
          vertical: Gap.md,
        ),
        child: Row(
          children: [
            PlateRing(
              value: p.limit == 0 ? 1 : p.used / p.limit,
              size: 54,
              thickness: 5,
              mass: Mass.kg15,
              color: works ? k.accent : k.faint,
              label: '${p.percent} percent off, used',
              child: MediaQuery.withNoTextScaling(
                child: Text(
                  '${p.percent}%',
                  style: KType.figure.size(15).tint(works ? k.ink : k.muted),
                ),
              ),
            ),
            const H(Gap.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // A code is one word, so it shrinks and never breaks.
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(p.id, style: KType.strong.tint(k.ink)),
                  ),
                  const V(2),
                  Text(
                    '${stateOfCode(p)}\n${p.used} of ${p.limit} used',
                    style: KType.caption.tint(k.muted),
                  ),
                ],
              ),
            ),
            const H(Gap.md),
            if (over)
              Icon(Ph.caretRight, size: 16, color: k.faint)
            else
              KSwitch(value: p.active, label: p.id, onChanged: onSwitch),
          ],
        ),
      ),
    );
  }
}
