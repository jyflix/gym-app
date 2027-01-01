import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';

/// Keeps the field you are typing in clear of the top bar and of the button at
/// the bottom while the keyboard takes its part of the screen.
class InSight extends StatefulWidget {
  const InSight({super.key, required this.button, required this.child});

  /// Whether the button is there. It may show up while you type.
  final bool button;
  final Widget child;

  @override
  State<InSight> createState() => _InSightState();
}

class _InSightState extends State<InSight> with WidgetsBindingObserver {
  Timer? _still;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    FocusManager.instance.addListener(_look);
  }

  @override
  void didUpdateWidget(InSight old) {
    super.didUpdateWidget(old);
    if (old.button != widget.button) _look();
  }

  @override
  void dispose() {
    _still?.cancel();
    FocusManager.instance.removeListener(_look);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeMetrics() => _look();

  /// Waits until everything has stopped moving.
  void _look() {
    _still?.cancel();
    _still = Timer(const Duration(milliseconds: 120), () {
      if (!mounted || View.of(context).viewInsets.bottom == 0) return;
      final field = FocusManager.instance.primaryFocus?.context;
      if (field == null || !field.mounted) return;
      if (field.findAncestorStateOfType<_InSightState>() != this) return;
      Scrollable.ensureVisible(
        field,
        alignment: .5,
        duration: Motion.reduced(context) ? Duration.zero : Motion.base,
        curve: Motion.move,
      );
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
