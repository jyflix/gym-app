import 'package:flutter/widgets.dart';

import '../motion/rolling_number.dart';
import '../motion/springs.dart';

/// A line of text whose numbers roll to their new values, such as "9 of 12 in
/// use". The words between them are laid out whole.
class RollingText extends StatelessWidget {
  const RollingText(this.text, {super.key, required this.style});

  final String text;
  final TextStyle style;

  /// Numbers, with their commas and points, and everything between them.
  static final _parts = RegExp(r'\d(?:[\d,.]*\d)?|\D+');

  Widget _part(String part) => part.startsWith(RegExp(r'\d'))
      ? RollingNumber(
          // Only tells which way to roll. What it says is up to the text.
          double.tryParse(part.replaceAll(',', '')) ?? 0,
          format: (_) => part,
          style: style,
          mass: Mass.kg5,
          rollIn: false,
        )
      : Text(part, style: style, maxLines: 1, softWrap: false);

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      // Wheels have no baseline. An unseen digit gives the line its own, so that
      // it lines up with other text even when there are only numbers in it.
      SizedBox(
        width: 0,
        child: Opacity(
          opacity: 0,
          child: Text('0', style: style, softWrap: false),
        ),
      ),
      for (final part in _parts.allMatches(text)) _part(part[0]!),
    ],
  );
}
