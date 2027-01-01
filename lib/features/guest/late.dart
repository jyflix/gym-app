import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../core/core.dart';

/// Passes [value] on, but waits a moment when it changed while another screen
/// was on top. That screen leaves first, so nobody misses what happens here.
class Late<T> extends StatefulWidget {
  const Late({super.key, required this.value, required this.builder});

  final T value;
  final Widget Function(BuildContext context, T value) builder;

  @override
  State<Late<T>> createState() => _LateState<T>();
}

class _LateState<T> extends State<Late<T>> {
  static const _leaving = Duration(milliseconds: 380);

  late T _shown = widget.value;
  Timer? _wait;

  /// Counts down from the moment this screen came back into view.
  Timer? _arriving;
  bool _visible = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final visible = TickerMode.valuesOf(context).enabled;
    if (visible && !_visible) {
      _arriving?.cancel();
      _arriving = Timer(_leaving, () => _arriving = null);
    }
    _visible = visible;
  }

  @override
  void didUpdateWidget(Late<T> old) {
    super.didUpdateWidget(old);
    if (widget.value == old.value) return;
    _wait?.cancel();
    final covered = !_visible || _arriving != null;
    if (!covered || Motion.reduced(context)) {
      _shown = widget.value;
    } else {
      _wait = Timer(_leaving, () => setState(() => _shown = widget.value));
    }
  }

  @override
  void dispose() {
    _wait?.cancel();
    _arriving?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _shown);
}
