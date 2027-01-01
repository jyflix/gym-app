import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import '../leads/lead_words.dart';
import 'lead_moves.dart';

/// Takes someone off the board with a reason, so the next person at the desk
/// knows why. Returns whether it happened.
Future<bool> askNotNow(BuildContext context, WidgetRef ref, Lead lead) async {
  final reason = await showKSheet<String>(
    context,
    title: 'Not now?',
    subtitle: 'Why does ${firstNameOf(lead)} not want to join?',
    builder: (_) => const _ReasonForm(),
  );
  if (reason == null || !context.mounted) return false;
  final store = ref.read(gymProvider.notifier);
  VoidCallback? undo;
  return attempt(
    context,
    () {
      undo = moveLeadTo(ref, lead, LeadStage.lost);
      final now = ref.read(gymProvider).lead(lead.id) ?? lead;
      store.editLead(now.copyWith(note: withNote(lead, reason)));
    },
    done: '${firstNameOf(lead)} is off the board',
    action: 'Undo',
    onAction: () => undo?.call(),
  );
}

class _ReasonForm extends StatefulWidget {
  const _ReasonForm();

  @override
  State<_ReasonForm> createState() => _ReasonFormState();
}

class _ReasonFormState extends State<_ReasonForm> {
  static const _reasons = [
    'Too expensive',
    'Too far away',
    'No time right now',
    'Joined another gym',
    'Was just looking',
  ];

  final _more = TextEditingController();
  String? _reason;

  @override
  void dispose() {
    _more.dispose();
    super.dispose();
  }

  void _save() {
    final more = _more.text.trim();
    final text = [
      if (_reason case final reason?) '$reason.',
      if (more.isNotEmpty) more,
    ].join(' ');
    Navigator.pop(context, text);
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Wrap(
        spacing: Gap.sm,
        children: [
          for (final r in _reasons)
            KChip(
              r,
              selected: r == _reason,
              onTap: () => setState(() => _reason = r == _reason ? null : r),
            ),
        ],
      ),
      const V(Gap.md),
      KField(
        label: 'In their own words',
        hint: 'Call again in May',
        controller: _more,
        maxLength: 140,
        capitalization: TextCapitalization.sentences,
        textInputAction: TextInputAction.done,
        onChanged: (_) => setState(() {}),
      ),
      const V(Gap.lg),
      KButton(
        'Take off the board',
        expand: true,
        onPressed: _reason == null && _more.text.trim().isEmpty ? null : _save,
      ),
    ],
  );
}
