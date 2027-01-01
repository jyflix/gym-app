import 'dart:async';

import 'package:flutter/widgets.dart';

import '../core/format.dart';

/// Builds a screen again when the minute changes. Classes start and end, coaches
/// come and go and hours begin while you look at them.
mixin MinuteClock<T extends StatefulWidget> on State<T> {
  late final Timer _clock;

  /// The time the screen shows.
  late DateTime time;

  @override
  void initState() {
    super.initState();
    time = now();
    _clock = Timer.periodic(const Duration(seconds: 10), (_) {
      final t = now();
      if (t.minute == time.minute && t.hour == time.hour && sameDay(t, time)) {
        return;
      }
      time = t;
      onMinute();
    });
  }

  /// It is a minute later.
  void onMinute() => setState(() {});

  @override
  void dispose() {
    _clock.cancel();
    super.dispose();
  }
}
