import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import '../log/open_client.dart';
import 'consults.dart';
import 'ticking.dart';
import 'write_up.dart';

/// Who comes next and how long that is away. Once they are here, the way to
/// finish.
class NextConsult extends ConsumerWidget {
  const NextConsult({super.key, required this.staffId});

  final String staffId;

  /// From here on every second counts.
  static const _closing = Duration(minutes: 5);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(gymProvider.select((g) => g.appointments));
    Appointment? next(DateTime t) =>
        nextConsult(ref.read(gymProvider), staffId, t);
    return Ticking(
      every: (t) {
        final left = next(t)?.start.difference(t);
        return left == null || left.isNegative || left > _closing
            ? const Duration(minutes: 1)
            : const Duration(seconds: 1);
      },
      builder: (context, t) {
        final a = next(t);
        return a == null
            ? const _NothingPlanned()
            : Section(
                title: t.isBefore(a.start) ? 'Next consult' : 'With you now',
                child: _Card(key: ValueKey(a.id), consult: a, t: t),
              );
      },
    );
  }
}

class _Card extends ConsumerWidget {
  const _Card({super.key, required this.consult, required this.t});

  final Appointment consult;
  final DateTime t;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    final a = consult;
    final who = ref.watch(gymProvider.select((g) => g.person(a.memberId)));
    final live = !t.isBefore(a.start);
    final tag = 'consult-${a.id}';
    return KCard(
      onTap: () => openClient(context, who.id, from: tag),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              // An egg timer: the rim runs empty during the last hour, and then
              // during the consult.
              PlateRing(
                value: live
                    ? a.end.difference(t).inSeconds / (a.minutes * 60)
                    : (a.start.difference(t).inSeconds / 3600).clamp(0, 1),
                size: 72,
                thickness: 4.5,
                label: live ? 'Time left' : 'Time until it starts',
                child: FlyingFace(look: who.look, size: 56, tag: tag),
              ),
              const H(14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      live ? 'Until ${Fmt.time(a.end)}' : Fmt.dayTime(a.start),
                      style: KType.label.tint(k.accentInk),
                    ),
                    const V(3),
                    Text(
                      who.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: KType.heading.size(18).tint(k.ink),
                    ),
                    const V(2),
                    Text(
                      a.focus.isEmpty ? a.kind.label : a.focus,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: KType.caption.tint(k.muted),
                    ),
                  ],
                ),
              ),
              if (!live) ...[
                const H(Gap.md),
                _Countdown(a.start.difference(t)),
              ],
            ],
          ),
          if (live) ...[
            const V(Gap.lg),
            KButton(
              'Finish and write up',
              size: KButtonSize.medium,
              expand: true,
              onPressed: () => writeUp(context, consult: a, who: who),
            ),
          ],
        ],
      ),
    );
  }
}

/// Time that is left, in its largest unit: "3 days", "17 h", "42 min", and
/// running seconds at the very end.
class _Countdown extends StatelessWidget {
  const _Countdown(this.left);

  final Duration left;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final style = KType.figure.size(28).tint(k.ink);
    final seconds = left.inSeconds.clamp(0, 1 << 30);
    final minutes = (seconds / 60).ceil();
    if (left <= NextConsult._closing) {
      return _Stack(
        unit: 'min',
        label: '${Fmt.clockTime(left)} to go',
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            RollingNumber(seconds ~/ 60, style: style, mass: Mass.kg5),
            Text(':', style: style),
            RollingNumber(
              seconds % 60,
              style: style,
              mass: Mass.kg5,
              format: (v) => '$v'.padLeft(2, '0'),
            ),
          ],
        ),
      );
    }
    final (n, unit) = minutes < 60
        ? (minutes, 'min')
        : minutes < 60 * 24
        ? (minutes ~/ 60, 'h')
        : (minutes ~/ (60 * 24), minutes < 60 * 48 ? 'day' : 'days');
    return _Stack(
      unit: unit,
      label: '$n $unit to go',
      child: RollingNumber(n, style: style, mass: Mass.kg25),
    );
  }
}

class _Stack extends StatelessWidget {
  const _Stack({required this.unit, required this.label, required this.child});

  final String unit;
  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
    label: label,
    excludeSemantics: true,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        child,
        Text(unit, style: KType.caption.tint(context.k.muted)),
      ],
    ),
  );
}

class _NothingPlanned extends StatelessWidget {
  const _NothingPlanned();

  @override
  Widget build(BuildContext context) => const KGroup(
    children: [
      KRow(
        leading: IconWell(Ph.calendarBlankFill, tone: Tone.accent),
        title: 'No consults planned',
        subtitle: 'Clients ask for a time in the app. You can also plan one on their page.',
        subtitleLines: 4,
      ),
    ],
  );
}
