import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import 'lead_token.dart';
import 'lead_words.dart';

/// Someone who might join: who they are, what they want, and along the bottom
/// what the desk does next.
class LeadCard extends ConsumerWidget {
  const LeadCard({super.key, required this.lead, this.onTap, this.onCall});

  final Lead lead;
  final VoidCallback? onTap;

  /// Starts a phone call. Only offered to people who may see phone numbers.
  final VoidCallback? onCall;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    // A class can move or be called off, so the words follow the timetable.
    final next = ref.watch(gymProvider.select((g) => nextStep(g, lead)));
    final body = ClipRRect(
      borderRadius: BorderRadius.circular(Corner.card),
      child: ColoredBox(
        color: k.surface,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 13),
              child: Row(
                children: [
                  Hero(
                    tag: LeadToken.tagOf(lead.id),
                    child: LeadToken(lead: lead, size: 50),
                  ),
                  const H(13),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          lead.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: KType.heading.size(18).tint(k.ink),
                        ),
                        const V(2),
                        Text(
                          lead.goal.label,
                          style: KType.caption.size(14).tint(k.ink),
                        ),
                        const V(1),
                        Text(
                          cameFrom(lead),
                          style: KType.caption.tint(k.muted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            _Foot(next: next, lead: lead, onCall: onCall),
          ],
        ),
      ),
    );
    if (onTap == null) return body;
    return Pressable(onTap: onTap, scale: .98, child: body);
  }
}

/// The coloured foot of a card: what to do next, and the phone.
class _Foot extends StatelessWidget {
  const _Foot({required this.next, required this.lead, required this.onCall});

  final NextStep next;
  final Lead lead;
  final VoidCallback? onCall;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final ink = next.tone == Tone.neutral ? k.ink : next.tone.ink(k);
    return ColoredBox(
      color: next.tone.soft(k),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 54),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 5, 5, 5),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  next.text,
                  style: KType.label.size(14.5).tint(ink),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (lead.phone.isNotEmpty)
                Needs(
                  Permission.viewContacts,
                  hide: true,
                  child: KIconButton(
                    Ph.phone,
                    label: 'Call ${lead.name}',
                    size: 44,
                    iconSize: 20,
                    color: k.ink,
                    background: k.surface,
                    onPressed: onCall ?? () {},
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
