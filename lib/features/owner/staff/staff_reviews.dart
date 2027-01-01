import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../core/widgets/avatar.dart';
import '../../../data/data.dart';

/// What members wrote about someone, newest first. Nothing when there is
/// nothing.
class StaffReviews extends ConsumerStatefulWidget {
  const StaffReviews({super.key, required this.staffId});

  final String staffId;

  @override
  ConsumerState<StaffReviews> createState() => _StaffReviewsState();
}

class _StaffReviewsState extends ConsumerState<StaffReviews> {
  static const _few = 2;
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    ref.watch(gymProvider.select((g) => g.reviews));
    final gym = ref.read(gymProvider);
    final said = [
      for (final r in gym.reviewsOf(widget.staffId))
        if (r.text.isNotEmpty) r,
    ]..sort((a, b) => b.at.compareTo(a.at));
    final fold = !_all && said.length > _few + 1;
    return Section(
      title: 'What people say',
      action: fold ? 'All ${said.length}' : null,
      onAction: () => setState(() => _all = true),
      child: AnimatedSize(
        duration: Motion.slow,
        curve: Motion.move,
        alignment: Alignment.topCenter,
        child: said.isEmpty
            ? Text(
                'Nobody has written anything yet.',
                style: KType.body.tint(context.k.muted),
              )
            : KGroup(
                indent: 72,
                children: [
                  for (final r in fold ? said.take(_few) : said)
                    _Review(review: r, by: gym.person(r.by)),
                ],
              ),
      ),
    );
  }
}

class _Review extends StatelessWidget {
  const _Review({required this.review, required this.by});

  final Review review;
  final Person by;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 13, 16, 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PersonAvatar(look: by.look, size: 42),
          const H(14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        by.firstName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: KType.strong.tint(k.ink),
                      ),
                    ),
                    const H(Gap.sm),
                    Stars(review.stars.toDouble(), size: 13),
                  ],
                ),
                const V(3),
                Text(review.text, style: KType.body.tint(k.ink)),
                const V(3),
                Text(Fmt.ago(review.at), style: KType.caption.tint(k.muted)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Five stars, filled as far as the rating goes.
class Stars extends StatelessWidget {
  const Stars(this.rating, {super.key, this.size = 16, this.onFloor = false});

  final double rating;
  final double size;
  final bool onFloor;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    Widget row(Color color) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < 5; i++) Icon(Ph.starFill, size: size, color: color),
      ],
    );
    return Semantics(
      label: '${Fmt.plain(rating)} of 5 stars',
      excludeSemantics: true,
      child: Stack(
        children: [
          row(onFloor ? k.onFloor.withValues(alpha: .2) : k.line),
          ClipRect(
            clipper: _Share((rating / 5).clamp(0, 1)),
            child: row(onFloor ? k.floorAccent : k.accentInk),
          ),
        ],
      ),
    );
  }
}

class _Share extends CustomClipper<Rect> {
  const _Share(this.share);

  final double share;

  @override
  Rect getClip(Size size) =>
      Rect.fromLTWH(0, 0, size.width * share, size.height);

  @override
  bool shouldReclip(_Share old) => old.share != share;
}
