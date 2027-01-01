import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';

/// The discount codes that work right now, one tap each. At the desk nobody
/// has to type a code that the club knows already.
class PromoChips extends StatelessWidget {
  const PromoChips({
    super.key,
    required this.promos,
    required this.value,
    required this.onChanged,
  });

  final List<Promo> promos;

  /// The code in use, or null.
  final String? value;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    final t = now();
    final running = [
      for (final p in promos)
        if (p.worksAt(t)) p,
    ];
    if (running.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Do they have a code?', style: KType.label.tint(context.k.muted)),
        const V(4),
        Wrap(
          spacing: Gap.sm,
          children: [
            for (final p in running)
              KChip(
                '${p.id}, ${p.percent}% off',
                selected: p.id == value,
                onTap: () => onChanged(p.id == value ? null : p.id),
              ),
          ],
        ),
      ],
    );
  }
}
