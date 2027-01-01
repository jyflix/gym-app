import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import '../leads/lead_token.dart';
import '../leads/lead_words.dart';
import 'lead_moves.dart';
import 'lead_sections.dart';
import 'next_step_bar.dart';
import 'plan_visit_sheet.dart';
import 'stage_track.dart';

/// Someone who might join: where they are on the way, how to reach them, and
/// the next thing to do.
class LeadScreen extends ConsumerWidget {
  const LeadScreen({super.key, required this.id});

  final String id;

  Future<void> _goTo(
    BuildContext context,
    WidgetRef ref,
    Lead lead,
    LeadStage stage,
  ) async {
    if (stage == lead.stage && stage != LeadStage.trial) return;
    switch (stage) {
      case LeadStage.trial:
        await planFirstVisit(context, ref, lead);
      case LeadStage.joined:
        context.push('/desk/join?lead=${lead.id}');
      default:
        moveTo(context, ref, lead, stage);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(canProvider(Permission.manageLeads))) {
      return const KScreen(
        title: 'Sign-up',
        children: [Needs(Permission.manageLeads, child: SizedBox.shrink())],
      );
    }
    final lead = ref.watch(gymProvider.select((g) => g.lead(id)));
    if (lead == null) {
      return KScreen(
        title: 'Sign-up',
        children: [
          EmptyState(
            title: 'This one is gone',
            body: 'Nobody with this link is on the board any more.',
            action: 'See all sign-ups',
            onAction: () => context.go('/desk/leads'),
          ),
        ],
      );
    }
    final joined = lead.stage == LeadStage.joined;
    return KScreen(
      title: lead.name,
      subtitle: joined
          ? 'A member now. Found us through ${_where(lead.source)}.'
          : 'Wants to ${_want(lead.goal)}. ${cameFrom(lead)}.',
      hero: Padding(
        padding: KScreen.pagePadding(context).copyWith(top: Gap.xl),
        child: lead.stage == LeadStage.lost
            ? _SetAside(lead: lead)
            : StageTrack(
                lead: lead,
                onTap: (stage) =>
                    joined ? null : _goTo(context, ref, lead, stage),
              ),
      ),
      bottom: NextStepBar(lead: lead),
      gap: Gap.md,
      children: [
        NoteCard(lead: lead),
        ContactCard(lead: lead),
        if (lead.stage.isOpen) VisitCard(lead: lead),
      ],
    );
  }

  static String _want(Goal goal) => goal.label.toLowerCase();

  static String _where(LeadSource source) => switch (source) {
    LeadSource.app => 'the app',
    LeadSource.walkIn => 'the front door',
    LeadSource.referral => 'a friend',
    LeadSource.instagram => 'Instagram',
    LeadSource.phone => 'a phone call',
  };
}

/// Someone who does not want to join right now, off the bar.
class _SetAside extends StatelessWidget {
  const _SetAside({required this.lead});

  final Lead lead;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Row(
      children: [
        LeadToken(lead: lead, size: 66, plate: Plate.steel),
        const H(Gap.lg),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Not now', style: KType.title.tint(k.onFloor)),
              const V(2),
              Text(
                'Put them back if they change their mind.',
                style: KType.body.tint(k.onFloorMuted),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
