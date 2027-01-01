import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../core/widgets/avatar.dart';
import '../../../data/data.dart';
import '../member/edit_sheet.dart';

/// Who it is and what they want: three questions, two of them short.
class WhoStep extends StatelessWidget {
  const WhoStep({
    super.key,
    required this.form,
    required this.name,
    required this.phone,
    required this.goal,
    required this.lead,
    required this.hidden,
    required this.onGoal,
    required this.onLead,
    required this.onDone,
  });

  final GlobalKey<FormState> form;
  final TextEditingController name;
  final TextEditingController phone;
  final Goal goal;

  /// The contact this sign-up continues from.
  final Lead? lead;

  /// We have their number, but this role may not see it.
  final bool hidden;
  final ValueChanged<Goal> onGoal;
  final ValueChanged<Lead> onLead;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final note = lead?.note ?? '';
    return Form(
      key: form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (note.isNotEmpty) ...[_Note(note), const V(Gap.xl)],
          KField(
            label: 'Name',
            controller: name,
            autofocus: lead == null && name.text.isEmpty,
            capitalization: TextCapitalization.words,
            validator: nameError,
          ),
          const V(18),
          KField(
            label: 'Mobile number',
            controller: phone,
            keyboardType: TextInputType.phone,
            textInputAction: TextInputAction.done,
            inputFormatters: phoneInput,
            hint: hidden ? 'We have it. Fill in to change it' : null,
            onSubmitted: (_) => onDone(),
            validator: (v) =>
                hidden && (v ?? '').trim().isEmpty ? null : phoneError(v),
          ),
          ListenableBuilder(
            listenable: phone,
            builder: (context, _) =>
                _Known(phone: phone.text, lead: lead, onLead: onLead),
          ),
          const V(18),
          Text('What do they come for?', style: KType.label.tint(k.muted)),
          const V(4),
          Wrap(
            spacing: Gap.sm,
            children: [
              for (final g in Goal.values)
                KChip(g.label, selected: g == goal, onTap: () => onGoal(g)),
            ],
          ),
        ],
      ),
    );
  }
}

/// What someone from the team wrote down about them.
class _Note extends StatelessWidget {
  const _Note(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(Ph.noteFill, size: 19, color: k.accentInk),
        ),
        const H(10),
        Expanded(child: Text(text, style: KType.body.tint(k.ink))),
      ],
    );
  }
}

/// Tells when the number belongs to somebody already, before there are two of
/// them.
class _Known extends ConsumerWidget {
  const _Known({required this.phone, required this.lead, required this.onLead});

  final String phone;
  final Lead? lead;
  final ValueChanged<Lead> onLead;

  static String _digits(String s) => s.replaceAll(RegExp('[^0-9]'), '');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final digits = _digits(phone);
    bool same(String other) =>
        digits.length >= 10 &&
        _digits(other).endsWith(digits.substring(digits.length - 10));
    final gym = ref.read(gymProvider);
    final member = gym.people
        .where((p) => p.role == Role.member && same(p.phone))
        .firstOrNull;
    final contact = lead != null || member != null
        ? null
        : gym.leads.where((l) => l.stage.isOpen && same(l.phone)).firstOrNull;
    return SmoothSize(
      duration: Motion.base,
      child: member == null && contact == null
          ? const SizedBox(width: double.infinity)
          : Padding(
              padding: const EdgeInsets.only(top: Gap.md),
              child: KGroup(
                children: [
                  if (member != null)
                    KRow(
                      title: '${member.name} has this number',
                      subtitle: member.active
                          ? 'They are a member already'
                          : 'Their account is switched off',
                      leading: PersonAvatar(look: member.look),
                      onTap: () => context.push('/desk/member/${member.id}'),
                    )
                  else if (contact != null)
                    KRow(
                      title: 'This is ${contact.name}',
                      subtitle:
                          'Asked about joining ${Fmt.ago(contact.created)}',
                      leading: const IconWell(
                        Ph.handWavingFill,
                        tone: Tone.accent,
                        size: 44,
                      ),
                      trailing: KButton(
                        'Continue',
                        size: KButtonSize.small,
                        onPressed: () => onLead(contact),
                      ),
                    ),
                ],
              ),
            ),
    );
  }
}
