import 'package:flutter/widgets.dart';

/// One line of big type that shrinks when it is too wide. The line keeps its
/// [height], so nothing below it moves when the number gets longer.
class FitLine extends StatelessWidget {
  const FitLine({
    super.key,
    required this.height,
    required this.child,
    this.alignment = Alignment.center,
  });

  /// At a text size of 100%.
  final double height;
  final Alignment alignment;
  final Widget child;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: MediaQuery.textScalerOf(context).scale(height).ceilToDouble(),
    child: FittedBox(fit: BoxFit.scaleDown, alignment: alignment, child: child),
  );
}
