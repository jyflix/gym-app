import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import '../words.dart';
import 'wear_dial.dart';

/// A machine in a list: how worn it is, whether it works, and when it wants
/// service.
class MachineRow extends StatelessWidget {
  const MachineRow({
    super.key,
    required this.machine,
    required this.onTap,
    this.fly = true,
  });

  final Machine machine;
  final VoidCallback onTap;

  /// Whether the gauge carries over to the machine's page. Only one per screen
  /// can.
  final bool fly;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final m = machine;
    final fine = m.status == MachineStatus.ok;
    final soon = m.wearAt(now()) >= WearDial.warnFrom;
    return Pressable(
      onTap: onTap,
      scale: .985,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 16, 12),
        child: Row(
          children: [
            HeroMode(
              enabled: fly,
              child: Hero(
                tag: 'dial-${m.id}',
                child: WearDial(wear: m.wearAt(now())),
              ),
            ),
            const H(14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    m.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: KType.strong.tint(k.ink),
                  ),
                  const V(2),
                  Text.rich(
                    TextSpan(
                      children: [
                        if (!fine)
                          TextSpan(
                            text: '${m.status.label}, ',
                            style: KType.caption
                                .weight(640)
                                .tint(m.status.tone.ink(k)),
                          ),
                        TextSpan(
                          text: fine ? m.serviceWords : lower(m.serviceWords),
                          style: soon ? KType.caption.weight(600) : null,
                        ),
                      ],
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: KType.caption.tint(soon && fine ? k.ink : k.muted),
                  ),
                ],
              ),
            ),
            const H(Gap.sm),
            Icon(Ph.caretRight, size: 16, color: k.faint),
          ],
        ),
      ),
    );
  }
}
