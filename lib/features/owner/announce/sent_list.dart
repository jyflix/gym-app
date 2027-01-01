import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import 'audience.dart';

/// What was sent before. Each can be taken down again.
class SentList extends ConsumerWidget {
  const SentList({super.key});

  Future<void> _remove(
    BuildContext context,
    WidgetRef ref,
    Announcement a,
  ) async {
    final yes = await confirmSheet(
      context,
      title: 'Take it down?',
      body:
          '"${a.title}" leaves the news of ${audienceWords(a.audience)}. '
          'The notification they already got stays.',
      confirm: 'Take it down',
    );
    if (!yes || !context.mounted) return;
    attempt(
      context,
      () => ref.read(gymProvider.notifier).removeAnnouncement(a.id),
      done: 'Taken down',
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    final sent = [...ref.watch(gymProvider.select((g) => g.announcements))]
      ..sort((a, b) => b.at.compareTo(a.at));
    ref.watch(gymProvider.select((g) => g.people));
    final gym = ref.read(gymProvider);
    return Section(
      title: 'Sent earlier',
      child: sent.isEmpty
          ? Text(
              'Nothing yet. What you send stays here until you take it down.',
              style: KType.body.tint(k.muted),
            )
          : AnimatedSize(
              duration: Motion.base,
              curve: Motion.move,
              alignment: Alignment.topCenter,
              child: KGroup(
                children: [
                  for (final a in sent)
                    Reveal(
                      key: ValueKey(a.id),
                      from: const Offset(0, -18),
                      child: _Sent(
                        announcement: a,
                        line: sentLine(a, gym),
                        onRemove: () => _remove(context, ref, a),
                      ),
                    ),
                ],
              ),
            ),
    );
  }
}

class _Sent extends StatelessWidget {
  const _Sent({
    required this.announcement,
    required this.line,
    required this.onRemove,
  });

  final Announcement announcement;
  final String line;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final a = announcement;
    return Padding(
      padding: const EdgeInsets.fromLTRB(Gap.lg, 13, 8, 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    if (a.pinned) ...[
                      Icon(
                        Ph.pushPinFill,
                        size: 15,
                        color: k.accentInk,
                        semanticLabel: 'On top',
                      ),
                      const H(6),
                    ],
                    Expanded(
                      child: Text(a.title, style: KType.strong.tint(k.ink)),
                    ),
                  ],
                ),
                if (a.body.isNotEmpty) ...[
                  const V(2),
                  Text(
                    a.body,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: KType.caption.size(14).tint(k.muted),
                  ),
                ],
                const V(5),
                Text(line, style: KType.caption.tint(k.faint)),
              ],
            ),
          ),
          const H(Gap.sm),
          KIconButton(
            Ph.x,
            label: 'Take down ${a.title}',
            size: 44,
            iconSize: 17,
            background: Colors.transparent,
            color: k.muted,
            onPressed: onRemove,
          ),
        ],
      ),
    );
  }
}
