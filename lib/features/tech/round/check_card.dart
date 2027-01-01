import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import '../words.dart';
import 'round.dart';

/// The check you stand in front of: what to look at, and two big answers.
class OpenCheck extends StatelessWidget {
  const OpenCheck({
    super.key,
    required this.check,
    required this.onGood,
    required this.onTrouble,
  });

  final RoundCheck check;
  final VoidCallback onGood;

  /// Null when this role can't report problems.
  final VoidCallback? onTrouble;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final how = howTo(check);
    return KCard(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(zoneIcon(check.zone), size: 19, color: k.accentInk),
              const H(Gap.sm),
              Expanded(
                child: Text(
                  check.zone.label,
                  style: KType.label.tint(k.accentInk),
                ),
              ),
            ],
          ),
          const V(Gap.sm),
          Text(check.label, style: KType.title.tint(k.ink)),
          if (how.isNotEmpty) ...[
            const V(5),
            Text(how, style: KType.body.tint(k.muted)),
          ],
          const V(Gap.lg),
          KButton(
            'Looks good',
            icon: Ph.check,
            expand: true,
            haptic: Haptic.medium,
            onPressed: onGood,
          ),
          if (onTrouble != null) ...[
            const V(Gap.xs),
            KButton(
              'Something is wrong',
              kind: KButtonKind.ghost,
              size: KButtonSize.medium,
              expand: true,
              onPressed: onTrouble,
            ),
          ],
        ],
      ),
    );
  }
}

/// A check before or after its turn. The ring on the right ticks it, the rest
/// of the line opens it.
class CheckLine extends StatelessWidget {
  const CheckLine({
    super.key,
    required this.check,
    required this.done,
    required this.onOpen,
    required this.onTick,
    this.fresh = false,
  });

  final RoundCheck check;
  final bool done;

  /// It was ticked a moment ago, so its plate rolls in.
  final bool fresh;
  final VoidCallback? onOpen;
  final VoidCallback onTick;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final at = check.doneAt;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: done ? Color.lerp(k.bg, k.surface, .5) : k.surface,
        borderRadius: BorderRadius.circular(Corner.card),
      ),
      child: Row(
        children: [
          Expanded(
            child: Pressable(
              onTap: onOpen,
              scale: .985,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 66),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 12, 4, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        check.label,
                        style: KType.strong.tint(done ? k.muted : k.ink),
                      ),
                      const V(1),
                      Text(
                        done && at != null
                            ? '${check.zone.label}, ${Fmt.time(at)}'
                            : check.zone.label,
                        style: KType.caption.tint(k.muted),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          _Ring(
            on: done,
            rollIn: fresh,
            label: done
                ? 'Untick ${lower(check.label)}'
                : 'Tick ${lower(check.label)}',
            onTap: onTick,
          ),
        ],
      ),
    );
  }
}

/// A big round target. A plate rolls into it when the check is done.
class _Ring extends StatelessWidget {
  const _Ring({
    required this.on,
    required this.rollIn,
    required this.label,
    required this.onTap,
  });

  final bool on;
  final bool rollIn;
  final String label;
  final VoidCallback onTap;

  static const _size = 36.0;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Pressable(
      onTap: onTap,
      label: label,
      selected: on,
      haptic: Haptic.medium,
      scale: .88,
      radius: 32,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 15, 16, 15),
        child: SpringBuilder(
          from: rollIn ? 0 : null,
          to: on ? 1 : 0,
          mass: Mass.kg15,
          builder: (context, v, _) => Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: _size,
                height: _size,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    width: 2.5,
                    color: k.faint.withValues(alpha: .5),
                  ),
                ),
              ),
              if (v > .01)
                Opacity(
                  opacity: (v * 2).clamp(0, 1),
                  child: Transform.translate(
                    offset: Offset(34 * (1 - v), 0),
                    child: PlateDisc(
                      plate: k.plate,
                      size: _size,
                      detail: PlateDetail.simple,
                      turn: 34 * (1 - v) / (math.pi * _size),
                      child: Icon(Ph.check, size: 18, color: k.plate.onFill),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
