import 'package:flutter/widgets.dart';

/// Spacing on a 4 px grid.
abstract final class Gap {
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 24.0;
  static const xxl = 32.0;

  /// Side gutter for every screen.
  static const page = 20.0;
}

/// Corner radii. Surfaces get rounder as they get bigger.
abstract final class Corner {
  static const tag = 7.0;
  static const control = 14.0;
  static const card = 20.0;
  static const sheet = 30.0;
}

/// Vertical space.
class V extends SizedBox {
  const V(double height, {super.key}) : super(height: height);
}

/// Horizontal space.
class H extends SizedBox {
  const H(double width, {super.key}) : super(width: width);
}
