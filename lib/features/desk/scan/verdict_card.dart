import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import '../../shared/receipt.dart';
import '../member/bills.dart';
import '../member/plan_words.dart';
import '../member/renew_sheet.dart';
import 'fix.dart';
import 'verdict.dart';
import 'verdict_body.dart';

/// The answer of the gate, below the portrait: who it is, in or not, and what to
/// do about it.
class VerdictCard extends ConsumerWidget {
  const VerdictCard({
    super.key,
    required this.verdict,
    required this.onFixed,
    required this.onBusy,
    required this.onFile,
  });

  final Verdict verdict;
  final ValueChanged<Fixed> onFixed;

  /// Something else needs the desk's attention now, so don't leave yet.
  final VoidCallback onBusy;
  final VoidCallback onFile;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    final who = verdict.person;
    final plan = who == null
        ? null
        : ref.watch(gymProvider.select((g) => planWords(g, who)));
    return Padding(
      padding: EdgeInsets.fromLTRB(20, who == null ? 24 : 92, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (who != null) ...[
            Text(
              who.name,
              textAlign: TextAlign.center,
              style: KType.title.size(25).tint(k.ink),
            ),
            const V(4),
          ],
          if (verdict.opens && who != null && plan != null) ...[
            Text(
              plan.text,
              textAlign: TextAlign.center,
              style: KType.body
                  .size(16)
                  .tint(plan.tone == Tone.neutral ? k.muted : plan.tone.ink(k)),
            ),
            Text(
              _welcome(ref.read(gymProvider), who),
              textAlign: TextAlign.center,
              style: KType.body.size(16).tint(k.muted),
            ),
            _Offer(verdict: verdict, onBusy: onBusy),
          ] else ...[
            Text(
              verdict.reason,
              textAlign: TextAlign.center,
              style: KType.body.size(16).tint(k.muted),
            ),
            if (verdict.fix != null) ...[
              const V(Gap.xl),
              FixButton(verdict: verdict, onFixed: onFixed),
            ],
            if (who != null &&
                ref.watch(canProvider(Permission.viewMembers))) ...[
              const V(Gap.sm),
              KButton(
                'Open their file',
                kind: KButtonKind.ghost,
                expand: true,
                onPressed: onFile,
              ),
            ],
          ],
        ],
      ),
    );
  }

  /// Something nice to say to them.
  String _welcome(GymState gym, Person who) {
    if (verdict.ruling == Ruling.firstVisit) return 'Show them around.';
    return switch (gym.weekdaysVisited(who.id, now()).length) {
      <= 1 => 'First visit this week',
      2 => 'Second visit this week',
      3 => 'Third visit this week',
      final n => 'Visit number $n this week',
    };
  }
}

/// A good moment to settle a bill or to renew. Only one thing at a time.
class _Offer extends ConsumerWidget {
  const _Offer({required this.verdict, required this.onBusy});

  final Verdict verdict;
  final VoidCallback onBusy;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final who = verdict.person;
    if (who == null || !ref.watch(canProvider(Permission.takePayments))) {
      return const SizedBox.shrink();
    }
    final bill = ref.watch(
      gymProvider.select((g) => g.openInvoices(who.id).firstOrNull),
    );
    final ends = ref.watch(
      gymProvider.select((g) => planWords(g, who).tone == Tone.warn),
    );
    if (bill == null && !ends) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: Gap.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (bill != null) ...[
            Text(
              '${bill.isLate(now()) ? 'Late' : 'Open'} bill: ${bill.reason.toLowerCase()}',
              textAlign: TextAlign.center,
              style: KType.caption.size(14).tint(context.k.muted),
            ),
            const V(Gap.md),
          ],
          KButton(
            bill == null ? 'Renew now' : 'Take ${Fmt.money(bill.amount)}',
            kind: KButtonKind.tonal,
            expand: true,
            onPressed: () {
              onBusy();
              bill == null
                  ? _renew(context, ref, who)
                  : _take(context, ref, bill);
            },
          ),
        ],
      ),
    );
  }

  Future<void> _renew(BuildContext context, WidgetRef ref, Person who) async {
    final payment = await sellPlan(context, ref, who);
    if (payment == null || !context.mounted) return;
    paidToast(context, ref, '${who.firstName} is renewed', payment);
  }

  Future<void> _take(BuildContext context, WidgetRef ref, Invoice bill) async {
    final payment = await takeBill(context, ref, bill);
    if (payment == null || !context.mounted) return;
    paidToast(context, ref, '${Fmt.money(payment.amount)} taken', payment);
  }
}
