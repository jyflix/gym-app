import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import '../control/parts.dart';
import 'may_leave.dart';
import 'members_part.dart';
import 'shift_board.dart';
import 'team_part.dart';

enum _Who {
  members('Members'),
  team('Team');

  const _Who(this.label);

  final String label;
}

/// The people of the club: members and who may leave, or the team and who is at
/// work.
class PeopleScreen extends ConsumerStatefulWidget {
  const PeopleScreen({super.key});

  @override
  ConsumerState<PeopleScreen> createState() => _PeopleScreenState();
}

class _PeopleScreenState extends ConsumerState<PeopleScreen> {
  final _search = GlobalKey();
  _Who _who = _Who.members;
  String _query = '';

  /// What the top says now. Shifts start and end without anything happening in
  /// the club, so it is read again three times a minute.
  (String, String)? _said;
  late final Timer _clock;

  @override
  void initState() {
    super.initState();
    _clock = Timer.periodic(const Duration(seconds: 20), (_) {
      if (_said != _head()) setState(() {});
    });
  }

  @override
  void dispose() {
    _clock.cancel();
    super.dispose();
  }

  /// Brings the search up under the bar, so that what it finds can be seen
  /// above the keyboard.
  void _focus(bool has) {
    final box = _search.currentContext;
    if (!has || box == null) return;
    Scrollable.ensureVisible(
      box,
      alignment: .13,
      duration: Motion.reduced(context) ? Duration.zero : Motion.slow,
      curve: Motion.move,
    );
  }

  (String title, String subtitle) _head() {
    final gym = ref.read(gymProvider);
    final t = now();
    if (_who == _Who.members) {
      final (:joined, :left) = comingAndGoing(gym, t);
      return (
        Fmt.count(gym.activeMemberCount, 'member'),
        joined == 0 && left == 0
            ? 'Nobody joined or left in ${Fmt.month(t)} yet.'
            : '$joined joined and $left left in ${Fmt.month(t)}.',
      );
    }
    final minute = minuteOf(t);
    final on = shiftsOn(
      gym,
      t,
    ).where((s) => minute >= s.start && minute < s.end).length;
    return (
      on == 0 ? 'Nobody at work' : '$on at work',
      deskWords(gym, t, minute),
    );
  }

  @override
  Widget build(BuildContext context) {
    ref
      ..watch(gymProvider.select((g) => g.people))
      ..watch(gymProvider.select((g) => g.memberships))
      ..watch(gymProvider.select((g) => g.staff))
      ..watch(gymProvider.select((g) => g.info))
      ..watch(gymProvider.select((_) => dayOf(now())));
    final members = _who == _Who.members;
    final sees = ref.watch(canProvider(Permission.viewMembers));
    final (title, subtitle) = _said = _head();
    return KScreen(
      title: title,
      subtitle: subtitle,
      leading: const MeButton(),
      actions: [bell(context, ref)],
      hero: Padding(
        padding: KScreen.pagePadding(context).copyWith(top: 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            KSegmented(
              options: _Who.values,
              value: _who,
              onFloor: true,
              labelOf: (w) => w.label,
              onChanged: (w) => setState(() => _who = w),
            ),
            if (!members || sees) const V(22),
            if (!members) const TeamHero() else if (sees) const MembersHero(),
          ],
        ),
      ),
      slivers: [if (members && sees) MemberList(query: _query)],
      children: [
        if (!members)
          const TeamList()
        else
          OwnerMay(
            Permission.viewMembers,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const MayLeave(),
                const V(Gap.xl),
                const SectionTitle('Everyone'),
                const V(Gap.sm),
                Focus(
                  key: _search,
                  canRequestFocus: false,
                  skipTraversal: true,
                  onFocusChange: _focus,
                  child: KSearchField(
                    hint: 'Name, phone or plan',
                    onChanged: (v) => setState(() => _query = v),
                  ),
                ),
                const V(Gap.sm),
              ],
            ),
          ),
      ],
    );
  }
}
