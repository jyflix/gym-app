import 'package:flutter/widgets.dart';

/// Tells the screens inside a tab that its button was tapped again. `KScreen`
/// answers by scrolling to the top.
class TabPing extends InheritedWidget {
  const TabPing({super.key, required this.ping, required super.child});

  final ValueNotifier<int> ping;

  static ValueNotifier<int>? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<TabPing>()?.ping;

  @override
  bool updateShouldNotify(TabPing old) => old.ping != ping;
}
