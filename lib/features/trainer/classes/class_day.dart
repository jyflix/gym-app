import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import 'class_row.dart';

/// The classes of one day. Those of colleagues unfold between your own when
/// [club] is on.
class ClassDay extends StatelessWidget {
  const ClassDay({
    super.key,
    required this.title,
    required this.sessions,
    required this.me,
    required this.club,
    this.showsDay = false,
  });

  final String title;

  /// Everything on that day, by time.
  final List<ClassSession> sessions;
  final String me;
  final bool club;

  /// Writes the day on every row, for a list of several days.
  final bool showsDay;

  bool _shown(ClassSession s) => s.trainerId == me || club && !s.isCancelled;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final first = sessions.indexWhere(_shown);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Expanded(
              child: Semantics(
                header: true,
                child: Text(title, style: KType.title.tint(k.ink)),
              ),
            ),
            AnimatedOpacity(
              opacity: first < 0 ? 1 : 0,
              duration: Motion.base,
              child: Text('Free', style: KType.label.tint(k.muted)),
            ),
          ],
        ),
        AnimatedContainer(
          duration: Motion.base,
          height: first < 0 ? 0 : Gap.md,
        ),
        ClipRRect(
          borderRadius: BorderRadius.circular(Corner.card),
          child: ColoredBox(
            color: k.surface,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, s) in sessions.indexed)
                  _Fold(
                    key: ValueKey(s.id),
                    open: _shown(s),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (i > first)
                          Padding(
                            padding: const EdgeInsets.only(left: Gap.lg),
                            child: ColoredBox(
                              color: k.line,
                              child: const SizedBox(height: 1),
                            ),
                          ),
                        ClassRow(
                          session: s,
                          mine: s.trainerId == me,
                          showsDay: showsDay,
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Makes room for its child with a spring, and takes it back. Once folded, the
/// child is gone.
class _Fold extends StatelessWidget {
  const _Fold({super.key, required this.open, required this.child});

  final bool open;
  final Widget child;

  @override
  Widget build(BuildContext context) => SpringBuilder(
    to: open ? 1 : 0,
    mass: Mass.kg15,
    builder: (context, v, child) => IgnorePointer(
      ignoring: !open,
      child: ExcludeSemantics(
        excluding: !open,
        child: ClipRect(
          child: Align(
            alignment: Alignment.topCenter,
            heightFactor: v.clamp(0, 1),
            child: Opacity(
              opacity: (v * 1.6 - .6).clamp(0, 1),
              child: open || v > .02
                  ? child
                  : const SizedBox(width: double.infinity),
            ),
          ),
        ),
      ),
    ),
    child: child,
  );
}
