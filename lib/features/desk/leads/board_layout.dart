import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Where the columns of a board are, for a screen of a given width.
class BoardGeometry {
  BoardGeometry({
    required this.width,
    required this.gutter,
    required this.columns,
  }) : inView = width >= 700 ? columns : 1,
       column = width >= 700
           ? (width - gutter * 2 - gap * (columns - 1)) / columns
           : width - gutter - gap - _peek;

  final double width;
  final double gutter;
  final int columns;

  /// How many columns fit next to each other. One on a phone.
  final int inView;

  /// Width of one column.
  final double column;

  static const gap = 12.0;

  /// How much of the next column shows at the edge.
  static const _peek = 30.0;

  /// Distance from one column to the next.
  double get stride => column + gap;

  /// The last column the board can be moved to.
  double get last => (columns - inView).toDouble();

  /// Left edge of a column while the board stands at [page].
  double leftOf(int column, double page) => gutter + (column - page) * stride;

  /// The column under a point, or the nearest one.
  int columnAt(double x, double page) =>
      ((x - gutter + gap / 2) / stride + page).floor();
}

/// Lays columns side by side and moves them along as [page] changes. It is as
/// tall as the columns in view.
class BoardLayout extends MultiChildRenderObjectWidget {
  const BoardLayout({
    super.key,
    required this.page,
    required this.geometry,
    required this.minHeight,
    required super.children,
  });

  final Animation<double> page;
  final BoardGeometry geometry;
  final double minHeight;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      RenderBoard(page, geometry, minHeight);

  @override
  void updateRenderObject(BuildContext context, RenderBoard renderObject) {
    renderObject
      ..page = page
      ..geometry = geometry
      ..minHeight = minHeight;
  }
}

class _BoardData extends ContainerBoxParentData<RenderBox> {}

class RenderBoard extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _BoardData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _BoardData> {
  RenderBoard(this._page, this._geometry, this._minHeight);

  Animation<double> _page;
  set page(Animation<double> value) {
    if (value == _page) return;
    if (attached) {
      _page.removeListener(markNeedsLayout);
      value.addListener(markNeedsLayout);
    }
    _page = value;
    markNeedsLayout();
  }

  BoardGeometry _geometry;
  set geometry(BoardGeometry value) {
    if (value.width == _geometry.width &&
        value.gutter == _geometry.gutter &&
        value.columns == _geometry.columns) {
      return;
    }
    _geometry = value;
    markNeedsLayout();
  }

  double _minHeight;
  set minHeight(double value) {
    if (value == _minHeight) return;
    _minHeight = value;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _BoardData) child.parentData = _BoardData();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _page.addListener(markNeedsLayout);
  }

  @override
  void detach() {
    _page.removeListener(markNeedsLayout);
    super.detach();
  }

  @override
  void performLayout() {
    final page = _page.value;
    final inner = BoxConstraints.tightFor(width: _geometry.column);
    final heights = <double>[];
    var child = firstChild;
    while (child != null) {
      child.layout(inner, parentUsesSize: true);
      final data = child.parentData! as _BoardData;
      data.offset = Offset(_geometry.leftOf(heights.length, page), 0);
      heights.add(child.size.height);
      child = data.nextSibling;
    }

    /// The tallest column in view at a stop, with the one that peeks in.
    double tallest(int stop) {
      var most = _minHeight;
      for (var i = stop; i <= stop + _geometry.inView; i++) {
        if (i >= 0 && i < heights.length) most = math.max(most, heights[i]);
      }
      return most;
    }

    final low = page.floor();
    final part = page - low;
    final height = tallest(low) * (1 - part) + tallest(low + 1) * part;
    size = constraints.constrain(Size(constraints.maxWidth, height));
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);
}
