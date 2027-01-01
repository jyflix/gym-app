import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import 'coached_figure.dart';

/// The athlete for every exercise of the workout, side by side. Swipe to look
/// at the next one, tap to read how it is done.
class ExercisePages extends StatefulWidget {
  const ExercisePages({
    super.key,
    required this.exercises,
    required this.at,
    required this.hidden,
    required this.onTurn,
    required this.onOpen,
  });

  final List<Exercise> exercises;
  final int at;

  /// Something else is on stage. Pages change at once then, and nobody moves.
  final bool hidden;
  final ValueChanged<int> onTurn;
  final ValueChanged<Exercise> onOpen;

  @override
  State<ExercisePages> createState() => _ExercisePagesState();
}

class _ExercisePagesState extends State<ExercisePages> {
  late final _pages = PageController(initialPage: widget.at);

  /// The page we are on, or on the way to. Pages that only pass by are not
  /// reported.
  late int _at = widget.at;
  bool _turning = false;

  @override
  void didUpdateWidget(ExercisePages old) {
    super.didUpdateWidget(old);
    if (widget.at == _at || !_pages.hasClients) return;
    _at = widget.at;
    if (widget.hidden || Motion.reduced(context)) {
      _turning = true;
      _pages.jumpToPage(_at);
      _turning = false;
      return;
    }
    _turning = true;
    _pages
        .animateToPage(_at, duration: Motion.slow, curve: Motion.move)
        .whenComplete(() => _turning = false);
  }

  void _changed(int page) {
    if (_turning) return;
    _at = page;
    Haptics.fire(Haptic.select);
    widget.onTurn(page);
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PageView.builder(
    controller: _pages,
    itemCount: widget.exercises.length,
    onPageChanged: _changed,
    itemBuilder: (context, i) {
      final e = widget.exercises[i];
      return Pressable(
        onTap: () => widget.onOpen(e),
        label: 'How to do ${e.name}',
        scale: .98,
        child: CoachedFigure(
          e,
          playing: i == widget.at && !widget.hidden,
          heroTag: 'figure-$i',
        ),
      );
    },
  );
}
