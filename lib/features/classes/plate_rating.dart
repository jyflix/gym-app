import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/actions.dart';
import '../../core/core.dart';
import '../../core/widgets/avatar.dart';
import '../../data/data.dart';

/// What one to five plates mean.
String ratingWord(int stars) => switch (stars) {
  1 => 'Not for me',
  2 => 'Could be better',
  3 => 'It was fine',
  4 => 'Really good',
  5 => 'Loved it',
  _ => 'Tap a plate',
};

/// Five plates to rate with. Tap one or slide across: they roll in from the
/// left until as many are loaded as you mean.
class PlateRating extends StatelessWidget {
  const PlateRating({super.key, required this.value, required this.onChanged});

  /// 0 when nothing is chosen yet.
  final int value;
  final ValueChanged<int> onChanged;

  static const _gap = 10.0;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Semantics(
      slider: true,
      label: 'Rating',
      value: value == 0 ? 'Not rated' : '$value of 5, ${ratingWord(value)}',
      increasedValue: '${math.min(5, value + 1)} of 5',
      decreasedValue: '${math.max(1, value - 1)} of 5',
      onIncrease: () => onChanged(math.min(5, value + 1)),
      onDecrease: () => onChanged(math.max(1, value - 1)),
      excludeSemantics: true,
      child: LayoutBuilder(
        builder: (context, box) {
          final size = math.min(54.0, (box.maxWidth - _gap * 4) / 5);
          int plateAt(Offset at) =>
              (at.dx / (size + _gap)).floor().clamp(0, 4) + 1;
          void pick(int plate) {
            Haptics.fire(Haptic.select);
            onChanged(plate);
          }

          return Center(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapUp: (d) => pick(plateAt(d.localPosition)),
              onHorizontalDragUpdate: (d) {
                final plate = plateAt(d.localPosition);
                if (plate != value) pick(plate);
              },
              child: SizedBox(
                width: size * 5 + _gap * 4,
                child: SpringBuilder(
                  to: value.toDouble(),
                  mass: Mass.kg15,
                  builder: (context, v, _) => Row(
                    spacing: _gap,
                    children: [
                      for (var i = 0; i < 5; i++)
                        CustomPaint(
                          size: Size.square(size),
                          painter: _PlatePainter(
                            // One after another, the way a bar is loaded. A
                            // bounce must not touch the next one.
                            load: ((v - i) * 1.1 - .1).clamp(0, 1),
                            plate: k.accent,
                            slot: k.onAccent,
                            empty: k.isDark ? k.raised : k.sunken,
                            mark: k.ink.withValues(alpha: .16),
                            hole: k.surface,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// An empty place, and the plate that rolls into it.
class _PlatePainter extends CustomPainter {
  const _PlatePainter({
    required this.load,
    required this.plate,
    required this.slot,
    required this.empty,
    required this.mark,
    required this.hole,
  });

  final double load;
  final Color plate;
  final Color slot;

  /// The bare plate underneath, its grip slots and the hole in the middle.
  final Color empty;
  final Color mark;
  final Color hole;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.shortestSide / 2;
    final c = size.center(Offset.zero);
    void disc(double r, Color fill, Color slots) {
      canvas.drawCircle(Offset.zero, r, Paint()..color = fill);
      final line = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = r * .1
        ..color = slots;
      for (var i = 0; i < 3; i++) {
        canvas.drawArc(
          Rect.fromCircle(center: Offset.zero, radius: r * .76),
          i * 2 * math.pi / 3 - math.pi / 2 - .36,
          .72,
          false,
          line,
        );
      }
    }

    canvas.save();
    canvas.translate(c.dx, c.dy);
    disc(r, empty, mark);
    canvas.drawCircle(Offset.zero, r * .2, Paint()..color = hole);
    if (load > .01) {
      canvas.translate(-(1 - load) * r * 1.1, 0);
      canvas.rotate(-(1 - load) * 1.6);
      disc(
        r * (.35 + .65 * load),
        plate.withValues(alpha: (load * 2).clamp(0, 1)),
        slot.withValues(alpha: .42 * load.clamp(0, 1)),
      );
      canvas.drawCircle(Offset.zero, r * .2 * load, Paint()..color = hole);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_PlatePainter old) =>
      old.load != load || old.plate != plate || old.empty != empty;
}

/// A rating to read: five small plates, [stars] of them loaded.
class PlateScore extends StatelessWidget {
  const PlateScore(
    this.stars, {
    super.key,
    this.size = 11,
    this.onFloor = false,
  });

  final num stars;
  final double size;

  /// Colours for the dark floor.
  final bool onFloor;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Semantics(
      label: '${Fmt.plain(stars)} of 5',
      child: CustomPaint(
        size: Size(size * 5 + size * .28 * 4, size),
        painter: _ScorePainter(
          stars: stars.toDouble(),
          on: onFloor ? k.floorAccent : k.accentInk,
          off: onFloor
              ? k.onFloor.withValues(alpha: .2)
              : k.ink.withValues(alpha: .15),
        ),
      ),
    );
  }
}

class _ScorePainter extends CustomPainter {
  const _ScorePainter({
    required this.stars,
    required this.on,
    required this.off,
  });

  final double stars;
  final Color on;
  final Color off;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.height / 2;
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * .68;
    for (var i = 0; i < 5; i++) {
      final c = Offset(r + i * size.height * 1.28, r);
      final box = Rect.fromCircle(center: c, radius: r);
      canvas.drawCircle(c, r * .66, ring..color = off);
      final part = (stars - i).clamp(0.0, 1.0);
      if (part == 0) continue;
      canvas.save();
      canvas.clipRect(
        Rect.fromLTWH(box.left, box.top, box.width * part, box.height),
      );
      canvas.drawCircle(c, r * .66, ring..color = on);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ScorePainter old) =>
      old.stars != stars || old.on != on || old.off != off;
}

/// Plates and a few words about a class or a person. Saves over an earlier
/// rating by the same person.
class RatingForm extends ConsumerStatefulWidget {
  const RatingForm({
    super.key,
    required this.about,
    required this.hint,
    this.folded = false,
    this.onSaved,
  });

  /// Id of a person or a class type.
  final String about;

  /// Example of what one could write.
  final String hint;

  /// Shows only the plates until one is tapped, and again once it is saved.
  final bool folded;
  final VoidCallback? onSaved;

  @override
  ConsumerState<RatingForm> createState() => _RatingFormState();
}

class _RatingFormState extends ConsumerState<RatingForm> {
  final _text = TextEditingController();
  int _stars = 0;
  bool _rated = false;
  bool _open = false;

  @override
  void initState() {
    super.initState();
    final me = ref.read(sessionProvider).personId;
    final old = ref
        .read(gymProvider)
        .reviewsOf(widget.about)
        .where((r) => r.by == me)
        .firstOrNull;
    if (old == null) return;
    _text.text = old.text;
    _stars = old.stars;
    _rated = true;
    _open = !widget.folded;
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _save() {
    FocusScope.of(context).unfocus();
    final ok = attempt(
      context,
      () => ref
          .read(gymProvider.notifier)
          .review(widget.about, _stars, text: _text.text),
      done: 'Thank you. That helps everyone.',
    );
    if (!ok) return;
    setState(() {
      _rated = true;
      _open = !widget.folded;
    });
    widget.onSaved?.call();
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PlateRating(
          value: _stars,
          onChanged: (v) => setState(() {
            _stars = v;
            _open = true;
          }),
        ),
        const V(Gap.md),
        Center(
          child: FlexText(
            ratingWord(_stars),
            style: KType.heading.tint(_stars == 0 ? k.muted : k.ink),
            textAlign: TextAlign.center,
            letterDelay: const Duration(milliseconds: 10),
          ),
        ),
        AnimatedSize(
          duration: Motion.slow,
          curve: Motion.move,
          alignment: Alignment.topCenter,
          child: !_open
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.only(top: Gap.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      KField(
                        label: 'A few words, if you like',
                        hint: widget.hint,
                        controller: _text,
                        maxLines: 2,
                        maxLength: 160,
                        capitalization: TextCapitalization.sentences,
                      ),
                      const V(Gap.lg),
                      KButton(
                        _rated ? 'Update rating' : 'Send rating',
                        expand: true,
                        onPressed: _save,
                      ),
                    ],
                  ),
                ),
        ),
      ],
    );
  }
}

/// Opens [RatingForm] in a sheet.
Future<void> rateSheet(
  BuildContext context, {
  required String title,
  required String about,
  required String hint,
}) => showKSheet<void>(
  context,
  title: title,
  builder: (context) => RatingForm(
    about: about,
    hint: hint,
    onSaved: () => Navigator.pop(context),
  ),
);

/// What someone said, with their face.
class ReviewQuote extends StatelessWidget {
  const ReviewQuote({super.key, required this.review, required this.by});

  final Review review;
  final Person by;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PersonAvatar(look: by.look, size: 40),
        const H(Gap.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (review.text.isNotEmpty) ...[
                Text(review.text, style: KType.body.tint(k.ink)),
                const V(5),
              ],
              Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  PlateScore(review.stars),
                  Text(
                    '${by.firstName}, ${Fmt.ago(review.at)}',
                    style: KType.caption.tint(k.muted),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
