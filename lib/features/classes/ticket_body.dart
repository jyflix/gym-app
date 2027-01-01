import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';

/// What is printed on the main part of a ticket: a picture, and lines of text
/// beside it. On a small phone or with large text the picture shrinks or goes,
/// so that words stay in one piece.
class TicketBody extends StatelessWidget {
  const TicketBody({
    super.key,
    required this.picture,
    required this.lines,
    this.faded = false,
  });

  /// Drawn [pictureSize] wide.
  final Widget picture;
  final List<Widget> lines;

  /// For something that is not happening.
  final bool faded;

  static const pictureSize = 62.0;
  static const _small = 44.0;
  static const _side = 13.0;
  static const _gap = 12.0;

  /// Width of a long word, such as "Kettlebells", in the title.
  static const _word = 106.0;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final spare =
          box.maxWidth -
          _side * 2 -
          _gap -
          MediaQuery.textScalerOf(context).scale(_word);
      final size = spare >= pictureSize
          ? pictureSize
          : spare >= _small
          ? _small
          : 0.0;
      return Opacity(
        opacity: faded ? .5 : 1,
        child: Padding(
          padding: const EdgeInsets.all(_side),
          child: Row(
            children: [
              if (size > 0) ...[
                SizedBox(
                  width: size,
                  child: FittedBox(
                    child: SizedBox(
                      width: pictureSize,
                      child: Center(heightFactor: 1, child: picture),
                    ),
                  ),
                ),
                const H(_gap),
              ],
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: lines,
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

/// The big line of a ticket.
class TicketTitle extends StatelessWidget {
  const TicketTitle(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Text(text, style: KType.heading.size(18).tint(context.k.ink)),
  );
}
