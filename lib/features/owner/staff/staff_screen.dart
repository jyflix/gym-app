import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../app/role_style.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import '../hire/job_defaults.dart';
import '../people/words.dart';
import 'pay_editor.dart';
import 'role_portrait.dart';
import 'role_sheet.dart';
import 'shift_editor.dart';
import 'staff_math.dart';
import 'staff_month.dart';
import 'staff_reviews.dart';

/// One member of the team: who they are, how the month went, and everything the
/// owner can change about their work.
class StaffScreen extends ConsumerWidget {
  const StaffScreen({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final person = ref.watch(gymProvider.select((g) => g.personOrNull(id)));
    if (person == null || !person.role.isStaff) {
      return KScreen(
        title: 'The team',
        children: [
          EmptyState(
            title: 'Not on the team',
            body: 'This person has left or was never here.',
            action: 'See the team',
            onAction: () =>
                context.canPop() ? context.pop() : context.go('/owner/people'),
          ),
        ],
      );
    }
    final work = ref.watch(gymProvider.select((g) => g.staff[id]));
    final me = ref.watch(sessionProvider.select((s) => s.personId));
    return KScreen(
      title: person.name,
      subtitle: work?.title ?? person.role.label,
      actions: [
        if (id != me)
          BarAction(
            Ph.chatCircleDots,
            'Write to ${person.firstName}',
            () => context.push('/chat/$id'),
          ),
      ],
      hero: _Who(person: person, work: work),
      children: [
        StaffMonthCard(person: person),
        _Work(
          person: person,
          work: work ?? StaffProfile(id: id, title: ''),
        ),
        if ((work?.ratings ?? 0) > 0 || earnsShare(person.role))
          StaffReviews(staffId: id),
        _Account(person: person, self: id == me),
      ],
    );
  }
}

/// The person in the plate of their role, with what members think of them.
class _Who extends StatelessWidget {
  const _Who({required this.person, required this.work});

  final Person person;
  final StaffProfile? work;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final w = work;
    final presence = presenceWords(w, now());
    final years = now().year - person.joined.year;
    return Padding(
      padding: KScreen.pagePadding(context).copyWith(top: 20),
      child: Row(
        children: [
          RolePortrait(
            person: person,
            size: math.min(160, MediaQuery.sizeOf(context).width * .41),
            heroTag: 'staff-${person.id}',
          ),
          const H(22),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (w != null && w.ratings > 0)
                  Semantics(
                    label:
                        'Rated ${w.rating.toStringAsFixed(1)} of 5 by ${Fmt.count(w.ratings, 'person', 'people')}',
                    excludeSemantics: true,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        RollingNumber(
                          w.rating,
                          format: (v) => v.toStringAsFixed(1),
                          style: KType.hero.size(46).tint(k.onFloor),
                        ),
                        const V(5),
                        Stars(w.rating, size: 17, onFloor: true),
                        const V(6),
                        Text(
                          Fmt.count(w.ratings, 'rating'),
                          style: KType.caption.tint(k.onFloorMuted),
                        ),
                      ],
                    ),
                  )
                else
                  Text(
                    years < 1
                        ? 'New this year'
                        : '${Fmt.count(years, 'year')} with the club',
                    style: KType.title.tint(k.onFloor),
                  ),
                const V(12),
                Text(
                  person.active ? presence.words : 'Account is switched off',
                  style: KType.caption
                      .size(14)
                      .weight(presence.here && person.active ? 600 : 480)
                      .tint(
                        presence.here && person.active
                            ? k.onFloor
                            : k.onFloorMuted,
                      ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Hours, pay and role. Each row says how it is and opens the place to change it.
class _Work extends ConsumerWidget {
  const _Work({required this.person, required this.work});

  final Person person;
  final StaffProfile work;

  void _save(
    BuildContext context,
    WidgetRef ref,
    StaffProfile? next,
    String done,
  ) {
    if (next == null || !context.mounted) return;
    final store = ref.read(gymProvider.notifier);
    final before = work;
    attempt(
      context,
      () => store.saveStaff(next),
      done: done,
      action: 'Undo',
      onAction: () => store.saveStaff(before),
    );
  }

  Future<void> _role(BuildContext context, WidgetRef ref) async {
    final role = await pickRole(context, person);
    if (role == null || role == person.role || !context.mounted) return;
    final store = ref.read(gymProvider.notifier);
    final (before, title) = (person.role, work);
    attempt(
      context,
      () {
        store.setRole(person.id, role);
        // "Front desk lead" makes no sense for a trainer, and a trainer needs a
        // price for a session.
        final usual = usualWork(ref.read(gymProvider), role);
        store.saveStaff(
          work.copyWith(
            title: role.label,
            sessionRate: work.sessionRate == 0 ? usual.sessionRate : null,
            commission: work.sessionRate == 0 ? usual.commission : null,
          ),
        );
      },
      done: '${person.firstName} has a new plate',
      action: 'Undo',
      onAction: () {
        store.setRole(person.id, before);
        store.saveStaff(title);
      },
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final manage = ref.watch(canProvider(Permission.manageStaff));
    final me = ref.watch(sessionProvider.select((s) => s.personId));
    final self = person.id == me;
    final w = work;
    final name = person.firstName;
    return Section(
      title: 'Work',
      child: KGroup(
        indent: 70,
        children: [
          KRow(
            title: hoursWords(w),
            subtitle: daysOffWords(w.daysOff).sentence,
            leading: const IconWell(Ph.clockFill),
            onTap: !manage
                ? null
                : () async {
                    final next = await editHours(
                      context,
                      work: w,
                      name: name,
                      plate: person.role.plate,
                    );
                    if (context.mounted) {
                      _save(context, ref, next, 'New hours for $name');
                    }
                  },
          ),
          if (manage)
            KRow(
              title: '${Fmt.money(w.monthlyPay)} a month',
              subtitle: earnsShare(person.role)
                  ? 'Plus ${w.commission}% of ${Fmt.money(w.sessionRate)} per session'
                  : 'Fixed pay',
              leading: const IconWell(Ph.coinsFill),
              onTap: () async {
                final next = await editPay(
                  context,
                  work: w,
                  role: person.role,
                  name: name,
                );
                if (context.mounted) {
                  _save(context, ref, next, 'New pay for $name');
                }
              },
            ),
          KRow(
            title: person.role.label,
            subtitle: self
                ? 'Another owner can change your role'
                : person.role.blurb,
            leading: PlateMark(
              icon: person.role.icon,
              size: 42,
              plate: person.role.plate,
            ),
            onTap: manage && !self && person.active
                ? () => _role(context, ref)
                : null,
          ),
        ],
      ),
    );
  }
}

/// How to reach them, and whether they can log in.
class _Account extends ConsumerWidget {
  const _Account({required this.person, required this.self});

  final Person person;
  final bool self;

  Future<void> _copy(BuildContext context, String text, String what) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!context.mounted) return;
    KToast.show(context, '$what copied', icon: Ph.copySimpleFill);
  }

  Future<void> _switch(
    BuildContext context,
    WidgetRef ref, {
    required bool on,
  }) async {
    final p = person;
    if (!on) {
      final behind = leftBehind(ref.read(gymProvider), p, now());
      final sure = await confirmSheet(
        context,
        title: 'Switch off ${p.firstName}?',
        body: [
          '${p.firstName} can\'t log in any more and is no longer on the team list. Nothing gets deleted, and you can switch the account on again.',
          ?behind,
        ].join('\n\n'),
        confirm: 'Switch off',
        cancel: 'Keep it on',
      );
      if (!sure || !context.mounted) return;
    }
    attempt(
      context,
      () => ref.read(gymProvider.notifier).setActive(p.id, active: on),
      done: on
          ? '${p.firstName} can log in again'
          : '${p.firstName} is switched off',
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    final contacts = ref.watch(canProvider(Permission.viewContacts));
    final manage = ref.watch(canProvider(Permission.manageStaff));
    final copy = Icon(Ph.copySimple, size: 18, color: k.faint);
    return KGroup(
      children: [
        if (contacts && person.phone.isNotEmpty)
          KRow(
            title: person.phone,
            subtitle: 'Phone',
            trailing: copy,
            onTap: () => _copy(context, person.phone, 'Number'),
          ),
        if (contacts && person.email.isNotEmpty)
          KRow(
            title: person.email,
            subtitle: 'Email',
            trailing: copy,
            onTap: () => _copy(context, person.email, 'Address'),
          ),
        if (manage && !self)
          SettingRow(
            title: 'Account',
            subtitle: person.active ? 'Can log in' : 'Switched off',
            control: KSwitch(
              value: person.active,
              label: 'Account',
              onChanged: (on) => _switch(context, ref, on: on),
            ),
          ),
      ],
    );
  }
}
