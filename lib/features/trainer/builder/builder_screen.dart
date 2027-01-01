import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import '../../train/exercise_picker.dart';
import '../programs/assign_sheet.dart';
import '../programs/program_menu.dart';
import 'builder_floor.dart';
import 'builder_sheets.dart';
import 'day_page.dart';
import 'draft.dart';
import 'exercise_card.dart';
import 'program_math.dart';

/// Writes or changes a programme. People who may not change it can read it.
class BuilderScreen extends ConsumerWidget {
  const BuilderScreen({super.key, required this.id, this.forMember});

  /// A programme, or [fresh] for an empty one.
  final String id;

  /// The client a new programme is written for.
  final String? forMember;

  static const fresh = 'new';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final writes = ref.watch(canProvider(Permission.writePrograms));
    if (id == fresh) {
      if (writes) {
        return _Builder(client: ref.read(gymProvider).personOrNull(forMember));
      }
      return const KScreen(
        title: 'New programme',
        children: [Needs(Permission.writePrograms, child: SizedBox.shrink())],
      );
    }
    final program = ref.watch(gymProvider.select((g) => g.program(id)));
    if (program == null) {
      return KScreen(
        title: 'Programme',
        children: [
          EmptyState(
            title: 'This programme is gone',
            body: 'It was deleted, or the link is old.',
            action: 'See all programmes',
            onAction: () => context.go('/trainer/programs'),
          ),
        ],
      );
    }
    final me = ref.watch(sessionProvider.select((s) => s.personId)) ?? '';
    final owns = ref.watch(
      gymProvider.select((g) => ownsProgram(g, me, program)),
    );
    return _Builder(
      // A programme that changed hands or rights starts over.
      key: ValueKey(writes && owns),
      program: program,
      client: ref.read(gymProvider).personOrNull(program.forMember),
      edits: writes && owns,
      writes: writes,
    );
  }
}

class _Builder extends ConsumerStatefulWidget {
  const _Builder({
    super.key,
    this.program,
    this.client,
    this.edits = true,
    this.writes = true,
  });

  /// Null for a new one.
  final Program? program;
  final Person? client;

  /// Whether this one can be changed, and whether any can be written.
  final bool edits;
  final bool writes;

  @override
  ConsumerState<_Builder> createState() => _BuilderState();
}

class _BuilderState extends ConsumerState<_Builder> {
  late Draft _draft = _clean();
  late String _saved = _draft.print;
  late int _day = _draft.days.first.key;

  /// The exercise with its steppers out.
  int? _item;
  bool _leaving = false;

  final _addKey = GlobalKey();
  Timer? _follow;

  Draft _clean() => switch (widget.program) {
    null => Draft.fresh(ref.read(gymProvider), client: widget.client),
    final p => Draft.of(p),
  };

  bool get _isNew => widget.program == null;
  bool get _changed => !_leaving && _draft.print != _saved;

  @override
  void didUpdateWidget(_Builder old) {
    super.didUpdateWidget(old);
    // Someone else changed it, and there is nothing here to lose.
    if (identical(old.program, widget.program) || _leaving) return;
    if (_draft.print != _saved) return;
    _draft = _clean();
    _saved = _draft.print;
    _day = _draft.days.first.key;
    _item = null;
  }

  @override
  void dispose() {
    _follow?.cancel();
    super.dispose();
  }

  void _change(Draft next) => setState(() => _draft = next);

  // Days ----------------------------------------------------------------------

  void _openDay(int key) => setState(() {
    _day = key;
    _item = null;
  });

  void _addDay() {
    final names = [for (final d in _draft.days) d.name];
    var n = names.length + 1;
    while (names.contains('Day $n')) {
      n++;
    }
    final day = (key: newKey(), name: 'Day $n', items: const <DraftItem>[]);
    _change(_draft.copyWith(days: [..._draft.days, day]));
    _openDay(day.key);
  }

  Future<void> _dayMenu(DraftDay day) async {
    final choice = await showDayMenu(
      context,
      day.name,
      canCopy: _draft.days.length < Draft.mostDays,
      canRemove: _draft.days.length > 1,
    );
    if (choice == null || !mounted) return;
    switch (choice) {
      case DayChoice.rename:
        final name = await askLine(
          context,
          title: 'Rename this day',
          label: 'Name',
          confirm: 'Rename',
          initial: day.name,
        );
        if (name == null || !mounted) return;
        _change(_draft.onDay(day.key, (d) => d.renamed(name)));
      case DayChoice.copy:
        final at = _draft.days.indexWhere((d) => d.key == day.key);
        final copy = day.copy(
          copyName([for (final d in _draft.days) d.name], day.name),
        );
        _change(_draft.copyWith(days: [..._draft.days]..insert(at + 1, copy)));
        _openDay(copy.key);
      case DayChoice.remove:
        _removeDay(day);
    }
  }

  void _removeDay(DraftDay day) {
    final at = _draft.days.indexWhere((d) => d.key == day.key);
    if (at < 0 || _draft.days.length < 2) return;
    final left = [..._draft.days]..removeAt(at);
    _change(_draft.copyWith(days: left));
    _openDay(left[at.clamp(0, left.length - 1)].key);
    KToast.show(
      context,
      '${day.name} is out',
      icon: Ph.trash,
      action: 'Undo',
      onAction: () {
        if (!mounted) return;
        final days = [..._draft.days];
        _change(
          _draft.copyWith(days: days..insert(at.clamp(0, days.length), day)),
        );
        _openDay(day.key);
      },
    );
  }

  // Exercises -----------------------------------------------------------------

  Future<void> _add() async {
    final day = _day;
    final e = await pickExercise(context);
    if (e == null || !mounted) return;
    final item = (
      key: newKey(),
      plan: firstTarget(ref.read(gymProvider), e, memberId: widget.client?.id),
    );
    setState(() {
      _draft = _draft.onDay(day, (d) => d.withItems([...d.items, item]));
      _item = item.key;
    });
    // Once the new row has unfolded, the next one is a tap away again.
    _follow?.cancel();
    _follow = Timer(const Duration(milliseconds: 420), _keepAddInReach);
  }

  /// Scrolls the add button clear of the main action below it.
  void _keepAddInReach() {
    final button = _addKey.currentContext;
    final box = button?.findRenderObject();
    if (!mounted || button == null || box is! RenderBox) return;
    final low = box.localToGlobal(Offset(0, box.size.height)).dy;
    if (low < MediaQuery.sizeOf(context).height * .76) return;
    Scrollable.ensureVisible(
      button,
      alignment: .68,
      duration: Motion.reduced(context) ? Duration.zero : Motion.slow,
      curve: Motion.move,
    );
  }

  Future<void> _choose(DraftItem item, ItemChoice choice) async {
    final e = exerciseById(item.plan.exerciseId);
    switch (choice) {
      case ItemChoice.note:
        final note = await askLine(
          context,
          title: 'Note for ${e.name}',
          label: 'They read this while they train',
          hint: 'Slow on the way down',
          confirm: 'Keep note',
          initial: item.plan.note,
          maxLength: 90,
          optional: true,
        );
        if (note == null || !mounted) return;
        _change(_draft.onItem(item.key, (p) => p.copyWith(note: note)));
      case ItemChoice.swap:
        final to = await pickExercise(context, like: e);
        if (to == null || !mounted) return;
        final target = firstTarget(
          ref.read(gymProvider),
          to,
          memberId: widget.client?.id,
        );
        _change(
          _draft.onItem(
            item.key,
            // The plan for the day stays, the weight belongs to the exercise.
            (p) => to.timed == e.timed && to.isEndurance == e.isEndurance
                ? p.copyWith(exerciseId: to.id, kg: target.kg)
                : target.copyWith(note: p.note),
          ),
        );
      case ItemChoice.remove:
        _remove(item, e.name);
    }
  }

  void _remove(DraftItem item, String name) {
    final day = _day;
    final at = _draft.days
        .where((d) => d.key == day)
        .expand((d) => d.items)
        .toList()
        .indexWhere((i) => i.key == item.key);
    if (at < 0) return;
    setState(() {
      _item = null;
      _draft = _draft.onDay(
        day,
        (d) => d.withItems([...d.items]..removeAt(at)),
      );
    });
    KToast.show(
      context,
      '$name is out',
      icon: Ph.trash,
      action: 'Undo',
      onAction: () {
        if (!mounted) return;
        // A new key, because the old row may still be folding away.
        final back = (key: newKey(), plan: item.plan);
        _change(
          _draft.onDay(
            day,
            (d) => d.withItems(
              [...d.items]..insert(at.clamp(0, d.items.length), back),
            ),
          ),
        );
      },
    );
  }

  // The whole -----------------------------------------------------------------

  Future<void> _facts() async {
    final next = await editFacts(context, _draft);
    if (next != null && mounted) _change(next);
  }

  Future<void> _save() async {
    if (_draft.name.trim().isEmpty) {
      final named = await editFacts(
        context,
        _draft,
        title: 'What is it called?',
        confirm: 'Save programme',
      );
      if (named == null || !mounted) return;
      _change(named);
    }
    final empty = [
      for (final d in _draft.days)
        if (d.items.isEmpty) d.name,
    ];
    if (empty.isNotEmpty) {
      final sure = await confirmSheet(
        context,
        title: empty.length == 1
            ? '${empty.single} is empty'
            : '${empty.length} days are empty',
        body: 'A day without exercises can’t be trained, so it is left out.',
        confirm: 'Save without ${empty.length == 1 ? 'it' : 'them'}',
        cancel: 'Keep writing',
        destructive: false,
      );
      if (!sure || !mounted) return;
    }
    final store = ref.read(gymProvider.notifier);
    final d = _draft;
    final name = d.name.trim();
    final client = _isNew ? widget.client : null;
    final base =
        widget.program ?? const Program(id: '', name: '', authorId: '');
    final ok = attempt(
      context,
      () {
        final id = store.saveProgram(
          base.copyWith(
            name: name,
            goal: d.goal,
            level: d.level,
            weeks: d.weeks,
            days: d.finished,
            forMember: client?.id,
          ),
        );
        if (client != null) store.assignProgram(client.id, id);
      },
      done: client != null
          ? '${client.firstName} starts $name'
          : _isNew
          ? '$name is on your shelf'
          : '$name is saved',
    );
    if (ok) _close();
  }

  Future<void> _leave() async {
    final yes = await confirmSheet(
      context,
      title: 'Leave without saving?',
      body: _isNew
          ? 'This programme is not saved yet.'
          : 'Your changes are not saved yet.',
      confirm: 'Leave',
      cancel: 'Keep writing',
    );
    if (yes && mounted) _close();
  }

  void _close() {
    setState(() => _leaving = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && context.canPop()) context.pop();
    });
  }

  void _copyForMe(Program p) {
    final id = copyProgram(context, ref, p);
    if (id != null) context.pushReplacement('/trainer/program/$id');
  }

  Widget? _main() {
    final p = widget.program;
    if (!widget.writes) return null;
    if (!widget.edits) {
      return KButton(
        'Make your own copy',
        expand: true,
        onPressed: p == null ? null : () => _copyForMe(p),
      );
    }
    if (p != null && !_changed) {
      return KButton(
        'Assign to clients',
        expand: true,
        onPressed: () => assignProgram(context, ref, p),
      );
    }
    // Nothing to save yet: the way to begin is on the page.
    if (_isNew && _draft.plans.isEmpty) return null;
    final client = _isNew ? widget.client : null;
    return KButton(
      client != null
          ? 'Give it to ${client.firstName}'
          : _isNew
          ? 'Save programme'
          : 'Save changes',
      expand: true,
      haptic: Haptic.medium,
      onPressed: _draft.plans.isEmpty ? null : _save,
    );
  }

  @override
  Widget build(BuildContext context) {
    final day = _draft.days.firstWhere(
      (d) => d.key == _day,
      orElse: () => _draft.days.first,
    );
    final edits = widget.edits;
    return PopScope(
      canPop: !_changed,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _leave();
      },
      child: KScreen(
        title: _draft.name.trim().isEmpty ? 'New programme' : _draft.name,
        hero: BuilderFloor(
          draft: _draft,
          open: day.key,
          onOpen: _openDay,
          onAdd: edits && _draft.days.length < Draft.mostDays ? _addDay : null,
          onDetails: edits ? _facts : null,
        ),
        bottom: _main(),
        children: [
          DayPage(
            day: day,
            at: _draft.days.indexOf(day),
            open: _item,
            addKey: _addKey,
            first: _draft.plans.isEmpty,
            onMenu: edits ? () => _dayMenu(day) : null,
            onAdd: edits ? _add : null,
            onOpen: (item) => edits
                ? setState(() => _item = _item == item.key ? null : item.key)
                : context.push('/exercise/${item.plan.exerciseId}'),
            onLift: () => setState(() => _item = null),
            onMove: (from, to) => _change(
              _draft.onDay(
                day.key,
                (d) => d.withItems(moved(d.items, from, to)),
              ),
            ),
            onChanged: (item, plan) =>
                _change(_draft.onItem(item.key, (_) => plan)),
            onChoice: _choose,
          ),
          BuilderNotes(
            program: widget.program,
            client: widget.client,
            edits: edits,
            writes: widget.writes,
          ),
        ],
      ),
    );
  }
}
