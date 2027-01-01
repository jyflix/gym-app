import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import '../words.dart';
import 'machine_row.dart';
import 'wear_dial.dart';

/// Which machines the list shows.
enum _Show {
  all('All'),
  soon('Service soon'),
  down('Out of order'),
  watch('Keep an eye on it'),
  ok('Working');

  const _Show(this.label);

  final String label;

  bool has(Machine m) => switch (this) {
    all => true,
    soon => m.wearAt(now()) >= WearDial.warnFrom,
    down => m.status == MachineStatus.down,
    watch => m.status == MachineStatus.watch,
    ok => m.status == MachineStatus.ok,
  };
}

/// Every machine in the club. The gauges on the floor want service first, the
/// rest is sorted the same way, zone by zone.
class MachinesScreen extends ConsumerStatefulWidget {
  const MachinesScreen({super.key});

  @override
  ConsumerState<MachinesScreen> createState() => _MachinesScreenState();
}

class _MachinesScreenState extends ConsumerState<MachinesScreen> {
  static const _onPanel = 6;

  final _search = TextEditingController();
  _Show _show = _Show.all;

  /// The machine that was opened from the list. Its gauge flies from there,
  /// even when it is also on the panel.
  String? _opened;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _open(Machine m, {required bool fromList}) {
    FocusScope.of(context).unfocus();
    setState(() => _opened = fromList ? m.id : null);
    context.push('/tech/machine/${m.id}');
  }

  void _showAll() => setState(() {
    _show = _Show.all;
    _search.clear();
  });

  @override
  Widget build(BuildContext context) {
    // The days to the next service count down overnight.
    ref.watch(gymProvider.select((_) => dayOf(now())));
    final machines = [...ref.watch(gymProvider.select((g) => g.machines))]
      ..sort((a, b) => a.nextService.compareTo(b.nextService));
    final down = machines.where(_Show.down.has).length;
    final next = machines.take(_onPanel).toList();
    final word = _search.text.trim().toLowerCase();
    final found = [
      for (final m in machines)
        if (_show.has(m) &&
            (word.isEmpty ||
                m.name.toLowerCase().contains(word) ||
                m.zone.label.toLowerCase().contains(word)))
          m,
    ];
    // Zones come in the order of their first service.
    final zones = {for (final m in found) m.zone};
    return KScreen(
      title: 'Machines',
      subtitle: down == 0
          ? 'All ${machines.length} are running.'
          : '${machines.length - down} of ${machines.length} are running.',
      leading: const MeButton(),
      actions: [bell(context, ref)],
      hero: _Panel(
        machines: next,
        flies: (m) => _opened != m.id,
        onTap: (m) => _open(m, fromList: false),
      ),
      children: [
        KSearchField(
          hint: 'Find a machine',
          controller: _search,
          onChanged: (_) => setState(() {}),
        ),
        Bleed(
          child: ChipBar(
            options: _Show.values,
            value: _show,
            padding: KScreen.pagePadding(context),
            labelOf: (s) => s.label,
            countOf: (s) =>
                s == _Show.all ? null : machines.where(s.has).length,
            onChanged: (s) => setState(() => _show = s),
          ),
        ),
        if (found.isEmpty)
          EmptyState(
            title: word.isEmpty ? 'None right now' : 'No machine like that',
            body: word.isEmpty
                ? 'Good. Nothing to do here.'
                : 'Try another word, or go through all of them.',
            action: 'Show all',
            onAction: _showAll,
          ),
        for (final zone in zones)
          Section(
            key: ValueKey(zone),
            title: zone.label,
            child: KGroup(
              indent: 72,
              children: [
                for (final m in found)
                  if (m.zone == zone)
                    MachineRow(
                      key: ValueKey(m.id),
                      machine: m,
                      fly:
                          _opened == m.id ||
                          !next.any((other) => other.id == m.id),
                      onTap: () => _open(m, fromList: true),
                    ),
              ],
            ),
          ),
      ],
    );
  }
}

/// A row of gauges, like on the wall of a boiler room. The big one runs out
/// first.
class _Panel extends StatelessWidget {
  const _Panel({
    required this.machines,
    required this.flies,
    required this.onTap,
  });

  final List<Machine> machines;
  final bool Function(Machine m) flies;
  final ValueChanged<Machine> onTap;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final gutter = KScreen.pagePadding(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: gutter.copyWith(top: 20, bottom: 14),
          child: Text('Next for service', style: KType.heading.tint(k.onFloor)),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: gutter,
          clipBehavior: Clip.none,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            spacing: Gap.lg,
            children: [
              for (final (i, m) in machines.indexed)
                _Gauge(
                  key: ValueKey(m.id),
                  machine: m,
                  size: i == 0 ? 156 : 116,
                  flies: flies(m),
                  delay: Duration(milliseconds: 200 + 90 * i),
                  onTap: () => onTap(m),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Gauge extends StatelessWidget {
  const _Gauge({
    super.key,
    required this.machine,
    required this.size,
    required this.flies,
    required this.delay,
    required this.onTap,
  });

  final Machine machine;
  final double size;
  final bool flies;
  final Duration delay;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final days = machine.serviceIn;
    return Pressable(
      onTap: onTap,
      label: '${machine.name}, ${lower(machine.serviceWords)}',
      scale: .95,
      child: SizedBox(
        width: size,
        child: Column(
          children: [
            HeroMode(
              enabled: flies,
              child: WearDial(
                tag: machine.id,
                wear: machine.wearAt(now()),
                size: size,
                onFloor: true,
                delay: delay,
                child: MediaQuery.withNoTextScaling(
                  child: Column(
                    children: [
                      Text(
                        '${days.abs()}',
                        style: KType.figure
                            .size(size * .23)
                            .tint(days < 0 ? Plate.red.inkOnDark : k.onFloor),
                      ),
                      Text(
                        days < 0
                            ? 'late'
                            : days == 1
                            ? 'day'
                            : 'days',
                        style: KType.micro.tint(k.onFloorMuted),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const V(Gap.sm),
            Text(
              machine.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: KType.caption.weight(600).tint(k.onFloor),
            ),
          ],
        ),
      ),
    );
  }
}
