import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Lays its children out in one row if they fit, and otherwise in columns that
/// line up. Uses as many columns as there is room for. In a single column every
/// child gets the full width, like the rows of a table.
class LegendLayout extends MultiChildRenderObjectWidget {
  const LegendLayout({
    super.key,
    required super.children,
    this.gap = 16,
    this.lineGap = 8,
  });

  /// Least space between two columns.
  final double gap;
  final double lineGap;

  @override
  RenderLegendLayout createRenderObject(BuildContext context) =>
      RenderLegendLayout(gap, lineGap);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderLegendLayout renderObject,
  ) => renderObject
    ..gap = gap
    ..lineGap = lineGap;
}

class _LegendParentData extends ContainerBoxParentData<RenderBox> {}

/// The render object of a [LegendLayout].
class RenderLegendLayout extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _LegendParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _LegendParentData> {
  RenderLegendLayout(this._gap, this._lineGap);

  double _gap;
  set gap(double v) {
    if (v == _gap) return;
    _gap = v;
    markNeedsLayout();
  }

  double _lineGap;
  set lineGap(double v) {
    if (v == _lineGap) return;
    _lineGap = v;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _LegendParentData) {
      child.parentData = _LegendParentData();
    }
  }

  /// The width of every column, for the most columns that fit in [room].
  List<double> _columns(double room) {
    final widths = [
      for (final child in getChildrenAsList())
        child.getMaxIntrinsicWidth(double.infinity),
    ];
    final n = widths.length;
    for (var count = n; count > 1; count--) {
      // Three and one looks like a mistake. Two and two does not.
      if (count > 2 && count < n && n % count == 1) continue;
      final columns = List.filled(count, 0.0);
      for (final (i, w) in widths.indexed) {
        columns[i % count] = math.max(columns[i % count], w);
      }
      final total = columns.fold(_gap * (count - 1), (sum, w) => sum + w);
      if (total <= room) return columns;
    }
    return [room.isFinite ? room : widths.fold(0, math.max)];
  }

  Size _arrange(
    BoxConstraints constraints,
    Size Function(RenderBox child, BoxConstraints limits) measure, {
    bool place = false,
  }) {
    final columns = _columns(constraints.maxWidth);
    final table = columns.length == 1 && childCount > 1;
    var x = 0.0;
    var y = 0.0;
    var line = 0.0;
    var widest = 0.0;
    for (final (i, child) in getChildrenAsList().indexed) {
      final column = i % columns.length;
      if (i > 0 && column == 0) {
        x = 0;
        y += line + _lineGap;
        line = 0;
      }
      final size = measure(
        child,
        BoxConstraints(
          minWidth: table ? columns.single : 0,
          maxWidth: columns[column],
        ),
      );
      if (place) {
        (child.parentData! as _LegendParentData).offset = Offset(x, y);
      }
      line = math.max(line, size.height);
      widest = math.max(widest, x + size.width);
      x += columns[column] + _gap;
    }
    return constraints.constrain(Size(widest, y + line));
  }

  @override
  void performLayout() {
    size = _arrange(constraints, (child, limits) {
      child.layout(limits, parentUsesSize: true);
      return child.size;
    }, place: true);
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      _arrange(constraints, (child, limits) => child.getDryLayout(limits));

  @override
  double computeMinIntrinsicWidth(double height) => getChildrenAsList().fold(
    0,
    (w, child) => math.max(w, child.getMinIntrinsicWidth(double.infinity)),
  );

  @override
  double computeMaxIntrinsicWidth(double height) => getChildrenAsList().fold(
    _gap * math.max(0, childCount - 1),
    (w, child) => w + child.getMaxIntrinsicWidth(double.infinity),
  );

  @override
  double computeMinIntrinsicHeight(double width) =>
      getDryLayout(BoxConstraints(maxWidth: width)).height;

  @override
  double computeMaxIntrinsicHeight(double width) =>
      computeMinIntrinsicHeight(width);

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}

/// Tells a [LegendLayout] how wide this child may get, so that the columns
/// don't move when it changes.
class LegendRoom extends SingleChildRenderObjectWidget {
  const LegendRoom({super.key, required this.width, required super.child});

  final double width;

  @override
  RenderLegendRoom createRenderObject(BuildContext context) =>
      RenderLegendRoom(width);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderLegendRoom renderObject,
  ) => renderObject.room = width;
}

/// The render object of a [LegendRoom].
class RenderLegendRoom extends RenderProxyBox {
  RenderLegendRoom(this._room);

  double _room;
  set room(double v) {
    if (v == _room) return;
    _room = v;
    markNeedsLayout();
  }

  @override
  double computeMaxIntrinsicWidth(double height) =>
      math.max(_room, super.computeMaxIntrinsicWidth(height));
}
