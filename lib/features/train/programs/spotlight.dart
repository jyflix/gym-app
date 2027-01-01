import 'package:flutter/widgets.dart';

/// Follows the eye down a page of moving cards: only the card nearest to the
/// middle of the screen is [SpotlightState.on].
class Spotlight extends StatefulWidget {
  const Spotlight({super.key, required this.child});

  final Widget child;

  static SpotlightState? maybeOf(BuildContext context) =>
      context.findAncestorStateOfType<SpotlightState>();

  @override
  State<Spotlight> createState() => SpotlightState();
}

class SpotlightState extends State<Spotlight> {
  /// The card that may move now.
  final ValueNotifier<Object?> on = ValueNotifier(null);

  final Map<Object, BuildContext> _cards = {};
  bool _looking = false;

  void enter(Object card, BuildContext context) {
    _cards[card] = context;
    look();
  }

  void leave(Object card) {
    _cards.remove(card);
    look();
  }

  /// Checks again after this frame.
  void look() {
    if (_looking) return;
    _looking = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _looking = false;
      if (mounted) _choose();
    });
  }

  void _choose() {
    final screen = context.findRenderObject();
    if (screen is! RenderBox || !screen.hasSize) return;
    // A little above the middle, where people read.
    final middle = screen.size.height * .46;
    Object? nearest;
    var near = double.infinity;
    for (final MapEntry(key: card, value: context) in _cards.entries) {
      final box = context.findRenderObject();
      if (box is! RenderBox || !box.hasSize || !box.attached) continue;
      // Folded away.
      if (box.size.height < 40) continue;
      final top = box.localToGlobal(Offset.zero, ancestor: screen).dy;
      final away = (top + box.size.height / 2 - middle).abs();
      if (top > screen.size.height || top + box.size.height < 0) continue;
      if (away >= near) continue;
      near = away;
      nearest = card;
    }
    on.value = nearest;
  }

  @override
  void dispose() {
    on.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => NotificationListener<Notification>(
    onNotification: (n) {
      if (n is ScrollUpdateNotification || n is ScrollMetricsNotification) {
        look();
      }
      return false;
    },
    child: widget.child,
  );
}
