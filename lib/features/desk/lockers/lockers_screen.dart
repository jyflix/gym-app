import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import 'locker_counts.dart';
import 'locker_kind.dart';
import 'locker_moves.dart';
import 'locker_wall.dart';

/// The locker wall. Tap a door to look inside and hand it out, take it back or
/// have it repaired.
class LockersScreen extends ConsumerStatefulWidget {
  const LockersScreen({super.key});

  @override
  ConsumerState<LockersScreen> createState() => _LockersScreenState();
}

class _LockersScreenState extends ConsumerState<LockersScreen> {
  final _scroll = ScrollController();
  final Map<int, GlobalKey> _doors = {};
  LockerKind? _only;

  /// The locker that is being looked into.
  int? _open;

  /// Extra room below the wall, so the last row can move clear of the sheet.
  double _room = 0;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _find() async {
    final number = await findLocker(context, ref);
    if (number == null || !mounted) return;
    setState(() => _only = null);
    await _look(number);
  }

  Future<void> _look(int number) async {
    if (_open != null) return;
    final reduced = Motion.reduced(context);
    setState(() {
      _open = number;
      _room = MediaQuery.sizeOf(context).height * .5;
    });
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    _bringUp(number);
    // Let the door swing before the sheet asks for attention.
    if (!reduced) {
      await Future<void>.delayed(const Duration(milliseconds: 380));
    }
    if (!mounted) return;
    await lookInto(context, ref, number);
    if (!mounted) return;
    setState(() => _open = null);
    await _settle();
  }

  /// Scrolls a door that the sheet would cover into the upper half.
  void _bringUp(int number) {
    final door = _doors[number]?.currentContext;
    final box = door?.findRenderObject();
    if (door == null || box is! RenderBox || !box.hasSize) return;
    final screen = MediaQuery.sizeOf(context).height;
    final top = box.localToGlobal(Offset.zero).dy;
    final free = MediaQuery.paddingOf(context).top + 70;
    if (top > free && top + box.size.height < screen * .46) return;
    Scrollable.ensureVisible(
      door,
      alignment: .26,
      duration: Motion.reduced(context) ? Duration.zero : Motion.slow,
      curve: Motion.move,
    );
  }

  /// Takes the extra room away again without a jump.
  Future<void> _settle() async {
    if (_scroll.hasClients) {
      final end = _scroll.position.maxScrollExtent - _room;
      if (_scroll.offset > end) {
        final to = end < 0 ? 0.0 : end;
        if (Motion.reduced(context)) {
          _scroll.jumpTo(to);
        } else {
          await _scroll.animateTo(
            to,
            duration: Motion.slow,
            curve: Motion.move,
          );
        }
      }
    }
    if (mounted && _open == null) setState(() => _room = 0);
  }

  @override
  Widget build(BuildContext context) {
    if (!ref.watch(canProvider(Permission.manageLockers))) {
      return KScreen(
        title: 'Lockers',
        leading: const MeButton(),
        actions: [bell(context, ref)],
        children: const [
          Needs(Permission.manageLockers, child: SizedBox.shrink()),
        ],
      );
    }
    final counts = {
      for (final kind in LockerKind.values)
        kind: ref.watch(
          gymProvider.select(
            (g) => g.lockers.where((l) => LockerKind.of(l) == kind).length,
          ),
        ),
    };
    return KScreen(
      title: 'Lockers',
      subtitle: counts[LockerKind.free] == 0
          ? 'Every locker is taken right now'
          : 'Tap a door to open it',
      controller: _scroll,
      leading: const MeButton(),
      actions: [
        bell(context, ref),
        BarAction(Ph.magnifyingGlass, 'Find a locker', _find),
      ],
      hero: Padding(
        padding: KScreen.pagePadding(context).copyWith(top: Gap.xl),
        child: LockerCounts(
          counts: counts,
          only: _only,
          onTap: (kind) => setState(() => _only = _only == kind ? null : kind),
        ),
      ),
      children: [
        Padding(
          padding: EdgeInsets.only(bottom: _room),
          child: LockerWall(
            open: _open,
            only: _only,
            keyOf: (n) => _doors.putIfAbsent(n, GlobalKey.new),
            onTap: _look,
          ),
        ),
      ],
    );
  }
}
