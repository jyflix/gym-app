import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import 'floor_search.dart';
import 'member_filter.dart';
import 'member_row.dart';
import 'plate_scroller.dart';

/// Find anyone fast: by name, by number, or by what the desk has to do for them.
class MembersScreen extends ConsumerStatefulWidget {
  const MembersScreen({super.key});

  @override
  ConsumerState<MembersScreen> createState() => _MembersScreenState();
}

class _MembersScreenState extends ConsumerState<MembersScreen> {
  final _scroll = ScrollController();
  final _text = TextEditingController();
  String _query = '';

  /// Where the list begins on the page, and who is in it.
  double _listTop = 0;
  List<Person> _shown = const [];

  @override
  void dispose() {
    _scroll.dispose();
    _text.dispose();
    super.dispose();
  }

  void _pick(MemberFilter filter) =>
      ref.read(memberFilterProvider.notifier).show(filter);

  /// First letter of the row at the top of the screen.
  String _letterAt(double offset) {
    if (_shown.isEmpty ||
        ref.read(memberFilterProvider) != MemberFilter.all ||
        _query.isNotEmpty) {
      return '';
    }
    final top = offset + MediaQuery.paddingOf(context).top + 64 - _listTop;
    final i = (top / MemberRow.heightOf(context)).ceil();
    final name = _shown[i.clamp(0, _shown.length - 1)].name;
    return name.isEmpty ? '' : name[0].toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final sees = ref.watch(canProvider(Permission.viewMembers));
    final insets = MediaQuery.paddingOf(context);
    return Stack(
      children: [
        KScreen(
          title: 'Members',
          leading: const MeButton(),
          actions: [bell(context, ref)],
          controller: _scroll,
          hero: sees ? _Finder(text: _text, onChanged: _search) : null,
          gap: 0,
          slivers: [if (sees) _list(context)],
          children: [
            if (sees)
              const Bleed(child: _Filters())
            else
              const Needs(Permission.viewMembers, child: SizedBox.shrink()),
          ],
        ),
        if (sees)
          Positioned(
            right: 0,
            top: insets.top + 76,
            bottom: insets.bottom + 20,
            width: 110,
            child: PlateScroller(controller: _scroll, letterAt: _letterAt),
          ),
      ],
    );
  }

  void _search(String query) {
    setState(() => _query = query.trim());
    // Whoever types wants to see what is found.
    if (_query.isNotEmpty) _pick(MemberFilter.all);
  }

  Widget _list(BuildContext context) {
    final filter = ref.watch(memberFilterProvider);
    ref
      ..watch(gymProvider.select((g) => g.people))
      ..watch(gymProvider.select((g) => g.memberships))
      ..watch(gymProvider.select((g) => g.invoices));
    if (filter == MemberFilter.inside) {
      ref.watch(gymProvider.select((g) => g.visits));
    }
    final gym = ref.read(gymProvider);
    final people = _shown = _query.isEmpty
        ? membersFor(gym, filter)
        : search(everyone(gym), _query);
    final gutter = KScreen.pagePadding(context);
    Key keyOf(Person p) => ValueKey((filter, p.id));
    if (people.isEmpty) {
      return SliverToBoxAdapter(
        child: Padding(
          padding: gutter,
          child: _Nobody(
            filter: filter,
            query: _query,
            onAll: () => _pick(MemberFilter.all),
          ),
        ),
      );
    }
    return SliverPadding(
      padding: gutter.copyWith(top: Gap.sm),
      sliver: SliverLayoutBuilder(
        builder: (context, box) {
          _listTop = box.precedingScrollExtent;
          return SliverFixedExtentList.builder(
            itemExtent: MemberRow.heightOf(context),
            itemCount: people.length,
            // Somebody walks in, and everyone below moves down a place.
            findChildIndexCallback: (key) {
              final i = people.indexWhere((p) => key == keyOf(p));
              return i < 0 ? null : i;
            },
            // Only the first ones make an entrance. The rest is just there.
            itemBuilder: (context, i) => Reveal(
              key: keyOf(people[i]),
              index: i,
              still: i >= 9,
              from: const Offset(0, 18),
              mass: Mass.kg5,
              child: MemberRow(id: people[i].id),
            ),
          );
        },
      ),
    );
  }
}

/// The search, and the way in for somebody new.
class _Finder extends StatelessWidget {
  const _Finder({required this.text, required this.onChanged});

  final TextEditingController text;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => Padding(
    padding: KScreen.pagePadding(context).copyWith(top: Gap.lg),
    child: LayoutBuilder(
      builder: (context, box) {
        final wide =
            box.maxWidth > 300 &&
            MediaQuery.textScalerOf(context).scale(10) < 12;
        void join() => context.push('/desk/join');
        return Row(
          children: [
            Expanded(
              child: FloorSearch(
                controller: text,
                onChanged: onChanged,
                hint: 'Name or number',
              ),
            ),
            const H(10),
            if (wide)
              KButton('Sign up', icon: Ph.userPlus, onPressed: join)
            else
              _JoinButton(onTap: join),
          ],
        );
      },
    ),
  );
}

/// "Sign up" where only the icon fits.
class _JoinButton extends StatelessWidget {
  const _JoinButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Pressable(
      onTap: onTap,
      label: 'Sign someone up',
      scale: .94,
      radius: 17,
      child: Container(
        width: 56,
        height: 56,
        decoration: BoxDecoration(
          color: k.accent,
          borderRadius: BorderRadius.circular(17),
        ),
        child: Icon(Ph.userPlus, size: 22, color: k.onAccent),
      ),
    );
  }
}

/// What the desk has to do for whom.
class _Filters extends ConsumerWidget {
  const _Filters();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filter = ref.watch(memberFilterProvider);
    final counts = ref.watch(
      gymProvider.select(
        (g) =>
            [for (final f in MemberFilter.values) membersFor(g, f).length]
                .join(','),
      ),
    );
    final n = [for (final c in counts.split(',')) int.tryParse(c) ?? 0];
    return ChipBar<MemberFilter>(
      options: MemberFilter.values,
      value: filter,
      labelOf: (f) => f.label,
      countOf: (f) => n[f.index],
      padding: KScreen.pagePadding(context),
      onChanged: (f) => ref.read(memberFilterProvider.notifier).show(f),
    );
  }
}

class _Nobody extends StatelessWidget {
  const _Nobody({
    required this.filter,
    required this.query,
    required this.onAll,
  });

  final MemberFilter filter;
  final String query;
  final VoidCallback onAll;

  @override
  Widget build(BuildContext context) {
    if (query.isNotEmpty) {
      final number = RegExp(r'^[0-9+ ]+$').hasMatch(query);
      return EmptyState(
        title: number ? 'We don\'t know this number' : 'Nobody called "$query"',
        body: 'Check it, or sign them up. It takes a minute.',
        action: 'Sign them up',
        onAction: () => context.push(
          Uri(
            path: '/desk/join',
            queryParameters: {number ? 'phone' : 'name': query},
          ).toString(),
        ),
      );
    }
    final (title, body) = switch (filter) {
      MemberFilter.inside => ('Nobody is inside', 'It is quiet right now.'),
      MemberFilter.ending => (
        'No plan ends this week',
        'Nobody has to renew in the next seven days.',
      ),
      MemberFilter.unpaid => ('Everything is paid', 'No bill is open.'),
      MemberFilter.paused => ('Nobody is paused', 'Everyone can come in.'),
      MemberFilter.expired => ('Nobody has left', 'Every plan is running.'),
      MemberFilter.fresh => ('Nobody new', 'Nobody joined in the last month.'),
      MemberFilter.all => ('No members yet', 'Sign up the first one.'),
    };
    return EmptyState(
      title: title,
      body: body,
      action: filter == MemberFilter.all ? 'Sign someone up' : 'Show everyone',
      onAction: filter == MemberFilter.all
          ? () => context.push('/desk/join')
          : onAll,
    );
  }
}
