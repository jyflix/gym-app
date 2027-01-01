import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../core/core.dart';
import '../../../core/figure/floor_map.dart';
import '../../../data/data.dart';
import '../report_sheet.dart';
import 'zone_panel.dart';

/// Where it hurts: the club from above with a marker on every problem.
class MapScreen extends ConsumerStatefulWidget {
  const MapScreen({super.key});

  @override
  ConsumerState<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends ConsumerState<MapScreen> {
  final _scroll = ScrollController();
  Zone? _zone;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _look(Zone? zone) {
    setState(() => _zone = zone == _zone ? null : zone);
    if (!_scroll.hasClients || _scroll.offset < 1) return;
    Motion.reduced(context)
        ? _scroll.jumpTo(0)
        : _scroll.animateTo(0, duration: Motion.slow, curve: Motion.move);
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(gymProvider.select((g) => g.tickets));
    final jobs = ref.read(gymProvider).openTickets;
    final canReport = ref.watch(canProvider(Permission.reportIssues));
    final zone = _zone;
    final size = MediaQuery.sizeOf(context);
    return KScreen(
      title: jobs.isEmpty
          ? 'Nothing is broken'
          : Fmt.count(jobs.length, 'open job'),
      subtitle: 'Tap a zone to look closer.',
      leading: const MeButton(),
      actions: [bell(context, ref)],
      controller: _scroll,
      hero: Padding(
        padding: const EdgeInsets.only(top: Gap.sm),
        child: _Floor(
          zone: zone,
          // As wide as the phone allows, without air above it.
          height: math
              .min(400, math.min(size.height * .42, size.width * .7))
              .floorToDouble(),
          onTap: _look,
        ),
      ),
      bottom: zone != null && canReport
          ? KButton(
              'Report a problem here',
              icon: Ph.plus,
              expand: true,
              onPressed: () => reportHere(context, ref, zone: zone),
            )
          : null,
      children: [
        zone == null
            ? ZoneList(key: const ValueKey('zones'), jobs: jobs, onTap: _look)
            : ZonePanel(
                key: ValueKey(zone),
                zone: zone,
                onClose: () => _look(null),
              ),
      ],
    );
  }
}

/// The map moves with everyone who comes and goes, so it listens by itself.
class _Floor extends ConsumerWidget {
  const _Floor({required this.zone, required this.height, required this.onTap});

  final Zone? zone;
  final double height;
  final ValueChanged<Zone> onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref
      ..watch(gymProvider.select((g) => g.visits))
      ..watch(gymProvider.select((g) => g.tickets));
    final gym = ref.read(gymProvider);
    return FloorMap(
      people: gym.zoneCounts,
      alerts: gym.alerts,
      height: height,
      selected: zone,
      onTap: onTap,
    );
  }
}
