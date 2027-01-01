import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../core/figure/body_map.dart';
import '../../../data/data.dart';
import 'exercise_facts.dart';

/// What goes wrong, each with its fix.
class MistakesCard extends StatelessWidget {
  const MistakesCard(this.mistakes, {super.key});

  /// "What happens: what to do about it."
  final List<String> mistakes;

  @override
  Widget build(BuildContext context) => Section(
    title: 'Watch out for',
    child: KGroup(
      indent: 70,
      children: [
        for (final text in mistakes)
          if (_split(text) case (final wrong, final fix))
            KRow(
              title: wrong,
              subtitle: fix,
              subtitleLines: 4,
              leading: const IconWell(Ph.x, tone: Tone.bad),
            ),
      ],
    ),
  );

  static (String, String) _split(String text) {
    final at = text.indexOf(': ');
    if (at < 0) return (text, '');
    final fix = text.substring(at + 2);
    return (text.substring(0, at), fix[0].toUpperCase() + fix.substring(1));
  }
}

/// The muscles that do the work, and the ones that help.
class MusclesCard extends StatelessWidget {
  const MusclesCard(this.exercise, {super.key, required this.canBrowse});

  final Exercise exercise;

  /// Whether a tap on a muscle can open the library.
  final bool canBrowse;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    void browse(Muscle m) => context.push('/member/library?muscle=${m.name}');
    final helpers = exercise.secondary;
    return Section(
      title: 'Muscles',
      action: canBrowse
          ? 'More for ${exercise.primary.first.label.toLowerCase()}'
          : null,
      onAction: () => browse(exercise.primary.first),
      child: KCard(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: BodyMapPair(
                height: 216,
                heat: {
                  for (final m in helpers) m: .45,
                  for (final m in exercise.primary) m: 1,
                },
                onTap: canBrowse ? browse : null,
              ),
            ),
            const V(Gap.lg),
            Text(
              exercise.mainMuscles,
              textAlign: TextAlign.center,
              style: KType.strong.tint(k.ink),
            ),
            if (helpers.isNotEmpty) ...[
              const V(2),
              Text(
                'With help from ${listed(helpers.map((m) => m.label)).toLowerCase()}',
                textAlign: TextAlign.center,
                style: KType.caption.tint(k.muted),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
