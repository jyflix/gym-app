import 'package:flutter/widgets.dart';

import '../../../core/core.dart';
import '../../../core/figure/clips.dart';
import '../../../core/figure/rig.dart';
import '../../../data/data.dart';
import 'step_moments.dart';
import 'still_figure.dart';

/// Plays one exercise over and over, until a finger takes over.
///
/// The athlete, the bar below them and the written steps all follow [phase], so
/// they always show the same moment.
class RepPlayer {
  RepPlayer(TickerProvider vsync, this.exercise)
    : clip = clipOf(exercise),
      moments = StepMoments.of(exercise),
      _clock = AnimationController.unbounded(
        vsync: vsync,
        value: tellingMoment(exercise.motion),
      ) {
    _look();
    _clock.addListener(_look);
  }

  final Exercise exercise;
  final MotionClip clip;

  /// Null when the written steps are not parts of the movement.
  final StepMoments? moments;

  final AnimationController _clock;

  /// Where the movement is, 0 to 1.
  late final Animation<double> phase = _clock.drive(const Loop());

  /// What was asked for. A finger holds the athlete without changing this.
  final playing = ValueNotifier(false);
  final slow = ValueNotifier(false);

  /// What the coach says right now.
  final cue = ValueNotifier('');

  /// The written step that is being done, or -1.
  final step = ValueNotifier(-1);

  /// Where a new cue begins, in order.
  late final List<double> parts = () {
    const steps = 240;
    final out = [0.0];
    var last = clip.at(0).$3;
    for (var i = 1; i < steps; i++) {
      final cue = clip.at(i / steps).$3;
      if (cue != last) out.add(i / steps);
      last = cue;
    }
    return out;
  }();

  bool _held = false;
  bool _away = false;

  /// The step someone asked to see, until the athlete moves on.
  int? _asked;

  String cueAt(double at) => clip.at(at).$3 ?? '';

  void _look() {
    final at = phase.value;
    final now = cueAt(at);
    // Under a finger every new part clicks, like the notches of a dial.
    if (_held && now != cue.value) Haptics.fire(Haptic.select);
    cue.value = now;
    // Both halves of a stride are the same step, left and right.
    final inStep = clip.stride ? at * 2 % 1 : at;
    step.value = _asked ?? moments?.stepAt(inStep) ?? -1;
  }

  void _sync() {
    if (!playing.value || _held || _away) return _clock.stop();
    _asked = null;
    _clock
      ..value = phase.value
      ..repeat(
        min: 0,
        max: 1,
        period: Duration(
          milliseconds: (clip.seconds * (slow.value ? 2000 : 1000)).round(),
        ),
      );
  }

  void play() {
    playing.value = true;
    _sync();
  }

  void pause() {
    playing.value = false;
    _sync();
  }

  void toggle() => playing.value ? pause() : play();

  void toggleSpeed() {
    slow.value = !slow.value;
    _sync();
  }

  /// A finger holds the athlete.
  void hold() {
    _held = true;
    _asked = null;
    _sync();
  }

  void letGo() {
    _held = false;
    _sync();
  }

  void moveBy(double share) => _clock.value = phase.value + share;
  void moveTo(double at) => _clock.value = at.clamp(0, .999);

  /// Stops at the moment that shows step [i].
  void showStep(int i, {required bool still}) {
    final moment = moments?.momentOf(i);
    if (moment == null) return;
    playing.value = false;
    _asked = i;
    final from = phase.value;
    final to = clip.stride
        ? from + loopDistance(from * 2 % 1, moment) / 2
        : from + loopDistance(from, moment);
    _clock.value = from;
    if (still) {
      _clock.value = to;
    } else {
      _clock.animateTo(to, duration: Motion.slow, curve: Motion.move);
    }
  }

  /// Rests while the athlete is out of sight.
  set away(bool value) {
    if (value == _away) return;
    _away = value;
    _sync();
  }

  void dispose() {
    _clock.dispose();
    playing.dispose();
    slow.dispose();
    cue.dispose();
    step.dispose();
  }
}
