import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../core/figure/exercise_figure.dart';
import 'rep_player.dart';
import 'rep_track.dart';
import 'still_figure.dart';

/// The athlete on the gym floor, and the controls to look closely.
///
/// Drag over the athlete to move them through the rep, tap to stop them.
class CoachStage extends StatelessWidget {
  const CoachStage(this.player, {super.key});

  final RepPlayer player;

  @override
  Widget build(BuildContext context) {
    final exercise = player.exercise;
    final tall = (MediaQuery.sizeOf(context).height * .31)
        .clamp(184.0, 340.0)
        .roundToDouble();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const V(14),
        LayoutBuilder(
          builder: (context, box) => GestureDetector(
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            onTap: () {
              Haptics.fire(Haptic.select);
              player.toggle();
            },
            onHorizontalDragStart: (_) => player.hold(),
            onHorizontalDragUpdate: (d) =>
                player.moveBy(d.delta.dx / box.maxWidth),
            onHorizontalDragEnd: (_) => player.letGo(),
            onHorizontalDragCancel: player.letGo,
            child: FigureHero(
              exercise,
              phase: player.phase,
              child: ExerciseFigure(
                exercise.motion,
                height: tall,
                showTrack: true,
                phase: player.phase,
                label: 'Animated demonstration of ${exercise.name}',
              ),
            ),
          ),
        ),
        const V(16),
        Padding(
          padding: KScreen.pagePadding(context),
          child: Column(
            children: [
              _Cue(player.cue),
              const V(10),
              Row(
                children: [
                  ValueListenableBuilder(
                    valueListenable: player.playing,
                    builder: (context, playing, _) => KIconButton(
                      playing ? Ph.pauseFill : Ph.playFill,
                      label: playing ? 'Stop the athlete' : 'Play',
                      size: 48,
                      color: context.k.onFloor,
                      background: context.k.floorRaised,
                      onPressed: player.toggle,
                    ),
                  ),
                  const H(Gap.lg),
                  Expanded(child: RepTrack(player)),
                  const H(Gap.lg),
                  _Speed(player),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// What the coach says at this moment.
class _Cue extends StatelessWidget {
  const _Cue(this.cue);

  final ValueNotifier<String> cue;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: cue,
    builder: (context, text, _) => AnimatedSwitcher(
      duration: Motion.base,
      reverseDuration: const Duration(milliseconds: 80),
      switchInCurve: Motion.enter,
      transitionBuilder: (child, a) => FadeTransition(
        opacity: a,
        child: SlideTransition(
          position: Tween(
            begin: const Offset(0, .45),
            end: Offset.zero,
          ).animate(a),
          child: child,
        ),
      ),
      child: FittedBox(
        key: ValueKey(text),
        fit: BoxFit.scaleDown,
        child: Text(text, style: KType.title.size(19).tint(context.k.onFloor)),
      ),
    ),
  );
}

/// Normal speed or half.
class _Speed extends StatelessWidget {
  const _Speed(this.player);

  final RepPlayer player;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return ValueListenableBuilder(
      valueListenable: player.slow,
      builder: (context, slow, _) => Pressable(
        onTap: player.toggleSpeed,
        label: slow ? 'Half speed. Play normally' : 'Play at half speed',
        haptic: Haptic.select,
        scale: .88,
        radius: 24,
        child: AnimatedContainer(
          duration: Motion.base,
          width: 48,
          height: 48,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: slow ? k.onFloor : k.floorRaised,
          ),
          child: Text(
            slow ? '0.5×' : '1×',
            textScaler: TextScaler.noScaling,
            style: KType.label.size(14.5).tint(slow ? k.floor : k.onFloor),
          ),
        ),
      ),
    );
  }
}
