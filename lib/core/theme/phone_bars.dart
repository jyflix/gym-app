import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// The phone's own bars over a page: the clock at the top and the home bar at
/// the bottom. They are see-through, so the page runs on to the edges of the
/// screen, and their marks are light where the page is dark.
///
/// The rubber floor is dark in every theme, so a page on it needs to say
/// nothing.
class PhoneBars extends StatelessWidget {
  const PhoneBars({
    super.key,
    this.darkTop = true,
    this.darkBottom = true,
    required this.child,
  });

  final bool darkTop;
  final bool darkBottom;
  final Widget child;

  static SystemUiOverlayStyle style({
    required bool darkTop,
    required bool darkBottom,
  }) {
    const clear = Color(0x00000000);
    return SystemUiOverlayStyle(
      statusBarColor: clear,
      statusBarIconBrightness: darkTop ? Brightness.light : Brightness.dark,
      // iPhones ask the other way round: how bright the bar itself is.
      statusBarBrightness: darkTop ? Brightness.dark : Brightness.light,
      systemStatusBarContrastEnforced: false,
      systemNavigationBarColor: clear,
      systemNavigationBarDividerColor: clear,
      systemNavigationBarIconBrightness: darkBottom
          ? Brightness.light
          : Brightness.dark,
      systemNavigationBarContrastEnforced: false,
    );
  }

  @override
  Widget build(BuildContext context) {
    // Before Android 10 the home bar keeps a dark strip of its own, and the page
    // ends above it.
    final reaches = View.of(context).viewPadding.bottom > 0;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: style(darkTop: darkTop, darkBottom: darkBottom || !reaches),
      child: child,
    );
  }
}
