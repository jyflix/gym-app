import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../core/core.dart';
import '../../../core/figure/floor_map.dart';
import '../../../data/data.dart';
import 'job_tag.dart';
import 'my_reports.dart';
import 'problems.dart';

/// Tells the technician what is broken, in four taps: where, which one, what,
/// and whether it can still be used.
class ReportScreen extends ConsumerStatefulWidget {
  const ReportScreen({super.key, this.machineId});

  /// Starts with this machine picked, for links from elsewhere.
  final String? machineId;

  @override
  ConsumerState<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends ConsumerState<ReportScreen> {
  /// Longest free text that still works as the title of a job.
  static const _short = 44;

  final _words = TextEditingController();
  final _page = ScrollController();

  Zone? _zone;

  /// Whether the second question is answered. [_machine] stays null for
  /// something that is not a machine.
  bool _picked = false;
  Machine? _machine;
  Problem? _problem;

  /// There are words in the text field.
  bool _said = false;
  bool _usable = true;
  Ticket? _sent;

  @override
  void initState() {
    super.initState();
    final m = ref.read(gymProvider).machine(widget.machineId);
    if (m == null) return;
    _zone = m.zone;
    _machine = m;
    _picked = true;
  }

  @override
  void dispose() {
    _words.dispose();
    _page.dispose();
    super.dispose();
  }

  /// Moves on. The next question is always the last thing on the page.
  void _step(VoidCallback change) {
    setState(change);
    Future.delayed(const Duration(milliseconds: 260), () {
      if (!mounted || !_page.hasClients) return;
      final end = _page.position.maxScrollExtent;
      Motion.reduced(context)
          ? _page.jumpTo(end)
          : _page.animateTo(end, duration: Motion.slow, curve: Motion.move);
    });
  }

  void _pickZone(Zone zone) => _step(() {
    _zone = zone == _zone ? null : zone;
    _picked = false;
    _machine = null;
    _problem = null;
    _usable = true;
  });

  void _pickMachine(Machine? machine) => _step(() {
    _picked = true;
    _machine = machine;
    _problem = null;
    _usable = true;
  });

  void _pickProblem(Problem problem) => _step(() {
    _problem = problem == _problem ? null : problem;
    _usable = !(_problem?.risky ?? false);
  });

  /// The first words bring up the last question.
  void _typed(String text) {
    final before = _said;
    _said = text.trim().isNotEmpty;
    if (before == _said) return;
    _problem == null ? _step(() {}) : setState(() {});
  }

  bool get _ready => _picked && (_problem != null || _said);

  /// Names the job: "Treadmill 2, belt slips". Long stories are cut after a
  /// word, and kept in full as the detail.
  String _title(String words) {
    if (_problem case final p?) {
      return '${_machine?.name ?? _zone!.label}, ${p.name.toLowerCase()}';
    }
    final name = _machine == null ? '' : '${_machine!.name}, ';
    if (words.length <= _short) return '$name$words';
    final cut = words.lastIndexOf(' ', _short);
    return '$name${words.substring(0, cut < 12 ? _short : cut)}…';
  }

  void _send() {
    final words = _words.text.trim();
    Ticket? ticket;
    final ok = attempt(
      context,
      () => ticket = ref
          .read(gymProvider.notifier)
          .reportIssue(
            title: _title(words),
            detail: _problem == null && words.length <= _short ? '' : words,
            zone: _zone!,
            machineId: _machine?.id,
            priority: _usable ? Priority.normal : Priority.urgent,
            unusable: !_usable,
          ),
    );
    if (!ok) return;
    FocusScope.of(context).unfocus();
    Haptics.fire(Haptic.heavy);
    setState(() => _sent = ticket);
  }

  void _again() => setState(() {
    _sent = null;
    _zone = null;
    _picked = false;
    _machine = null;
    _problem = null;
    _usable = true;
    _said = false;
    _words.clear();
  });

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(meProvider);
    if (me == null) return const SizedBox.shrink();
    if (!ref.watch(canProvider(Permission.reportIssues))) {
      return const KScreen(
        title: 'Report a problem',
        children: [Needs(Permission.reportIssues, child: SizedBox.shrink())],
      );
    }
    if (_sent case final ticket?) {
      return ReportSent(
        key: ValueKey(ticket.id),
        ticket: ticket,
        unusable: !_usable && ticket.machineId != null,
        onAnother: _again,
      );
    }
    ref.watch(gymProvider.select((g) => g.tickets));
    // People on the map are only there to find your way, so they don't have to
    // be up to the second.
    final gym = ref.read(gymProvider);
    final zone = _zone;
    final tech = gym.withRole(Role.technician).firstOrNull;
    return KScreen(
      key: const ValueKey('form'),
      title: 'What is broken?',
      subtitle: 'Tap the place on the map.',
      controller: _page,
      bottom: !_ready
          ? null
          : KButton(
              me.role == Role.technician || tech == null
                  ? 'Add it to the list'
                  : 'Send to ${tech.firstName}',
              icon: Ph.paperPlaneTiltFill,
              expand: true,
              onPressed: _send,
            ),
      children: [
        KCard(
          padding: const EdgeInsets.fromLTRB(Gap.sm, Gap.sm, Gap.sm, Gap.md),
          child: Column(
            children: [
              FloorMap(
                people: gym.zoneCounts,
                alerts: gym.alerts,
                height: 224,
                onFloor: false,
                showLabels: false,
                selected: zone,
                onTap: _pickZone,
              ),
              const V(Gap.sm),
              AnimatedSwitcher(
                duration: Motion.base,
                child: Text(
                  zone?.label ?? 'Orange means we know about something there.',
                  key: ValueKey(zone),
                  textAlign: TextAlign.center,
                  style: zone == null
                      ? KType.caption.tint(context.k.muted)
                      : KType.heading.tint(context.k.ink),
                ),
              ),
            ],
          ),
        ),
        if (zone == null)
          MyReports(personId: me.id)
        else ...[
          _Question(
            title: 'Which one?',
            child: _Machines(
              machines: [
                for (final m in gym.machines)
                  if (m.zone == zone) m,
              ],
              gym: gym,
              picked: _picked,
              value: _machine,
              onPick: _pickMachine,
            ),
          ),
          if (_picked) ...[
            if (_known(gym) case final known?) _Known(ticket: known, gym: gym),
            _Question(
              title: 'What is wrong?',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    spacing: Gap.sm,
                    children: [
                      for (final p in problemsFor(zone, _machine))
                        KChip(
                          p.name,
                          selected: p == _problem,
                          onTap: () => _pickProblem(p),
                        ),
                    ],
                  ),
                  const V(Gap.md),
                  KField(
                    label: _problem == null
                        ? 'Or in your own words'
                        : 'Anything else? You can leave this empty',
                    controller: _words,
                    maxLines: 2,
                    maxLength: 200,
                    capitalization: TextCapitalization.sentences,
                    onChanged: _typed,
                  ),
                ],
              ),
            ),
          ],
          if (_ready)
            _Question(
              title: 'Can it still be used?',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  KSegmented(
                    options: const [true, false],
                    value: _usable,
                    labelOf: (v) => v ? 'Yes, for now' : 'No, keep off it',
                    onChanged: (v) => setState(() => _usable = v),
                  ),
                  const V(Gap.sm),
                  AnimatedSwitcher(
                    duration: Motion.base,
                    layoutBuilder: (child, old) => Stack(
                      alignment: Alignment.topLeft,
                      children: [...old, ?child],
                    ),
                    child: Text(
                      _usable
                          ? 'It gets looked at this week.'
                          : _machine == null
                          ? 'It gets looked at today.'
                          : 'It gets looked at today, and everyone sees that it is out of order.',
                      key: ValueKey(_usable),
                      style: KType.caption.tint(context.k.muted),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ],
    );
  }

  /// A job that is already open for the picked machine.
  Ticket? _known(GymState gym) => _machine == null
      ? null
      : gym.ticketsOf(_machine!.id).where((t) => t.isOpen).firstOrNull;
}

class _Question extends StatelessWidget {
  const _Question({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      Section(title: title, gap: Gap.xs, child: child);
}

class _Machines extends StatelessWidget {
  const _Machines({
    required this.machines,
    required this.gym,
    required this.picked,
    required this.value,
    required this.onPick,
  });

  final List<Machine> machines;
  final GymState gym;
  final bool picked;
  final Machine? value;
  final ValueChanged<Machine?> onPick;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: Gap.sm,
    children: [
      for (final m in machines)
        KChip(
          m.name,
          // Something about it is known already.
          icon: gym.ticketsOf(m.id).any((t) => t.isOpen) ? Ph.wrenchFill : null,
          selected: picked && value?.id == m.id,
          onTap: () => onPick(m),
        ),
      KChip(
        'Something else',
        selected: picked && value == null,
        onTap: () => onPick(null),
      ),
    ],
  );
}

/// Saves people from reporting what is already being worked on.
class _Known extends StatelessWidget {
  const _Known({required this.ticket, required this.gym});

  final Ticket ticket;
  final GymState gym;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final who = gym.personOrNull(ticket.assigneeId)?.firstName;
    return KCard(
      color: k.warnSoft,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Ph.wrenchFill, size: 20, color: k.warn),
          const H(Gap.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('We know about this', style: KType.strong.tint(k.ink)),
                const V(2),
                Text(
                  '${ticket.title}. ${switch (ticket.status) {
                    TicketStatus.open => 'Reported ${Fmt.ago(ticket.opened)}.',
                    TicketStatus.doing => '${who ?? 'Someone'} is on it.',
                    TicketStatus.waiting => '${who ?? 'The team'} is waiting for parts.',
                    TicketStatus.done => 'Fixed.',
                  }} Only go on if it is something else.',
                  style: KType.caption.size(14).tint(k.ink),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
