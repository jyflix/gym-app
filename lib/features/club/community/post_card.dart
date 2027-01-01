import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../core/figure/exercise_figure.dart';
import '../../../core/widgets/avatar.dart';
import '../../../data/data.dart';
import 'high_five.dart';
import 'post_picture.dart';
import 'post_words.dart';

/// One post in the feed.
class PostCard extends StatelessWidget {
  const PostCard({super.key, required this.post, required this.author});

  final FeedPost post;
  final Person author;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final words = PostWords(post);
    final picture = postPicture(context, words);
    return KCard(
      padding: const EdgeInsets.fromLTRB(Gap.lg, 14, Gap.lg, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              PersonAvatar(look: author.look, size: 44),
              const H(Gap.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      author.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: KType.strong.tint(k.ink),
                    ),
                    Text(Fmt.ago(post.at), style: KType.caption.tint(k.muted)),
                  ],
                ),
              ),
              if (picture != null) ...[const H(Gap.md), picture],
            ],
          ),
          const V(Gap.md),
          Text(post.text, style: KType.body.size(16.5).tint(k.ink)),
          if (words.perSide.isNotEmpty) ...[
            const V(14),
            Barbell(
              perSide: words.perSide,
              height: 64,
              delay: const Duration(milliseconds: 200),
            ),
          ],
          const V(Gap.md),
          PostFoot(post: post, author: author),
        ],
      ),
    );
  }
}

/// The best post of the day, on the gym floor.
class TopPost extends StatelessWidget {
  const TopPost({
    super.key,
    required this.post,
    required this.author,
    required this.title,
  });

  final FeedPost post;
  final Person author;

  /// "Top of the day", or of a longer time when the day was quiet.
  final String title;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final words = PostWords(post);
    final exercise = words.exercise;
    final kg = words.kg;
    return FloorCard(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Ph.trophyFill, size: 17, color: k.floorAccent),
              const H(7),
              Expanded(
                child: Text(title, style: KType.label.tint(k.onFloorMuted)),
              ),
              Text(Fmt.ago(post.at), style: KType.caption.tint(k.onFloorMuted)),
            ],
          ),
          ExerciseFigure(
            exercise?.motion ?? 'celebrate',
            height: 172,
            label: exercise == null
                ? 'Someone celebrating'
                : 'Someone doing a ${exercise.name.toLowerCase()}',
          ),
          const V(14),
          if (exercise != null && kg != null) ...[
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  RollingNumber(
                    kg,
                    format: Fmt.plain,
                    style: KType.hero.size(58).tint(k.onFloor),
                    mass: Mass.kg25,
                  ),
                  const H(Gap.sm),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 7),
                    child: Text(
                      words.reps == null ? 'kg' : 'kg for ${words.reps}',
                      style: KType.title.tint(k.onFloor),
                    ),
                  ),
                ],
              ),
            ),
            const V(6),
            Text(
              [
                '${exercise.name}.',
                if (words.rest.isNotEmpty) words.rest,
              ].join(' '),
              style: KType.body.tint(k.onFloorMuted),
            ),
          ] else
            Text(post.text, style: KType.title.size(23).tint(k.onFloor)),
          const V(Gap.lg),
          PostFoot(post: post, author: author, onFloor: true),
        ],
      ),
    );
  }
}

/// Who gave a high five, and the button to join them.
class PostFoot extends ConsumerWidget {
  const PostFoot({
    super.key,
    required this.post,
    required this.author,
    this.onFloor = false,
  });

  final FeedPost post;
  final Person author;

  /// On the floor the author stands here, because there is no head line.
  final bool onFloor;

  void _who(BuildContext context, GymState gym) => showKSheet<void>(
    context,
    title: Fmt.count(post.cheers.length, 'high five'),
    builder: (context) => Column(
      children: [
        for (final id in post.cheers.reversed)
          if (gym.person(id) case final p)
            KRow(
              title: p.name,
              leading: PersonAvatar(look: p.look),
              padding: const EdgeInsets.symmetric(vertical: 6),
            ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    final me = ref.watch(sessionProvider.select((s) => s.personId)) ?? '';
    final gym = ref.read(gymProvider);
    final count = post.cheers.length;
    final mine = post.authorId == me;
    final looks = [
      for (final id in post.cheers.reversed.take(3)) gym.person(id).look,
    ];

    final Widget lead;
    if (post.kind == PostKind.joined && !mine && !onFloor) {
      lead = Align(
        alignment: Alignment.centerLeft,
        child: KButton(
          'Say hello',
          size: KButtonSize.small,
          kind: KButtonKind.tonal,
          icon: Ph.chatCircleFill,
          onPressed: () => context.push('/chat/${author.id}'),
        ),
      );
    } else if (onFloor) {
      lead = Row(
        children: [
          PersonAvatar(look: author.look, size: 44),
          const H(Gap.md),
          Expanded(
            child: Text(
              author.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: KType.strong.tint(k.onFloor),
            ),
          ),
        ],
      );
    } else if (count == 0) {
      lead = Text(
        mine ? 'No high fives yet.' : 'Be the first.',
        style: KType.caption.tint(k.muted),
      );
    } else {
      lead = Align(
        alignment: Alignment.centerLeft,
        child: Pressable(
          onTap: () => _who(context, gym),
          scale: .95,
          radius: 16,
          label: 'See who gave ${Fmt.count(count, 'high five')}',
          child: SizedBox(
            height: 44,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AvatarStack(looks: looks, size: 28, max: 3),
                if (mine) ...[
                  const H(Gap.sm),
                  Flexible(
                    child: Text(
                      Fmt.count(count, 'high five'),
                      style: KType.label.tint(k.muted),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      );
    }
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 44),
      child: Row(
        children: [
          Expanded(child: lead),
          if (!mine)
            HighFiveButton(
              count: count,
              given: post.cheers.contains(me),
              to: author.firstName,
              onFloor: onFloor,
              onTap: () => ref.read(gymProvider.notifier).cheer(post.id),
            )
          else if (onFloor)
            Text(
              Fmt.count(count, 'high five'),
              style: KType.label.tint(k.onFloorMuted),
            ),
        ],
      ),
    );
  }
}
