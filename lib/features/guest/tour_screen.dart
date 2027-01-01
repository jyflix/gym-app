import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/actions.dart';
import '../../core/core.dart';
import '../../core/figure/floor_map.dart';
import '../../data/data.dart';
import 'journey.dart';
import 'mono.dart';
import 'tour_card.dart';
import 'turn.dart';

/// A walk through the club in miniature. Every zone they look at drops a plate
/// into the row below the map.
class TourScreen extends ConsumerStatefulWidget {
  const TourScreen({super.key});

  @override
  ConsumerState<TourScreen> createState() => _TourScreenState();
}

class _TourScreenState extends ConsumerState<TourScreen> {
  /// The way someone from the front desk would show you around.
  static const _walk = [
    Zone.frontDesk,
    Zone.lockers,
    Zone.cardio,
    Zone.machines,
    Zone.strength,
    Zone.platforms,
    Zone.studio,
    Zone.recovery,
  ];

  final _plates = GlobalKey();
  final _scroll = ScrollController();
  Zone? _zone;
  bool _forward = true;
  Timer? _clap;

  @override
  void dispose() {
    _clap?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  void _look(Zone zone) {
    if (zone == _zone) return;
    final before = _zone == null ? -1 : _walk.indexOf(_zone!);
    setState(() {
      _forward = _walk.indexOf(zone) > before;
      _zone = zone;
    });
    _showCard();
    final seen = ref.read(prefsProvider).toured;
    if (seen.contains(zone.name)) return;
    ref
        .read(prefsProvider.notifier)
        .change((p) => p.copyWith(toured: [...p.toured, zone.name]));
    if (seen.length + 1 < _walk.length) return;
    // The last plate has to land first.
    _clap = Timer(const Duration(milliseconds: 420), () {
      final row = _plates.currentContext;
      if (row != null && row.mounted) ChalkLayer.clapFrom(row);
    });
  }

  /// On a small phone the card starts below the button. Bring it up.
  void _showCard() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!mounted || !_scroll.hasClients) return;
    final end = _scroll.position.maxScrollExtent;
    if ((end - _scroll.offset).abs() < 1) return;
    Motion.reduced(context)
        ? _scroll.jumpTo(end)
        : _scroll.animateTo(end, duration: Motion.slow, curve: Motion.move);
  });

  /// The next zone on the walk they have not seen yet.
  Zone? _nextZone(List<String> seen) {
    final from = _zone == null ? 0 : _walk.indexOf(_zone!) + 1;
    for (var i = 0; i < _walk.length; i++) {
      final zone = _walk[(from + i) % _walk.length];
      if (!seen.contains(zone.name)) return zone;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final seen = ref.watch(prefsProvider.select((p) => p.toured));
    final booked = ref.watch(journeyProvider).isDone(JourneyStep.visit);
    final next = _nextZone(seen);
    final size = MediaQuery.sizeOf(context);
    return KScreen(
      title: 'Look around',
      leading: const Mono(child: MeButton()),
      actions: [bell(context, ref)],
      controller: _scroll,
      hero: Column(
        children: [
          Consumer(
            builder: (context, ref, _) {
              ref.watch(gymProvider.select((g) => g.visits));
              return Mono(
                child: FloorMap(
                  people: ref.read(gymProvider).zoneCounts,
                  // As wide as the phone allows, without air above it.
                  height: math
                      .min(340, math.min(size.height * .37, size.width * .72))
                      .floorToDouble(),
                  selected: _zone,
                  onTap: _look,
                ),
              );
            },
          ),
          const V(Gap.md),
          _PlateRow(
            key: _plates,
            seen: [for (final z in _walk) seen.contains(z.name)],
            current: _zone == null ? null : _walk.indexOf(_zone!),
          ),
        ],
      ),
      bottom: KButton(
        next != null
            ? _zone == null && seen.isEmpty
                  ? 'Start at the front desk'
                  : 'Next: ${next.label.toLowerCase()}'
            : booked
            ? 'See the plans'
            : 'See it for real',
        expand: true,
        onPressed: next != null
            ? () => _look(next)
            : booked
            ? () => context.go('/start/plans')
            : () => context.push('/start/visit'),
      ),
      children: [
        AnimatedSize(
          duration: Motion.base,
          curve: Motion.move,
          alignment: Alignment.topCenter,
          child: KCard(
            padding: const EdgeInsets.only(left: 18, right: 10),
            child: Turn(
              at: _zone ?? 'all',
              forward: _forward,
              fill: false,
              child: TourCard(zone: _zone),
            ),
          ),
        ),
      ],
    );
  }
}

/// One small plate per zone. They roll into their places as zones are seen.
class _PlateRow extends StatelessWidget {
  const _PlateRow({super.key, required this.seen, required this.current});

  final List<bool> seen;
  final int? current;

  static const _size = 24.0;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final count = seen.where((s) => s).length;
    return Semantics(
      label: '$count of ${seen.length} zones seen',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 9,
        children: [
          for (final (i, done) in seen.indexed)
            SpringBuilder(
              to: done ? 1 : 0,
              mass: Mass.kg15,
              builder: (context, v, _) => SpringBuilder(
                to: i == current ? 1 : 0,
                mass: Mass.kg5,
                builder: (context, here, _) => Container(
                  width: _size,
                  height: _size,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      width: 2,
                      color: Color.lerp(
                        k.onFloor.withValues(alpha: .26),
                        k.onFloor,
                        here.clamp(0, 1),
                      )!,
                    ),
                  ),
                  child: Transform.translate(
                    offset: Offset(-(_size + 9) * (1 - v), 0),
                    child: Opacity(
                      opacity: (v * 2).clamp(0, 1),
                      child: Transform.scale(
                        scale: 1 - .24 * here.clamp(0, 1),
                        child: PlateDisc(
                          plate: Plate.white,
                          size: _size,
                          detail: PlateDetail.simple,
                          turn: v - 1,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
