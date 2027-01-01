import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import 'countdown.dart';
import 'floor_button.dart';

/// What is written on the plate: the time left, "Go", or a new best.
class PlateFace extends StatelessWidget {
  const PlateFace({
    super.key,
    required this.rest,
    required this.best,
    required this.go,
  });

  final Countdown rest;
  final String? best;
  final bool go;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return LayoutBuilder(
      builder: (context, box) {
        final d = box.maxHeight;
        final big = KType.hero.size(d * .3).tint(k.onAccent);
        final Widget text = best != null
            ? Semantics(
                key: const ValueKey('best'),
                liveRegion: true,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    FlexText('New best', style: big.size(d * .14)),
                    V(d * .015),
                    Text(
                      best!,
                      style: KType.heading.size(d * .072).tint(k.onAccent),
                    ),
                  ],
                ),
              )
            : go
            ? Semantics(
                key: const ValueKey('go'),
                liveRegion: true,
                child: FlexText('Go', style: big),
              )
            : ValueListenableBuilder(
                key: const ValueKey('rest'),
                valueListenable: rest.seconds,
                builder: (context, s, _) => RollingNumber(
                  s,
                  format: (v) => v < 60
                      ? '$v'
                      : Fmt.clockTime(Duration(seconds: v.round())),
                  style: big,
                  mass: Mass.kg5,
                  rollIn: false,
                  semanticLabel: '$s seconds of rest left',
                ),
              );
        return MediaQuery.withNoTextScaling(
          child: Align(
            alignment: const Alignment(0, -.5),
            child: SizedBox(
              width: d * .78,
              height: d * .34,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: AnimatedSwitcher(duration: Motion.base, child: text),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Takes the button's place during a break: a bit more, or enough.
class RestActions extends StatelessWidget {
  const RestActions({
    super.key,
    required this.morph,
    required this.resting,
    required this.onMore,
    required this.onSkip,
    this.onStart,
  });

  final Animation<double> morph;
  final bool resting;
  final VoidCallback onMore;
  final VoidCallback onSkip;

  /// Starts a break by hand, when it doesn't start by itself.
  final VoidCallback? onStart;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => AnimatedBuilder(
      animation: morph,
      builder: (context, child) {
        final v = ((morph.value - .35) * 1.8).clamp(0.0, 1.0);
        if (v == 0 || !resting) {
          return onStart == null
              ? const SizedBox.shrink()
              : Align(
                  alignment: Alignment.centerLeft,
                  child: FloorButton(
                    'Rest',
                    icon: Ph.timer,
                    showLabel: false,
                    height: box.maxHeight,
                    onTap: onStart!,
                  ),
                );
        }
        return Opacity(
          opacity: v,
          child: Transform.translate(
            offset: Offset(0, 26 * (1 - v)),
            child: child,
          ),
        );
      },
      child: Row(
        spacing: 10,
        children: [
          Expanded(
            child: FloorButton('+15 s', height: box.maxHeight, onTap: onMore),
          ),
          Expanded(
            child: FloorButton(
              'Skip rest',
              height: box.maxHeight,
              onTap: onSkip,
            ),
          ),
        ],
      ),
    ),
  );
}
