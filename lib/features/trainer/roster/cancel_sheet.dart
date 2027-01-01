import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';

/// Asks why a class is called off. Returns the reason, in the words people will
/// read, or null when it goes ahead after all.
Future<String?> askWhyCancel(
  BuildContext context, {
  required String name,
  required int people,
}) => showKSheet<String>(
  context,
  title: 'Cancel $name?',
  builder: (_) => _CancelSheet(people: people),
);

class _CancelSheet extends StatefulWidget {
  const _CancelSheet({required this.people});

  final int people;

  @override
  State<_CancelSheet> createState() => _CancelSheetState();
}

class _CancelSheetState extends State<_CancelSheet> {
  static const _reasons = [
    'Your coach is ill.',
    'Too few people booked.',
    'The room is closed.',
  ];

  final _why = TextEditingController();

  @override
  void dispose() {
    _why.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return ListenableBuilder(
      listenable: _why,
      builder: (context, _) {
        final why = _why.text.trim();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.people == 0
                  ? 'Nobody has booked yet, so nobody has to be told.'
                  : '${Fmt.count(widget.people, 'person gets', 'people get')} a notice with your reason right away.',
              style: KType.body.tint(k.muted),
            ),
            const V(Gap.md),
            Wrap(
              spacing: Gap.sm,
              children: [
                for (final r in _reasons)
                  KChip(
                    r.substring(0, r.length - 1),
                    selected: why == r,
                    onTap: () => _why.text = why == r ? '' : r,
                  ),
              ],
            ),
            const V(Gap.md),
            KField(
              label: 'Reason',
              controller: _why,
              hint: 'Or say it in your own words',
              maxLines: 2,
              maxLength: 120,
              capitalization: TextCapitalization.sentences,
            ),
            const V(Gap.lg),
            KButton(
              'Cancel the class',
              kind: KButtonKind.danger,
              expand: true,
              haptic: Haptic.medium,
              onPressed: why.isEmpty && widget.people > 0
                  ? null
                  : () => Navigator.pop(context, why),
            ),
            const V(Gap.sm),
            KButton(
              'Keep it',
              kind: KButtonKind.tonal,
              expand: true,
              onPressed: () => Navigator.pop(context),
            ),
          ],
        );
      },
    );
  }
}
