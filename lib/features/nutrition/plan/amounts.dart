import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../plate/macro.dart';
import 'draft.dart';

/// The same plate in numbers, for people who know what they want or can't drag.
class Amounts extends StatelessWidget {
  const Amounts({super.key, required this.draft, this.onChanged});

  final PlanDraft draft;

  /// Null for people who may only look.
  final ValueChanged<PlanDraft>? onChanged;

  static const _glass = 250;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final onChanged = this.onChanged;
    final target = draft.target;
    return KGroup(
      indent: 42,
      children: [
        for (final m in Macro.values)
          _Amount(
            dot: m.glaze(k),
            title: m.label,
            share: draft.split.percentOf(m),
            shareText: (n) => '$n%',
            least: m.of(target) <= draft.split.rangeOf(m, draft.kcal).$1,
            value: m.of(target),
            range: draft.split.rangeOf(m, draft.kcal),
            step: 5,
            format: (v) => '\u00A0${v.round()} g\u00A0',
            onChanged: onChanged == null
                ? null
                : (grams) => onChanged(
                    draft.copyWith(
                      split: draft.split.withShare(
                        m,
                        grams * m.kcalPerGram / draft.kcal,
                      ),
                    ),
                  ),
          ),
        _Amount(
          icon: Ph.dropFill,
          title: 'Water',
          share: (draft.waterMl / _glass).round(),
          shareText: (n) => Fmt.count(n, 'glass', 'glasses'),
          value: draft.waterMl.toDouble(),
          range: (1000, 6000),
          step: _glass.toDouble(),
          format: (v) => '${Fmt.plain(v / 1000, 2)} l',
          onChanged: onChanged == null
              ? null
              : (ml) => onChanged(draft.copyWith(waterMl: ml.round())),
        ),
      ],
    );
  }
}

class _Amount extends StatelessWidget {
  const _Amount({
    required this.title,
    required this.share,
    required this.shareText,
    required this.value,
    required this.range,
    required this.step,
    required this.format,
    required this.onChanged,
    this.least = false,
    this.dot,
    this.icon,
  });

  final String title;

  /// The same amount, said another way.
  final int share;
  final String Function(int n) shareText;

  /// It can't go lower.
  final bool least;
  final double value;
  final (double, double) range;
  final double step;
  final String Function(num v) format;
  final ValueChanged<double>? onChanged;

  /// Its colour on the plate, or an [icon] when it is not on there.
  final Color? dot;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final onChanged = this.onChanged;
    return Padding(
      padding: const EdgeInsets.fromLTRB(Gap.lg, 10, Gap.md, 10),
      child: Row(
        children: [
          SizedBox(
            width: 18,
            child: Center(
              child: icon != null
                  ? Icon(icon, size: 18, color: k.accentInk)
                  : Container(
                      width: 14,
                      height: 14,
                      decoration: BoxDecoration(
                        color: dot,
                        shape: BoxShape.circle,
                        border: Border.all(color: k.line),
                      ),
                    ),
            ),
          ),
          const H(Gap.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(title, style: KType.strong.tint(k.ink)),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: least
                      ? Text(
                          '${shareText(share)}, the least',
                          style: KType.caption.tint(k.warn),
                        )
                      : RollingNumber(
                          share,
                          format: (v) => shareText(v.round()),
                          mass: Mass.kg1,
                          rollIn: false,
                          style: KType.caption.tint(k.muted),
                          semanticLabel: shareText(share),
                        ),
                ),
              ],
            ),
          ),
          const H(Gap.xs),
          if (onChanged == null)
            Text(format(value).trim(), style: KType.figure.size(19).tint(k.ink))
          else
            KStepper(
              label: title.toLowerCase(),
              value: value,
              min: range.$1,
              max: range.$2,
              step: step,
              format: format,
              compact: true,
              onChanged: onChanged,
            ),
        ],
      ),
    );
  }
}
