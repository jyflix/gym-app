import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import '../leads/lead_words.dart';
import 'lead_moves.dart';
import 'not_now_sheet.dart';
import 'note_sheet.dart';
import 'plan_visit_sheet.dart';

enum _Outcome { visit, join, talked, silence, notNow }

/// Calls someone and asks how it went, so the board is right again before the
/// next call.
Future<void> callLead(BuildContext context, WidgetRef ref, Lead lead) async {
  if (!lead.stage.isOpen) return dial(context, lead);
  // The question is there when they come back from the call. It also shows the
  // number, for a device that can't call.
  unawaited(dial(context, lead, quiet: true));
  final outcome = await showKSheet<_Outcome>(
    context,
    title: 'How did it go?',
    subtitle: '${lead.name}, ${lead.phone}',
    builder: (context) => _Outcomes(lead: lead),
  );
  if (outcome == null || !context.mounted) return;
  final store = ref.read(gymProvider.notifier);
  switch (outcome) {
    case _Outcome.visit:
      await planFirstVisit(context, ref, lead);
    case _Outcome.join:
      context.push('/desk/join?lead=${lead.id}');
    case _Outcome.talked when lead.stage == LeadStage.fresh:
      moveTo(context, ref, lead, LeadStage.contacted);
    case _Outcome.talked:
      await editNote(context, ref, lead);
    case _Outcome.silence:
      attempt(
        context,
        () => store.editLead(
          lead.copyWith(
            note: withNote(lead, 'No answer on ${Fmt.date(now())}.'),
          ),
        ),
        done: 'Noted. Try ${firstNameOf(lead)} again later.',
        action: 'Undo',
        onAction: () => store.editLead(lead),
      );
    case _Outcome.notNow:
      await askNotNow(context, ref, lead);
  }
}

class _Outcomes extends StatelessWidget {
  const _Outcomes({required this.lead});

  final Lead lead;

  @override
  Widget build(BuildContext context) {
    Widget row(_Outcome outcome, IconData icon, String title, String then) =>
        KRow(
          title: title,
          subtitle: then,
          leading: IconWell(
            icon,
            tone: outcome == _Outcome.visit || outcome == _Outcome.join
                ? Tone.accent
                : Tone.neutral,
          ),
          onTap: () => Navigator.pop(context, outcome),
        );
    return KGroup(
      indent: 70,
      children: [
        lead.stage == LeadStage.visited
            ? row(
                _Outcome.join,
                Ph.handshakeFill,
                'They want to join',
                'Sign them up',
              )
            : row(
                _Outcome.visit,
                Ph.calendarPlusFill,
                'They want to come by',
                'Plan the first visit',
              ),
        row(
          _Outcome.talked,
          Ph.chatCircleFill,
          'We talked',
          lead.stage == LeadStage.fresh
              ? 'Moves them to contacted'
              : 'Write down what they said',
        ),
        row(
          _Outcome.silence,
          Ph.phoneXFill,
          'Nobody answered',
          'Keeps them here, with a note',
        ),
        row(
          _Outcome.notNow,
          Ph.pauseCircleFill,
          'Not now',
          'Takes them off the board',
        ),
      ],
    );
  }
}
