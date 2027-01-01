import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../core/widgets/avatar.dart';
import '../../data/data.dart';
import 'presence.dart';

/// Who you are talking to, on a strip of gym floor. Opens their page when your
/// role has one for them.
class ChatHeader extends ConsumerWidget {
  const ChatHeader({
    super.key,
    required this.person,
    required this.me,
    required this.heroTag,
  });

  final Person person;
  final Person me;
  final Object heroTag;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    final gutter = KScreen.pagePadding(context);
    final presence = ref.watch(
      gymProvider.select((g) => presenceOf(g, person)),
    );
    final title = ref.watch(
      gymProvider.select(
        (g) => person.active ? titleOf(g, person) : 'Account closed',
      ),
    );
    final page = ref.watch(gymProvider.select((g) => pageOf(g, me, person)));
    final who = Row(
      children: [
        Hero(
          tag: heroTag,
          child: NightTheme(
            child: PersonAvatar(
              look: person.look,
              size: 46,
              present: presence.here,
            ),
          ),
        ),
        const H(Gap.md),
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                person.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: KType.heading.size(17.5).tint(k.onFloor),
              ),
              const V(1),
              _Caption(
                title: title,
                presence: person.active ? presence.text : '',
              ),
            ],
          ),
        ),
        if (page != null) ...[
          const H(Gap.sm),
          Icon(Ph.caretRight, size: 15, color: k.onFloorMuted),
        ],
      ],
    );
    return RubberFloor(
      seed: 7,
      child: Padding(
        padding:
            gutter +
            EdgeInsets.only(
              top: MediaQuery.paddingOf(context).top + 6,
              bottom: 14,
            ),
        child: Row(
          children: [
            KIconButton(
              Ph.arrowLeft,
              label: 'Back',
              color: k.onFloor,
              background: k.floorRaised,
              onPressed: () =>
                  context.canPop() ? context.pop() : context.go('/'),
            ),
            const H(Gap.md),
            Expanded(
              child: page == null
                  ? who
                  : Pressable(
                      onTap: () => context.push(page),
                      scale: .98,
                      radius: 23,
                      label: '${person.name}, $title. Open their page',
                      child: who,
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The page under a [ChatHeader]: rounded shoulders on the gym floor, which
/// everything that scrolls up disappears behind.
class ChatPage extends StatelessWidget {
  const ChatPage({super.key, required this.child});

  final Widget child;

  static const _radius = 24.0;

  @override
  Widget build(BuildContext context) => Stack(
    clipBehavior: Clip.none,
    fit: StackFit.expand,
    children: [
      // Reaches under the header, so no light shows between the two.
      const Positioned(
        left: 0,
        right: 0,
        top: -2,
        height: _radius + 2,
        child: RubberFloor(seed: 7),
      ),
      ClipPath(
        clipper: const _Shoulders(_radius),
        child: ColoredBox(color: context.k.bg, child: child),
      ),
    ],
  );
}

/// Cuts at the top only: bubbles fly in from below.
class _Shoulders extends CustomClipper<Path> {
  const _Shoulders(this.radius);

  final double radius;

  @override
  Path getClip(Size size) => Path()
    ..addRRect(
      RRect.fromLTRBAndCorners(
        0,
        0,
        size.width,
        size.height + 600,
        topLeft: Radius.circular(radius),
        topRight: Radius.circular(radius),
      ),
    );

  @override
  bool shouldReclip(_Shoulders old) => old.radius != radius;
}

/// Title and presence. Without room for both, where they are wins.
class _Caption extends StatelessWidget {
  const _Caption({required this.title, required this.presence});

  final String title;
  final String presence;

  @override
  Widget build(BuildContext context) {
    final style = KType.caption.tint(context.k.onFloorMuted);
    final both = presence.isEmpty ? title : '$title, $presence';
    return LayoutBuilder(
      builder: (context, box) {
        final line = TextPainter(
          text: TextSpan(text: both, style: style),
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
          maxLines: 1,
        )..layout();
        final fits = line.width <= box.maxWidth;
        line.dispose();
        return Text(
          fits || presence.isEmpty
              ? both
              : presence[0].toUpperCase() + presence.substring(1),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: style,
        );
      },
    );
  }
}

/// Where [me] can read more about [person], or null when there is no such page
/// for my role.
String? pageOf(GymState gym, Person me, Person person) {
  final id = person.id;
  final member = person.role == Role.member && person.active;
  final profile = gym.profiles[id];
  return switch (me.role) {
    Role.member when person.role == Role.trainer => '/member/trainer/$id',
    Role.trainer when member && profile?.trainerId == me.id =>
      '/trainer/client/$id',
    Role.nutritionist when member && profile?.nutritionistId == me.id =>
      '/nutrition/client/$id',
    Role.reception
        when member && gym.can(Role.reception, Permission.viewMembers) =>
      '/desk/member/$id',
    Role.reception when person.role == Role.guest => switch (gym.leadOf(id)) {
      final lead? => '/desk/lead/${lead.id}',
      _ => null,
    },
    Role.owner when member => '/owner/member/$id',
    Role.owner when person.role.isStaff => '/owner/staff/$id',
    _ => null,
  };
}
