import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../core/core.dart';

/// Rebuilds a screen when the minute changes. Classes start and end while you
/// look at them.
mixin MinuteClock<T extends StatefulWidget> on State<T> {
  Timer? _clock;

  /// The time the screen shows.
  late DateTime time = now();

  @override
  void initState() {
    super.initState();
    _clock = Timer.periodic(const Duration(seconds: 10), (_) {
      final t = now();
      if (t.minute == time.minute && sameDay(t, time)) return;
      setState(() => time = t);
    });
  }

  @override
  void dispose() {
    _clock?.cancel();
    super.dispose();
  }
}
