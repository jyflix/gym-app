import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/role_style.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'notice_row.dart';
import 'swipe_away.dart';

/// What happened while you were not looking, by day.
class NoticesScreen extends ConsumerStatefulWidget {
  const NoticesScreen({super.key});

  @override
  ConsumerState<NoticesScreen> createState() => _NoticesScreenState();
}

class _NoticesScreenState extends ConsumerState<NoticesScreen> {
  /// Everything is on its way out.
  bool _clearing = false;

  GymStore get _store => ref.read(gymProvider.notifier);

  void _open(Notice notice, Role role) {
    if (!notice.seen) _store.readNotice(notice.id);
    final route = routeFor(notice, role);
    if (route == null) return;
    // A tab can't be stacked on top of itself, so jump there.
    final isTab = role.tabs.any((t) => t.$1 == route);
    isTab ? context.go(route) : context.push(route);
  }

  /// The store only knows how to clear everything, so take this one out here.
  void _remove(Notice notice) {
    final gym = ref.read(gymProvider);
    _store.set(
      gym.copyWith(
        notices: [
          for (final n in gym.notices)
            if (n.id != notice.id) n,
        ],
      ),
    );
    // Undo outlives this screen, so it can't use its ref.
    final club = ProviderScope.containerOf(context, listen: false);
    KToast.show(
      context,
      'Cleared',
      action: 'Undo',
      onAction: () {
        final gym = club.read(gymProvider);
        club
            .read(gymProvider.notifier)
            .set(
              gym.copyWith(
                notices: [...gym.notices, notice]
                  ..sort((a, b) => b.at.compareTo(a.at)),
              ),
            );
      },
    );
  }

  Future<void> _clearAll(int count) async {
    final sure = await confirmSheet(
      context,
      title: 'Clear everything?',
      body: 'Your bookings and messages stay. Only this list is emptied.',
      confirm: 'Clear all',
    );
    if (!sure || !mounted) return;
    setState(() => _clearing = true);
    if (!Motion.reduced(context)) {
      await Future<void>.delayed(NoticeRow.turnOf(count) + SwipeAway.leaveTime);
      if (!mounted) return;
    }
    _store.clearNotices();
    setState(() => _clearing = false);
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(meProvider);
    if (me == null) return const SizedBox.shrink();
    ref.watch(gymProvider.select((g) => g.notices));
    final notices = ref.read(gymProvider).noticesFor(me.id);
    final fresh = notices.where((n) => !n.seen).length;
    final days = <DateTime, List<(int, Notice)>>{};
    for (final (i, n) in notices.indexed) {
      (days[dayOf(n.at)] ??= []).add((i, n));
    }
    return KScreen(
      title: 'Notifications',
      subtitle: notices.isEmpty
          ? null
          : fresh == 0
          ? 'You have seen everything.'
          : '$fresh new',
      gap: 0,
      children: [
        if (notices.isEmpty)
          const Reveal(
            key: ValueKey('quiet'),
            child: EmptyState(
              title: 'All quiet',
              body: 'Bookings, messages and good news show up here.',
            ),
          )
        else ...[
          for (final (i, MapEntry(key: day, value: list))
              in days.entries.indexed)
            _Day(
              key: ValueKey(day),
              day: day,
              notices: list,
              clearing: _clearing,
              onReadAll: i == 0 && fresh > 0 ? _store.readAllNotices : null,
              role: me.role,
              onTap: (n) => _open(n, me.role),
              onGone: _remove,
            ),
          Center(
            child: KButton(
              'Clear all',
              kind: KButtonKind.ghost,
              size: KButtonSize.medium,
              onPressed: _clearing ? null : () => _clearAll(notices.length),
            ),
          ),
        ],
      ],
    );
  }
}

/// Where a notice leads, or null when there is nothing to open for [role], such
/// as a page from before the person changed role.
String? routeFor(Notice notice, Role role) {
  final route = notice.route;
  if (route == null || (role.isStaff && route.startsWith('/pass'))) return null;
  final others = Role.values.where((r) => r != role);
  return others.any((r) => route.startsWith('${r.path}/')) ? null : route;
}

/// One day of notifications. Folds up with its last one.
class _Day extends StatefulWidget {
  const _Day({
    super.key,
    required this.day,
    required this.notices,
    required this.role,
    required this.clearing,
    required this.onReadAll,
    required this.onTap,
    required this.onGone,
  });

  final DateTime day;

  /// With their place in the whole list.
  final List<(int, Notice)> notices;
  final Role role;
  final bool clearing;

  /// Offered on the first day while something is new.
  final VoidCallback? onReadAll;
  final ValueChanged<Notice> onTap;
  final ValueChanged<Notice> onGone;

  @override
  State<_Day> createState() => _DayState();
}

class _DayState extends State<_Day> with SingleTickerProviderStateMixin {
  late final AnimationController _space = AnimationController(
    vsync: this,
    value: 1,
    duration: Motion.base,
  );

  Future<void> _gone(Notice notice) async {
    if (widget.notices.length == 1 && !Motion.reduced(context)) {
      await _space.animateTo(0, curve: Motion.move);
      if (!mounted) return;
    }
    widget.onGone(notice);
  }

  @override
  void dispose() {
    _space.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final only = widget.notices.length == 1;
    return SizeTransition(
      sizeFactor: _space,
      alignment: Alignment.topCenter,
      child: FadeTransition(
        opacity: _space,
        child: Padding(
          padding: const EdgeInsets.only(bottom: Gap.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AnimatedOpacity(
                opacity: widget.clearing ? 0 : 1,
                duration: Motion.base,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 40),
                  child: Row(
                    children: [
                      Expanded(
                        child: Semantics(
                          header: true,
                          child: Text(
                            Fmt.day(widget.day),
                            style: KType.label.tint(k.muted),
                          ),
                        ),
                      ),
                      if (widget.onReadAll != null)
                        Pressable(
                          onTap: widget.onReadAll,
                          scale: .94,
                          radius: 10,
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(12, 12, 0, 12),
                            child: Text(
                              'Mark all as read',
                              style: KType.label.tint(k.accentInk),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              ClipRRect(
                borderRadius: BorderRadius.circular(Corner.card),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (i, (order, n)) in widget.notices.indexed)
                      NoticeRow(
                        key: ValueKey(n.id),
                        notice: n,
                        first: i == 0,
                        only: only,
                        turn: NoticeRow.turnOf(order),
                        leaving: widget.clearing,
                        onTap: n.seen && routeFor(n, widget.role) == null
                            ? null
                            : () => widget.onTap(n),
                        onGone: () => _gone(n),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
