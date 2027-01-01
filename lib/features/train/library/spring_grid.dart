import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../../../core/core.dart';

/// One item of a [SpringGrid].
class GridItem {
  const GridItem(
    this.id,
    this.child, {
    required this.heightAt,
    this.wide = false,
  });

  /// Items with the same id are the same thing before and after a change.
  final String id;
  final Widget child;

  /// How tall it wants to be at a width. Neighbours in a row get the same.
  final double Function(double width) heightAt;

  /// Takes a whole row, like a heading.
  final bool wide;
}

/// A lazy grid that never jumps. When [items] change, the ones that stay travel
/// to their new place, the others fade.
///
/// Only what is on screen is built, like in any other sliver. Keep the widgets
/// of items that did not change, so that moving them costs nothing.
class SpringGrid extends StatefulWidget {
  const SpringGrid({
    super.key,
    required this.items,
    this.cellWidth = 150,
    this.leastWidth = 0,
    this.gap = 10,
  });

  final List<GridItem> items;

  /// Room a column should have. There are two to four of them.
  final double cellWidth;

  /// Room a column must have, or there is only one.
  final double leastWidth;
  final double gap;

  @override
  State<SpringGrid> createState() => _SpringGridState();
}

class _SpringGridState extends State<SpringGrid> {
  double _width = 0;
  double _height = 0;
  Map<String, Rect> _places = const {};

  /// What is built, by id. Items on their way out come first, so that the rest
  /// passes over them.
  Map<String, _Tile> _tiles = const {};
  Widget? _sliver;

  /// Something other than the scroll position has changed.
  bool _changed = true;
  bool _first = true;
  Timer? _clean;

  @override
  void didUpdateWidget(SpringGrid old) {
    super.didUpdateWidget(old);
    _changed = true;
  }

  @override
  void dispose() {
    _clean?.cancel();
    super.dispose();
  }

  void _arrange() {
    final gap = widget.gap;
    var columns = ((_width + gap) ~/ (widget.cellWidth + gap)).clamp(2, 4);
    var cell = (_width - gap * (columns - 1)) / columns;
    if (cell < widget.leastWidth) (columns, cell) = (1, _width);
    final places = <String, Rect>{};
    final row = <GridItem>[];
    var y = 0.0;
    void endRow() {
      if (row.isEmpty) return;
      final wide = row.first.wide ? _width : cell;
      final height = [for (final i in row) i.heightAt(wide)].reduce(math.max);
      for (final (column, item) in row.indexed) {
        places[item.id] = Rect.fromLTWH(column * (cell + gap), y, wide, height);
      }
      y += height + gap;
      row.clear();
    }

    for (final item in widget.items) {
      if (item.wide || row.length == columns) endRow();
      row.add(item);
      if (item.wide) endRow();
    }
    endRow();
    _places = places;
    _height = math.max(0, y - gap);
  }

  Widget _build(BuildContext context, SliverConstraints box) {
    if (_width != box.crossAxisExtent) {
      _width = box.crossAxisExtent;
      _changed = true;
    }
    if (_changed) _arrange();

    final top = box.scrollOffset + box.cacheOrigin;
    final bottom = top + box.remainingCacheExtent;
    final seen = {
      for (final item in widget.items)
        if (_places[item.id] case final place?)
          if (place.bottom >= top && place.top <= bottom) item.id: item,
    };
    final there = {
      for (final MapEntry(key: id, value: tile) in _tiles.entries)
        if (!tile.leaving) id,
    };
    if (_sliver != null && !_changed && setEquals(there, {...seen.keys})) {
      return _sliver!;
    }

    final leaving = <String, _Tile>{
      for (final MapEntry(key: id, value: tile) in _tiles.entries)
        if (!seen.containsKey(id) && (_changed || tile.leaving))
          id: tile.leaving ? tile : tile.leave(),
    };
    var arrived = 0;
    final staying = {
      for (final MapEntry(key: id, value: item) in seen.entries)
        id: switch (_tiles[id]) {
          final tile? when tile.shows(item.child, _places[id]!) => tile,
          final tile => _Tile(
            key: ValueKey(id),
            place: _places[id]!,
            // Scrolling only uncovers what was there all along.
            entersAfter: tile != null
                ? tile.entersAfter
                : _changed
                ? Duration(milliseconds: (_first ? 180 : 90) + 40 * arrived++)
                : null,
            child: item.child,
          ),
        },
    };
    _tiles = {...leaving, ...staying};
    _changed = false;
    _first = false;
    if (leaving.isNotEmpty) {
      _clean?.cancel();
      _clean = Timer(const Duration(milliseconds: 260), () {
        setState(() {
          _tiles = {
            for (final MapEntry(key: id, value: tile) in _tiles.entries)
              if (!tile.leaving) id: tile,
          };
          _sliver = null;
        });
      });
    }
    return _sliver = SliverToBoxAdapter(
      // The page gets shorter with the same weight, so it never snaps back.
      child: SpringBuilder(
        to: _height,
        mass: Mass.kg15,
        builder: (context, height, child) =>
            SizedBox(height: math.max(0, height), child: child),
        // A layer of its own: scrolling moves it without painting it again.
        child: RepaintBoundary(
          child: Stack(
            clipBehavior: Clip.none,
            children: _tiles.values.toList(),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => SliverLayoutBuilder(builder: _build);
}

class _Tile extends StatelessWidget {
  const _Tile({
    super.key,
    required this.place,
    required this.entersAfter,
    required this.child,
    this.leaving = false,
  });

  final Rect place;

  /// Fades in after this long. Null when it is simply there.
  final Duration? entersAfter;
  final Widget child;
  final bool leaving;

  bool shows(Widget child, Rect place) =>
      !leaving && identical(this.child, child) && this.place == place;

  _Tile leave() => _Tile(
    key: key,
    place: place,
    entersAfter: entersAfter,
    leaving: true,
    child: child,
  );

  @override
  Widget build(BuildContext context) => Positioned(
    left: 0,
    top: 0,
    width: place.width,
    height: place.height,
    child: SpringBuilder(
      to: place.left,
      mass: Mass.kg15,
      builder: (context, x, child) => SpringBuilder(
        to: place.top,
        mass: Mass.kg15,
        builder: (context, y, child) =>
            Transform.translate(offset: Offset(x, y), child: child),
        child: child,
      ),
      child: IgnorePointer(
        ignoring: leaving,
        child: ExcludeSemantics(
          excluding: leaving,
          child: SpringBuilder(
            from: entersAfter == null ? null : 0,
            to: leaving ? 0 : 1,
            mass: leaving ? Mass.kg1 : Mass.kg5,
            delay: entersAfter ?? Duration.zero,
            builder: (context, v, child) => Opacity(
              opacity: v.clamp(0, 1),
              child: Transform.scale(scale: .9 + .1 * v, child: child),
            ),
            child: RepaintBoundary(child: child),
          ),
        ),
      ),
    ),
  );
}
