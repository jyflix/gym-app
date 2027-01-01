import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';

/// People who signed up and were never called, with their number.
Future<void> showCalls(BuildContext context) => showKSheet<void>(
  context,
  title: 'Sign-ups to call',
  subtitle: 'A call on the first day brings most of them in.',
  builder: (_) => const _Calls(),
);

class _Calls extends ConsumerWidget {
  const _Calls();

  void _called(BuildContext context, WidgetRef ref, Lead lead) {
    final store = ref.read(gymProvider.notifier);
    final last = ref.read(gymProvider).leadsIn(LeadStage.fresh).length == 1;
    final name = lead.name.split(' ').first;
    final ok = attempt(
      context,
      () => store.moveLead(lead.id, LeadStage.contacted),
      done: '$name is marked as called',
      action: 'Undo',
      onAction: () => store.moveLead(lead.id, LeadStage.fresh),
    );
    if (ok && last) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(gymProvider.select((g) => g.leads));
    final leads = ref.read(gymProvider).leadsIn(LeadStage.fresh);
    final contacts = ref.watch(canProvider(Permission.viewContacts));
    return AnimatedSize(
      duration: Motion.slow,
      curve: Motion.move,
      alignment: Alignment.topCenter,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Gap.md,
        children: [
          // Who waited longest comes first.
          for (final lead in leads.reversed)
            _Call(
              key: ValueKey(lead.id),
              lead: lead,
              showNumber: contacts,
              onCalled: () => _called(context, ref, lead),
            ),
          if (leads.isEmpty)
            Text(
              'Everyone has been called.',
              style: KType.body.tint(context.k.muted),
            ),
        ],
      ),
    );
  }
}

class _Call extends StatelessWidget {
  const _Call({
    super.key,
    required this.lead,
    required this.showNumber,
    required this.onCalled,
  });

  final Lead lead;
  final bool showNumber;
  final VoidCallback onCalled;

  Future<void> _copy(BuildContext context) async {
    await Clipboard.setData(ClipboardData(text: lead.phone));
    if (!context.mounted) return;
    KToast.show(context, 'Number copied', icon: Ph.copySimpleFill);
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return KCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(lead.name, style: KType.heading.size(18).tint(k.ink)),
          const V(3),
          Text(
            '${lead.source.label}, ${Fmt.ago(lead.created)}',
            style: KType.caption.tint(k.muted),
          ),
          if (lead.note.isNotEmpty) ...[
            const V(8),
            Text(lead.note, style: KType.body.tint(k.ink)),
          ],
          const V(14),
          Row(
            spacing: 10,
            children: [
              if (showNumber && lead.phone.isNotEmpty)
                Expanded(
                  child: KButton(
                    'Copy number',
                    kind: KButtonKind.tonal,
                    size: KButtonSize.medium,
                    expand: true,
                    onPressed: () => _copy(context),
                  ),
                ),
              Expanded(
                child: KButton(
                  'I called',
                  size: KButtonSize.medium,
                  expand: true,
                  onPressed: onCalled,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
