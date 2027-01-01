import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/new_day.dart';
import '../../../core/core.dart';
import '../../../core/widgets/avatar.dart';
import '../../../data/data.dart';
import 'post_card.dart';
import 'share_sheet.dart';
import 'teasers.dart';

/// What people at the club have done, newest first, and a way to clap for it.
class CommunityScreen extends ConsumerStatefulWidget {
  const CommunityScreen({super.key});

  @override
  ConsumerState<CommunityScreen> createState() => _CommunityScreenState();
}

class _CommunityScreenState extends ConsumerState<CommunityScreen> with NewDay {
  /// Space between two posts.
  static const _gap = 14.0;

  /// Posts that were there when the page opened. Later ones push their way in.
  late final Set<String> _old = {
    for (final p in ref.read(gymProvider).feed) p.id,
  };

  /// Picked once a day, so it does not jump while people clap.
  (String id, String title)? _top;
  DateTime? _pickedOn;

  (String id, String title)? _pickTop(List<FeedPost> feed) {
    final today = dayOf(now());
    if (today == _pickedOn) return _top;
    _pickedOn = today;
    return _top = _best(feed);
  }

  /// The post with the most high fives of the last day. After a quiet day, the
  /// best of the week.
  static (String, String)? _best(List<FeedPost> feed) {
    for (final (hours, title) in const [
      (24, 'Top of the day'),
      (24 * 7, 'Top of the week'),
    ]) {
      FeedPost? best;
      for (final p in feed) {
        if (now().difference(p.at).inHours >= hours) continue;
        if (p.cheers.length > (best?.cheers.length ?? 0)) best = p;
      }
      if (best != null) return (best.id, title);
    }
    return null;
  }

  /// Where every post is, to show people what they just wrote.
  final _places = <String, GlobalKey>{};

  Key _placeOf(FeedPost p) => _places.putIfAbsent(p.id, GlobalKey.new);

  Future<void> _share() async {
    if (!await shareSomething(context) || !mounted) return;
    final mine = ref.read(gymProvider).feed.first.id;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final post = _places[mine]?.currentContext;
      if (post == null || !post.mounted) return;
      Scrollable.ensureVisible(
        post,
        alignment: .5,
        duration: Motion.reduced(context) ? Duration.zero : Motion.slow,
        curve: Motion.move,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(meProvider);
    if (me == null) return const SizedBox.shrink();
    final feed = ref.watch(gymProvider.select((g) => g.feed));
    final best = _pickTop(feed);
    final gym = ref.read(gymProvider);
    final gutter = KScreen.pagePadding(context);
    final top = feed.where((p) => p.id == best?.$1).firstOrNull;
    final posts = [
      for (final p in feed)
        if (p.id != top?.id) p,
    ];
    // The feed, with a pause now and then to look at something else.
    final blocks = <Widget>[
      for (final (i, p) in posts.indexed) ...[
        if (i == 2) Teasers(key: const ValueKey('teasers'), memberId: me.id),
        if (i == 5) const _News(key: ValueKey('news')),
        _Arrive(
          key: _placeOf(p),
          late: !_old.contains(p.id),
          child: PostCard(post: p, author: gym.person(p.authorId)),
        ),
      ],
      if (posts.length <= 2)
        Teasers(key: const ValueKey('teasers'), memberId: me.id),
      if (posts.length <= 5) const _News(key: ValueKey('news')),
    ];

    return KScreen(
      title: 'Community',
      subtitle: feed.isEmpty
          ? 'Good news from the gym floor goes here.'
          : 'Somebody earned a high five today.',
      gap: _gap,
      slivers: [
        SliverPadding(
          padding: gutter.copyWith(top: _gap),
          sliver: SliverList.builder(
            itemCount: blocks.length,
            findChildIndexCallback: (key) {
              final i = blocks.indexWhere((b) => ValueKey(b.key) == key);
              return i < 0 ? null : i;
            },
            itemBuilder: (context, i) =>
                _Spot(key: ValueKey(blocks[i].key), index: i, child: blocks[i]),
          ),
        ),
        if (feed.isEmpty)
          SliverToBoxAdapter(
            child: EmptyState(
              title: 'Nothing here yet',
              body: 'The first good story could be yours.',
              action: 'Tell the club',
              onAction: _share,
            ),
          ),
      ],
      children: [
        _ShareField(look: me.look, onTap: _share),
        if (top != null && best != null)
          TopPost(post: top, author: gym.person(top.authorId), title: best.$2),
      ],
    );
  }
}

/// Looks like a text field and opens the real one.
class _ShareField extends StatelessWidget {
  const _ShareField({required this.look, required this.onTap});

  final AvatarLook look;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Pressable(
      onTap: onTap,
      scale: .98,
      radius: 30,
      label: 'Share something with the club',
      child: Container(
        padding: const EdgeInsets.fromLTRB(8, 8, 18, 8),
        decoration: BoxDecoration(
          color: k.sunken,
          borderRadius: BorderRadius.circular(30),
        ),
        child: Row(
          children: [
            PersonAvatar(look: look, size: 42),
            const H(Gap.md),
            Expanded(
              child: Text(
                'What went well today?',
                style: KType.body.tint(k.muted),
              ),
            ),
            Icon(Ph.pencilSimpleFill, size: 19, color: k.accentInk),
          ],
        ),
      ),
    );
  }
}

/// Room and entrance for one block of the feed.
class _Spot extends StatelessWidget {
  const _Spot({super.key, required this.index, required this.child});

  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: _CommunityScreenState._gap),
    child: Reveal(index: index + 3, child: child),
  );
}

/// Opens up and pushes the rest of the page down, when its post is new.
class _Arrive extends StatelessWidget {
  const _Arrive({super.key, required this.late, required this.child});

  final bool late;
  final Widget child;

  @override
  Widget build(BuildContext context) => late
      ? SpringBuilder(
          from: 0,
          to: 1,
          mass: Mass.kg15,
          builder: (context, v, child) => Align(
            alignment: Alignment.bottomCenter,
            heightFactor: v.clamp(0, 1),
            child: child,
          ),
          child: child,
        )
      : child;
}

/// The latest word from the people who run the club.
class _News extends ConsumerWidget {
  const _News({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(gymProvider.select((g) => g.announcements));
    final news = ref.read(gymProvider).announcementsFor(Role.member);
    if (news.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Gap.sm),
      child: Section(
        title: 'From the club',
        child: KGroup(
          indent: 70,
          children: [
            for (final a in news.take(4))
              KRow(
                title: a.title,
                subtitle: a.body,
                subtitleLines: 4,
                leading: IconWell(
                  a.pinned ? Ph.pushPinFill : Ph.megaphoneFill,
                  tone: Tone.accent,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
