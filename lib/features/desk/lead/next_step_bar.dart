import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import '../leads/lead_words.dart';
import 'call_sheet.dart';
import 'lead_moves.dart';
import 'not_now_sheet.dart';
import 'plan_visit_sheet.dart';

/// The one thing to do next about someone, and the two ways it can end.
class NextStepBar extends ConsumerWidget {
  const NextStepBar({super.key, required this.lead});

  final Lead lead;

  void _checkIn(BuildContext context, WidgetRef ref, String personId) =>
      attempt(
        context,
        () => ref.read(gymProvider.notifier).checkIn(personId),
        done: '${firstNameOf(lead)} is in. Show them around.',
        icon: Ph.doorOpenFill,
      );

  Future<void> _notNow(BuildContext context, WidgetRef ref) async {
    final router = GoRouter.of(context);
    if (await askNotNow(context, ref, lead) && router.canPop()) router.pop();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final name = firstNameOf(lead);
    final reachable =
        lead.phone.isNotEmpty &&
        ref.watch(canProvider(Permission.viewContacts));
    final account = ref.watch(
      gymProvider.select((g) => g.personOrNull(lead.personId)?.id),
    );
    final door = ref.watch(canProvider(Permission.checkIn));
    final days = lead.trialAt == null
        ? null
        : daysBetween(now(), lead.trialAt!);

    final off = ref.watch(
      gymProvider.select((g) => trialClass(g, lead)?.isCancelled ?? false),
    );
    void plan() => planFirstVisit(context, ref, lead);
    void signUp() => context.push('/desk/join?lead=${lead.id}');

    final (
      String label,
      IconData icon,
      VoidCallback? run,
    ) = switch (lead.stage) {
      LeadStage.fresh when reachable => (
        'Call $name',
        Ph.phoneFill,
        () => callLead(context, ref, lead),
      ),
      LeadStage.fresh => (
        'Mark as contacted',
        Ph.check,
        () => moveTo(context, ref, lead, LeadStage.contacted),
      ),
      LeadStage.contacted => ('Plan a first visit', Ph.calendarPlusFill, plan),
      // Their class does not take place.
      LeadStage.trial when off => (
        'Plan a new visit',
        Ph.calendarPlusFill,
        plan,
      ),
      LeadStage.trial when days == 0 && account != null && door => (
        'Check $name in',
        Ph.doorOpenFill,
        () => _checkIn(context, ref, account),
      ),
      LeadStage.trial when days == 0 => (
        '$name is here',
        Ph.check,
        () => moveTo(context, ref, lead, LeadStage.visited),
      ),
      LeadStage.trial when days != null && days > 0 => (
        'Change the visit',
        Ph.calendarBlankFill,
        plan,
      ),
      LeadStage.trial => ('Plan a new visit', Ph.calendarPlusFill, plan),
      LeadStage.visited => ('Sign $name up', Ph.handshakeFill, signUp),
      LeadStage.joined => (
        'Open their file',
        Ph.identificationCardFill,
        account == null ? null : () => context.push('/desk/member/$account'),
      ),
      LeadStage.lost => (
        'Put back on the board',
        Ph.arrowUUpLeft,
        () => moveTo(context, ref, lead, LeadStage.contacted),
      ),
    };
    final open = lead.stage.isOpen;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        KButton(
          label,
          icon: icon,
          expand: true,
          kind:
              !off && days != null && days > 0 && lead.stage == LeadStage.trial
              ? KButtonKind.tonal
              : KButtonKind.filled,
          onPressed: run,
        ),
        if (open) ...[
          const V(Gap.sm),
          Row(
            children: [
              if (lead.stage != LeadStage.visited) ...[
                Expanded(
                  child: KButton(
                    'Sign them up',
                    kind: KButtonKind.tonal,
                    size: KButtonSize.medium,
                    expand: true,
                    onPressed: signUp,
                  ),
                ),
                const H(Gap.sm),
              ],
              Expanded(
                child: KButton(
                  'Not now',
                  kind: KButtonKind.tonal,
                  size: KButtonSize.medium,
                  expand: true,
                  onPressed: () => _notNow(context, ref),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}
