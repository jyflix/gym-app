import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import '../leads/lead_words.dart';
import 'call_sheet.dart';
import 'lead_moves.dart';
import 'note_sheet.dart';
import 'plan_visit_sheet.dart';

/// How to reach someone. Only for people who may see phone numbers.
class ContactCard extends ConsumerWidget {
  const ContactCard({super.key, required this.lead});

  final Lead lead;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    final sees = ref.watch(canProvider(Permission.viewContacts));
    final account = ref.watch(
      gymProvider.select((g) => g.personOrNull(lead.personId)?.id),
    );
    final phone = sees && lead.phone.isNotEmpty;
    final ways = [
      if (phone) ...[
        _Way(Ph.phoneFill, 'Call', () => callLead(context, ref, lead)),
        _Way(
          Ph.whatsappLogoFill,
          'WhatsApp',
          () => writeOnWhatsApp(context, ref, lead),
        ),
      ],
      if (account != null)
        _Way(Ph.chatCircleFill, 'Chat', () => context.push('/chat/$account')),
    ];
    if (!sees && ways.isEmpty) return const SizedBox.shrink();
    return KCard(
      padding: const EdgeInsets.fromLTRB(Gap.lg, 6, Gap.lg, Gap.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (sees)
            Pressable(
              onTap: () => _editPhone(context, lead),
              scale: .98,
              hint: 'Change the number',
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 11),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            lead.phone.isEmpty ? 'No phone number' : lead.phone,
                            style: KType.heading.size(18).tint(k.ink),
                          ),
                          if (lead.email.isNotEmpty)
                            Text(
                              lead.email,
                              style: KType.caption.tint(k.muted),
                            ),
                        ],
                      ),
                    ),
                    const H(Gap.sm),
                    Icon(
                      lead.phone.isEmpty ? Ph.plus : Ph.pencilSimple,
                      size: 18,
                      color: k.faint,
                    ),
                  ],
                ),
              ),
            )
          else
            const V(10),
          if (ways.isNotEmpty)
            Row(
              spacing: Gap.sm,
              children: [for (final w in ways) Expanded(child: w)],
            ),
        ],
      ),
    );
  }
}

/// A way to reach someone: an icon with its name.
class _Way extends StatelessWidget {
  const _Way(this.icon, this.label, this.onTap);

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Pressable(
      onTap: onTap,
      scale: .94,
      radius: 16,
      label: label,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 11),
        decoration: BoxDecoration(
          color: k.sunken,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          children: [
            Icon(icon, size: 22, color: k.ink),
            const V(5),
            Text(label, maxLines: 1, style: KType.micro.size(12).tint(k.ink)),
          ],
        ),
      ),
    );
  }
}

Future<void> _editPhone(BuildContext context, Lead lead) => showKSheet<void>(
  context,
  title: 'How do we reach ${firstNameOf(lead)}?',
  builder: (_) => _PhoneForm(lead),
);

class _PhoneForm extends ConsumerStatefulWidget {
  const _PhoneForm(this.lead);

  final Lead lead;

  @override
  ConsumerState<_PhoneForm> createState() => _PhoneFormState();
}

class _PhoneFormState extends ConsumerState<_PhoneForm> {
  late final _phone = TextEditingController(text: widget.lead.phone);
  late final _email = TextEditingController(text: widget.lead.email);

  @override
  void dispose() {
    _phone.dispose();
    _email.dispose();
    super.dispose();
  }

  void _save() {
    final ok = attempt(context, () {
      final lead = ref.read(gymProvider).lead(widget.lead.id);
      if (lead == null) throw const GymRule('That sign-up was removed.');
      ref
          .read(gymProvider.notifier)
          .editLead(
            lead.copyWith(phone: _phone.text.trim(), email: _email.text.trim()),
          );
    }, done: 'Saved');
    if (ok) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      KField(
        label: 'Phone',
        controller: _phone,
        autofocus: true,
        keyboardType: TextInputType.phone,
        inputFormatters: [FilteringTextInputFormatter.allow(RegExp('[0-9+ ]'))],
      ),
      const V(14),
      KField(
        label: 'Email',
        controller: _email,
        keyboardType: TextInputType.emailAddress,
        textInputAction: TextInputAction.done,
      ),
      const V(Gap.lg),
      KButton('Save', expand: true, onPressed: _save),
    ],
  );
}

/// Their first visit: when it is, what they will try, or how to plan it.
class VisitCard extends ConsumerWidget {
  const VisitCard({super.key, required this.lead});

  final Lead lead;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    final klass = ref.watch(
      gymProvider.select((g) {
        final s = trialClass(g, lead);
        return s == null
            ? null
            : s.isCancelled
            ? '${g.classType(s.typeId).name} is cancelled'
            : '${g.classType(s.typeId).name} with ${g.person(s.trainerId).firstName}';
      }),
    );
    final at = lead.trialAt;
    final what = klass ?? 'A tour and a free session';
    final (title, detail) = switch (lead.stage) {
      _ when at == null => ('Not planned yet', 'The first one is free.'),
      LeadStage.visited => ('Was here ${onDay(at)}', what),
      LeadStage.trial when daysBetween(at, now()) > 0 => (
        'Did not come ${onDay(at)}',
        what,
      ),
      LeadStage.trial => (Fmt.dayTime(at), what),
      _ when at.isBefore(now()) => ('Was planned for ${Fmt.date(at)}', what),
      _ => (Fmt.dayTime(at), what),
    };
    final ahead = at != null && !at.isBefore(now());
    return KCard(
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('First visit', style: KType.caption.tint(k.muted)),
                const V(3),
                Text(
                  title,
                  style: KType.heading
                      .size(18)
                      .tint(ahead ? k.accentInk : k.ink),
                ),
                const V(2),
                Text(detail, style: KType.caption.size(14).tint(k.muted)),
              ],
            ),
          ),
          if (lead.stage != LeadStage.visited) ...[
            const H(Gap.md),
            KButton(
              ahead ? 'Change' : 'Plan it',
              kind: KButtonKind.tonal,
              size: KButtonSize.small,
              onPressed: () => planFirstVisit(context, ref, lead),
            ),
          ],
        ],
      ),
    );
  }
}

/// What the desk knows about someone. Tap to write.
class NoteCard extends ConsumerWidget {
  const NoteCard({super.key, required this.lead});

  final Lead lead;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    final empty = lead.note.isEmpty;
    return KCard(
      onTap: () => editNote(context, ref, lead),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: SmoothSize(
              duration: Motion.base,
              alignment: Alignment.topLeft,
              child: Text(
                empty ? 'Write down what they say' : lead.note,
                style: KType.body.size(16).tint(empty ? k.muted : k.ink),
              ),
            ),
          ),
          const H(Gap.md),
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(
              empty ? Ph.plus : Ph.pencilSimple,
              size: 18,
              color: k.faint,
            ),
          ),
        ],
      ),
    );
  }
}
