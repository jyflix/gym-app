import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import 'post_words.dart';

/// The small picture that belongs to a kind of post. Null for plain words and
/// for lifts, which get their own bar.
Widget? postPicture(BuildContext context, PostWords words) {
  final k = context.k;
  return switch (words.post.kind) {
    PostKind.record when words.perSide.isNotEmpty => null,
    PostKind.record => const PlateMark(icon: Ph.trophyFill, size: 50),
    PostKind.workout => switch (words.minutes) {
      null => const PlateMark(icon: Ph.barbellFill, size: 50),
      final m => PlateRing(
        value: math.min(1, m / 60),
        size: 54,
        label: 'Minutes of an hour',
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '$m',
              textScaler: TextScaler.noScaling,
              style: KType.label.size(15).wide(112).tint(k.ink),
            ),
            Text(
              'min',
              textScaler: TextScaler.noScaling,
              style: KType.micro.size(10).tint(k.muted),
            ),
          ],
        ),
      ),
    },
    PostKind.badge => const _Medal(),
    PostKind.milestone => switch (words.count) {
      null => const PlateMark(icon: Ph.flagCheckeredFill, size: 50),
      (final n, _) => PlateDisc(
        plate: k.plate,
        size: 54,
        detail: PlateDetail.simple,
        child: Text(
          '$n',
          textScaler: TextScaler.noScaling,
          style: KType.figure.size(n > 99 ? 15 : 20).tint(k.plate.onFill),
        ),
      ),
    },
    PostKind.joined => const _Wave(),
    PostKind.note => null,
  };
}

/// A medal that swings on its ribbon once.
class _Medal extends StatelessWidget {
  const _Medal();

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return _Swing(
      from: .5,
      pivot: Alignment.topCenter,
      child: Icon(Ph.medalFill, size: 46, color: k.accentInk),
    );
  }
}

/// A hand that says hello.
class _Wave extends StatelessWidget {
  const _Wave();

  @override
  Widget build(BuildContext context) => _Swing(
    from: -.9,
    pivot: Alignment.bottomCenter,
    child: Icon(Ph.handWavingFill, size: 44, color: context.k.accentInk),
  );
}

/// Lets its child swing out once when it comes into view.
class _Swing extends StatelessWidget {
  const _Swing({required this.from, required this.pivot, required this.child});

  /// Angle it starts at.
  final double from;
  final Alignment pivot;
  final Widget child;

  @override
  Widget build(BuildContext context) => SpringBuilder(
    from: 0,
    to: 1,
    mass: Mass.kg25,
    delay: const Duration(milliseconds: 120),
    builder: (context, v, child) => Transform.rotate(
      angle: from * (1 - v) * math.cos(v * math.pi * 2),
      alignment: pivot,
      child: child,
    ),
    child: child,
  );
}
