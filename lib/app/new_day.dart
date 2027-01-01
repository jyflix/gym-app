import 'dart:async';

import 'package:flutter/widgets.dart';

import '../core/format.dart';

/// Builds a screen about today again when it is another day: at midnight, and
/// when someone comes back to the app, because timers sleep with the phone.
mixin NewDay<T extends StatefulWidget> on State<T> {
  late Timer _midnight;
  late final AppLifecycleListener _life;

  @override
  void initState() {
    super.initState();
    _wait();
    _life = AppLifecycleListener(onShow: _newDay);
  }

  void _wait() {
    final t = now();
    final next = DateTime(t.year, t.month, t.day + 1);
    _midnight = Timer(next.difference(t), _newDay);
  }

  void _newDay() {
    _midnight.cancel();
    _wait();
    setState(() {});
  }

  @override
  void dispose() {
    _midnight.cancel();
    _life.dispose();
    super.dispose();
  }
}
