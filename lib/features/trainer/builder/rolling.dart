import 'package:flutter/widgets.dart';

import '../../../core/core.dart';

/// Something round that rolls along a rail to its place, and turns exactly as
/// far as it travels. Use it as a child of a [Stack].
class Rolling extends StatelessWidget {
  const Rolling({
    super.key,
    required this.to,
    required this.size,
    required this.child,
    this.from,
    this.bottom = 0,
    this.delay = Duration.zero,
    this.mass = Mass.kg15,
  });

  /// Left edge of its place, and of where it comes from the first time.
  final double to;
  final double? from;
  final double size;

  /// Where the rail is.
  final double bottom;
  final Duration delay;
  final Mass mass;
  final Widget child;

  @override
  Widget build(BuildContext context) => SpringBuilder(
    from: from,
    to: to,
    mass: mass,
    delay: delay,
    builder: (context, x, child) => Positioned(
      left: x,
      bottom: bottom,
      width: size,
      height: size,
      child: Transform.rotate(angle: (x - to) / (size / 2), child: child),
    ),
    child: child,
  );
}
