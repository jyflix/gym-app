import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import 'usual.dart';

/// The three numbers that matter, each next to what it usually is.
class PulseTiles extends StatelessWidget {
  const PulseTiles({super.key, required this.money});

  /// Whether takings may be shown.
  final bool money;

  @override
  Widget build(BuildContext context) => TileRow(
    children: [const _Members(), const _Inside(), if (money) const _Takings()],
  );
}

class _Members extends ConsumerWidget {
  const _Members();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref
      ..watch(gymProvider.select((g) => g.people))
      ..watch(gymProvider.select((g) => g.memberships));
    final gym = ref.read(gymProvider);
    final count = gym.activeMemberCount;
    final last = gym.months.lastOrNull;
    return _Tile(
      label: 'Members',
      value: count,
      change: last == null ? 0 : count - last.members,
      against: last == null
          ? 'so far'
          : '${last.members} in ${Fmt.shortMonth(last.month)}',
      onTap: () => context.go('/owner/people'),
    );
  }
}

class _Inside extends ConsumerWidget {
  const _Inside();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final inside = ref.watch(gymProvider.select((g) => g.insideCount));
    ref.watch(gymProvider.select((g) => g.traffic));
    final usual = usualCrowd(ref.read(gymProvider), now());
    return _Tile(
      label: 'Inside now',
      value: inside,
      change: inside - usual,
      against: inside == usual ? 'as usual' : 'usually $usual',
      onTap: () => context.push('/owner/busy'),
    );
  }
}

class _Takings extends ConsumerWidget {
  const _Takings();

  /// "₹850", "₹5.4K", "₹45K". Short enough to keep its size in a small tile.
  static String _short(num v) {
    if (v < 1000) return Fmt.money(v);
    if (v >= 100000) return Fmt.moneyShort(v);
    return '${Fmt.currency}${Fmt.plain(v / 1000, v < 10000 ? 1 : 0)}K';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(gymProvider.select((g) => g.payments));
    final gym = ref.read(gymProvider);
    final t = now();
    final taken = takenToday(gym, t);
    final usual = usualTakings(gym, t);
    return _Tile(
      label: 'Taken today',
      value: taken,
      format: _short,
      change: taken - usual,
      against: taken == usual ? 'as usual' : 'usually ${_short(usual)}',
      onTap: () => context.go('/owner/money'),
    );
  }
}

/// A number with an arrow, and under it what it is measured against.
class _Tile extends StatelessWidget {
  const _Tile({
    required this.label,
    required this.value,
    required this.change,
    required this.against,
    required this.onTap,
    this.format = Fmt.number,
  });

  final String label;
  final num value;

  /// Only the sign matters.
  final int change;
  final String against;
  final String Function(num value) format;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    Widget line(String text) => _Fit(
      child: Text(text, maxLines: 1, style: KType.caption.tint(k.muted)),
    );
    return KPress(
      onTap: onTap,
      label: '$label ${format(value)}, $against',
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 13, 12, 13),
        decoration: BoxDecoration(
          color: k.surface,
          borderRadius: BorderRadius.circular(Corner.card),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(child: line(label)),
                if (change != 0)
                  Padding(
                    padding: const EdgeInsets.only(left: 4),
                    child: Icon(
                      change > 0 ? Ph.arrowUp : Ph.arrowDown,
                      size: 15,
                      color: change > 0 ? k.good : k.bad,
                    ),
                  ),
              ],
            ),
            const V(4),
            // As tall as a full-size number, so that what is below lines up.
            SizedBox(
              height: MediaQuery.textScalerOf(context).scale(30),
              child: _Fit(
                child: RollingNumber(
                  value,
                  format: format,
                  style: KType.figure.tint(k.ink),
                ),
              ),
            ),
            const V(3),
            line(against),
          ],
        ),
      ),
    );
  }
}

/// Shrinks its child rather than cutting it off.
class _Fit extends StatelessWidget {
  const _Fit({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: Alignment.centerLeft,
    child: child,
  );
}
