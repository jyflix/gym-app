import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import '../gate/drop_list.dart';
import 'note_flight.dart';
import 'note_sheets.dart';
import 'note_strip.dart';
import 'spike.dart';

/// What the last shift left, and notes for the next one. A note that is dealt
/// with gets a stamp, tears off the pad and drops onto the pin.
class HandoverScreen extends ConsumerStatefulWidget {
  const HandoverScreen({super.key});

  @override
  ConsumerState<HandoverScreen> createState() => _HandoverScreenState();
}

class _HandoverScreenState extends ConsumerState<HandoverScreen>
    with TickerProviderStateMixin {
  final _draft = TextEditingController();
  final _layer = GlobalKey();
  final _spike = GlobalKey();
  final _strips = <String, GlobalKey>{};

  /// Notes on their way to the pile. They are done already, so leaving the
  /// screen early loses nothing.
  final _jobs = <String, NoteJob>{};

  @override
  void dispose() {
    _draft.dispose();
    for (final job in _jobs.values) {
      job.dispose();
    }
    super.dispose();
  }

  HandoverNote? _note(String id) =>
      ref.read(gymProvider).handover.where((n) => n.id == id).firstOrNull;

  void _tick(HandoverNote note) {
    if (_jobs.containsKey(note.id) || (_note(note.id)?.done ?? true)) return;
    final ok = attempt(
      context,
      () => ref.read(gymProvider.notifier).toggleHandover(note.id),
      done: 'One thing less to do',
      icon: Ph.checkCircleFill,
      action: 'Undo',
      onAction: () {
        if (mounted) _back(note.id);
      },
    );
    if (!ok || Motion.reduced(context)) return;
    final job = NoteJob(
      note: note,
      vsync: this,
      onTear: () => _tear(note.id),
      onLand: () => _drop(note.id),
    );
    setState(() => _jobs[note.id] = job);
    job.clock.forward();
  }

  /// Puts a note back on the pad.
  void _back(String id) {
    if (!(_note(id)?.done ?? false)) return;
    _drop(id);
    attempt(context, () => ref.read(gymProvider.notifier).toggleHandover(id));
  }

  void _tear(String id) {
    final strip = _boxOf(_strips[id]);
    final layer = _boxOf(_layer);
    if (strip != null && layer != null) {
      _jobs[id]?.from =
          strip.localToGlobal(Offset.zero, ancestor: layer) & strip.size;
    }
    setState(() {});
  }

  void _drop(String id) {
    final job = _jobs.remove(id);
    if (job == null) return;
    if (job.clock.isCompleted) Haptics.fire(Haptic.light);
    job.dispose();
    setState(() {});
  }

  static RenderBox? _boxOf(GlobalKey? key) {
    final box = key?.currentContext?.findRenderObject();
    return box is RenderBox && box.hasSize ? box : null;
  }

  Offset _landing(int pile) {
    final spike = _boxOf(_spike);
    final layer = _boxOf(_layer);
    if (spike == null || layer == null) return Offset.zero;
    return spike.localToGlobal(Spike.topOf(pile + 1), ancestor: layer);
  }

  Future<void> _write() async {
    final gym = ref.read(gymProvider);
    final me = ref.read(sessionProvider).personId ?? '';
    final leave = await writeNote(
      context,
      draft: _draft,
      next: nextShift(gym, me, now()),
    );
    if (!leave || !mounted) return;
    final ok = attempt(
      context,
      () => ref.read(gymProvider.notifier).addHandover(_draft.text),
    );
    if (ok) _draft.clear();
  }

  @override
  Widget build(BuildContext context) {
    if (!ref.watch(canProvider(Permission.checkIn))) {
      return const KScreen(
        title: 'Handover',
        children: [Needs(Permission.checkIn, child: SizedBox.shrink())],
      );
    }
    final notes = ref.watch(gymProvider.select((g) => g.handover));
    final open = notes.where((n) => !n.done).length;
    final pile = notes.where((n) => n.done && !_jobs.containsKey(n.id)).length;
    final pad = [
      for (final n in notes)
        if (!n.done || _jobs[n.id]?.torn == false) n,
    ];
    final here = {for (final n in pad) n.id};
    _strips.removeWhere((id, _) => !notes.any((n) => n.id == id));
    return Stack(
      key: _layer,
      children: [
        KScreen(
          title: 'Handover',
          hero: _Hero(
            open: open,
            pile: pile,
            spike: _spike,
            onPile: () => showDone(context, onBack: _back),
          ),
          bottom: KButton(
            'Write a note',
            icon: Ph.notePencil,
            expand: true,
            onPressed: _write,
          ),
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (pad.isEmpty)
                  const EmptyState(
                    title: 'Nothing left over',
                    body: 'Is there something the next shift should know? Write it down before you go.',
                  ),
                ClipRRect(
                  borderRadius: BorderRadius.circular(Corner.card),
                  child: DropList(
                    items: pad,
                    idOf: (n) => n.id,
                    itemBuilder: (context, n) => Opacity(
                      // A torn strip leaves only its gap behind.
                      opacity: here.contains(n.id) ? 1 : 0,
                      child: KeyedSubtree(
                        key: _strips.putIfAbsent(n.id, GlobalKey.new),
                        child: NoteStrip(
                          note: n,
                          stamp:
                              _jobs[n.id]?.stamp ?? kAlwaysDismissedAnimation,
                          onTick: () => _tick(n),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
        for (final job in _jobs.values)
          if (job.torn)
            NoteFlight(
              key: ValueKey(job.note.id),
              job: job,
              target: () => _landing(pile),
            ),
      ],
    );
  }
}

/// How much is left to do, next to the pile of what is done.
class _Hero extends StatelessWidget {
  const _Hero({
    required this.open,
    required this.pile,
    required this.spike,
    required this.onPile,
  });

  final int open;
  final int pile;
  final GlobalKey spike;
  final VoidCallback onPile;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Padding(
      padding: KScreen.pagePadding(context).copyWith(top: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                RollingNumber(
                  open,
                  mass: Mass.kg25,
                  style: KType.hero.size(84).tint(k.onFloor),
                  semanticLabel: '$open still to do',
                ),
                Text('still to do', style: KType.heading.tint(k.onFloorMuted)),
              ],
            ),
          ),
          const H(Gap.sm),
          Pressable(
            onTap: onPile,
            label: '$pile done. See the pile',
            scale: .96,
            radius: Corner.card,
            child: Column(
              children: [
                Spike(key: spike, count: pile),
                const V(4),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    RollingNumber(
                      pile,
                      rollIn: false,
                      mass: Mass.kg5,
                      style: KType.heading.tint(k.onFloorMuted),
                    ),
                    Text(' done', style: KType.heading.tint(k.onFloorMuted)),
                    const H(3),
                    Icon(Ph.caretRight, size: 15, color: k.onFloorMuted),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
