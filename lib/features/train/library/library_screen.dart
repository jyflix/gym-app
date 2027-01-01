import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import '../exercise/exercise_search.dart';
import '../exercise/still_figure.dart';
import 'exercise_card.dart';
import 'muscle_picker.dart';
import 'spring_grid.dart';

/// Every exercise in the club: pick a muscle on the body, then what you have to
/// train it with.
class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key, this.muscle});

  /// Already picked when the screen opens.
  final Muscle? muscle;

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  final _search = TextEditingController();
  late Muscle? _muscle = widget.muscle;
  Kit? _kit;

  /// The whole body is on show.
  late bool _open = widget.muscle == null;

  /// Kept, so that cards which only move are not built again.
  final _cards = {for (final e in exerciseLibrary) e.id: ExerciseCard(e)};

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _pick(Muscle muscle) => setState(() {
    _muscle = muscle;
    _open = false;
    if (!_kitsFor(muscle).contains(_kit)) _kit = null;
  });

  void _reopen() {
    FocusScope.of(context).unfocus();
    setState(() {
      _muscle = null;
      _open = true;
    });
  }

  /// Typing needs the room, so the body makes way. It comes back when nothing
  /// was typed.
  void _focused(bool typing) {
    final idle = _muscle == null && _search.text.isEmpty;
    if (typing ? !_open : _open || !idle) return;
    setState(() => _open = !typing);
  }

  void _showAll() {
    _search.clear();
    _kit = null;
    _reopen();
  }

  List<Kit?> _kitsFor(Muscle? muscle) {
    final found = findExercises(muscle: muscle);
    final kits = {for (final e in found.best.followedBy(found.also)) e.kit};
    return [
      null,
      for (final k in Kit.values)
        if (kits.contains(k)) k,
    ];
  }

  int _count(Found found) => found.best.length + found.also.length;

  TextScaler get _scaler => MediaQuery.textScalerOf(context);

  GridItem _item(Exercise e) => GridItem(
    e.id,
    _cards[e.id]!,
    heightAt: (width) =>
        ExerciseCard.heightOf(e, width: width, scaler: _scaler),
  );

  @override
  Widget build(BuildContext context) {
    final found = findExercises(
      muscle: _muscle,
      kit: _kit,
      query: _search.text,
    );
    final gutter = KScreen.pagePadding(context);
    final among = _count(findExercises(muscle: _muscle, kit: _kit));
    return RepStage(
      child: KScreen(
        title: 'Exercises',
        gap: 6,
        hero: Padding(
          padding: gutter.copyWith(top: 14),
          child: MusclePicker(
            muscle: _muscle,
            open: _open,
            onPick: _pick,
            onReopen: _reopen,
          ),
        ),
        slivers: [
          SliverPadding(
            padding: gutter.copyWith(top: 10),
            sliver: SpringGrid(
              leastWidth: ExerciseCard.leastWidth(_scaler),
              items: [
                for (final e in found.best) _item(e),
                if (found.best.isNotEmpty && found.also.isNotEmpty)
                  GridItem(
                    'also',
                    _AlsoFor(_muscle!),
                    wide: true,
                    heightAt: (_) => _scaler.scale(44).ceilToDouble(),
                  ),
                for (final e in found.also) _item(e),
              ],
            ),
          ),
          if (_count(found) == 0)
            SliverToBoxAdapter(
              child: Reveal(
                child: EmptyState(
                  title: 'Nothing found',
                  body: _search.text.trim().isEmpty
                      ? 'There is no exercise like that yet.'
                      : 'No exercise fits "${_search.text.trim()}". '
                            'Try a shorter word.',
                  action: 'Show all exercises',
                  onAction: _showAll,
                ),
              ),
            ),
        ],
        children: [
          Focus(
            canRequestFocus: false,
            skipTraversal: true,
            onFocusChange: _focused,
            child: KSearchField(
              controller: _search,
              hint: 'Search ${Fmt.count(among, 'exercise')}',
              onChanged: (_) => setState(() {}),
            ),
          ),
          Bleed(
            child: ChipBar<Kit?>(
              padding: gutter,
              options: _kitsFor(_muscle),
              value: _kit,
              labelOf: (kit) => kit?.label ?? 'All kit',
              onChanged: (kit) => setState(() => _kit = kit),
            ),
          ),
        ],
      ),
    );
  }
}

class _AlsoFor extends StatelessWidget {
  const _AlsoFor(this.muscle);

  final Muscle muscle;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.bottomLeft,
    child: Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Text(
        'Also for your ${muscle.label.toLowerCase()}',
        style: KType.title.size(18).tint(context.k.ink),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    ),
  );
}
