import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../core/widgets/avatar.dart';
import '../../../data/data.dart';

/// Who wrote a note and when: "Nisha, yesterday, 9:50 pm".
String noteFrom(GymState gym, HandoverNote note, String me) {
  final day = Fmt.day(note.at);
  final near = daysBetween(note.at, now()) <= 1;
  final who = note.by == me ? 'You' : gym.person(note.by).firstName;
  return '$who, ${near ? day.toLowerCase() : day} at ${Fmt.time(note.at)}';
}

/// One note, as a strip of the pad. [stamp] goes from 0, the stamp is high
/// above it, to 1, it is stamped.
class NoteStrip extends ConsumerWidget {
  const NoteStrip({
    super.key,
    required this.note,
    required this.stamp,
    this.onTick,
  });

  final HandoverNote note;
  final Animation<double> stamp;
  final VoidCallback? onTick;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    final me = ref.watch(sessionProvider.select((s) => s.personId)) ?? '';
    final from = ref.watch(gymProvider.select((g) => noteFrom(g, note, me)));
    final look = ref.watch(gymProvider.select((g) => g.person(note.by).look));
    return Pressable(
      onTap: onTick,
      scale: .98,
      radius: Corner.card,
      haptic: Haptic.medium,
      label: 'Tick off: ${note.text} $from',
      child: Stack(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 17, 18, 17),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Box(stamp: stamp),
                const H(14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(note.text, style: KType.body.size(17).tint(k.ink)),
                      const V(9),
                      Row(
                        children: [
                          PersonAvatar(look: look, size: 24),
                          const H(8),
                          Expanded(
                            child: Text(
                              from,
                              style: KType.caption.size(14).tint(k.muted),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Positioned.fill(
            child: IgnorePointer(
              child: ExcludeSemantics(child: _Stamp(stamp: stamp)),
            ),
          ),
        ],
      ),
    );
  }
}

/// The empty box of a note that is still to do. Fills at once when ticked.
class _Box extends StatelessWidget {
  const _Box({required this.stamp});

  final Animation<double> stamp;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return AnimatedBuilder(
      animation: stamp,
      builder: (context, _) {
        final on = stamp.value > 0;
        return Container(
          width: 26,
          height: 26,
          decoration: BoxDecoration(
            color: on ? k.accent : null,
            shape: BoxShape.circle,
            border: Border.all(color: on ? k.accent : k.faint, width: 2),
          ),
          child: on ? Icon(Ph.check, size: 14, color: k.onAccent) : null,
        );
      },
    );
  }
}

class _Stamp extends StatelessWidget {
  const _Stamp({required this.stamp});

  final Animation<double> stamp;

  @override
  Widget build(BuildContext context) {
    final ink = context.k.good;
    return AnimatedBuilder(
      animation: stamp,
      builder: (context, child) {
        final v = Curves.easeInQuad.transform(stamp.value.clamp(0, 1));
        return Opacity(
          opacity: (v * 1.6).clamp(0, 1),
          child: Transform.scale(scale: 2.4 - 1.4 * v, child: child),
        );
      },
      child: Align(
        alignment: const Alignment(.82, .1),
        child: Transform.rotate(
          angle: -.16,
          child: Container(
            padding: const EdgeInsets.fromLTRB(12, 3, 12, 5),
            decoration: BoxDecoration(
              color: context.k.surface.withValues(alpha: .86),
              border: Border.all(color: ink, width: 3),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              'Done',
              textScaler: TextScaler.noScaling,
              style: KType.title
                  .size(24)
                  .flex(weight: 850, width: 118)
                  .tint(ink),
            ),
          ),
        ),
      ),
    );
  }
}
