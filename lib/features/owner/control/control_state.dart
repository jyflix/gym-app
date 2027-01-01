import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/widgets.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import '../access/permission_words.dart';

/// Something the owner can set, and where.
enum Setting {
  plans('Plans and codes', '/owner/plans', Ph.tag, Permission.managePlans),
  stock('Shop stock', '/owner/stock', Ph.package, Permission.manageStock),
  access('Roles and access', '/owner/access', Ph.key, Permission.manageAccess),
  announce(
    'Announcements',
    '/owner/announce',
    Ph.megaphone,
    Permission.announce,
  ),
  building('Building', '/owner/building', Ph.wrench, null),
  club(
    'Club details',
    '/owner/club',
    Ph.slidersHorizontal,
    Permission.editClub,
  ),
  busy('Busy hours', '/owner/busy', Ph.chartBar, null),
  audit(
    'Activity log',
    '/owner/audit',
    Ph.clockCounterClockwise,
    Permission.viewAudit,
  );

  const Setting(this.title, this.route, this.icon, this.permission);

  final String title;
  final String route;
  final IconData icon;

  /// What the owner needs for it. Null when anyone at the top may look.
  final Permission? permission;
}

/// How a setting stands, in words. It is [lit] while something in there waits
/// for the owner.
typedef SettingState = ({String words, bool lit});

/// Each row follows only the part of the club it talks about.
final settingProvider = Provider.autoDispose.family<SettingState, Setting>((
  ref,
  setting,
) {
  final needs = setting.permission;
  if (needs != null && !ref.watch(canProvider(needs))) {
    return (words: 'Switched off for owners', lit: false);
  }
  void follow(Object? Function(GymState g) part) =>
      ref.watch(gymProvider.select(part));
  switch (setting) {
    case Setting.plans:
      follow((g) => g.plans);
      follow((g) => g.promos);
      return _plans(ref.read(gymProvider));
    case Setting.stock:
      follow((g) => g.products);
      return _stock(ref.read(gymProvider));
    case Setting.access:
      follow((g) => g.access);
      return _access(ref.read(gymProvider));
    case Setting.announce:
      follow((g) => g.announcements);
      return _announce(ref.read(gymProvider));
    case Setting.building:
      follow((g) => g.tickets);
      return _building(ref.read(gymProvider));
    case Setting.club:
      follow((g) => g.info);
      return _club(ref.read(gymProvider));
    case Setting.busy:
      follow((g) => g.traffic);
      return _busy(ref.read(gymProvider));
    case Setting.audit:
      follow((g) => g.audit);
      return _audit(ref.read(gymProvider));
  }
});

SettingState _plans(GymState g) {
  final plans = g.plans.where((p) => p.active).length;
  final codes = g.promos.where((p) => p.worksAt(now())).length;
  if (plans == 0) return (words: 'Nothing is on sale', lit: true);
  return (
    words:
        '${Fmt.count(plans, 'plan')}, '
        '${codes == 0 ? 'no codes' : Fmt.count(codes, 'code')}',
    lit: false,
  );
}

SettingState _stock(GymState g) {
  final low = g.products.where((p) => p.isLow).length;
  if (g.products.isEmpty) return (words: 'Nothing in the shop yet', lit: false);
  return low == 0
      ? (words: 'Well stocked', lit: false)
      : (words: '${Fmt.count(low, 'item')} low', lit: true);
}

SettingState _access(GymState g) {
  final changes = changesSoFar(g.access).length;
  return (
    words: changes == 0
        ? 'The usual for every role'
        : '${Fmt.count(changes, 'change')} from the usual',
    lit: false,
  );
}

SettingState _announce(GymState g) {
  final last = g.announcements.fold<Announcement?>(
    null,
    (a, b) => a == null || b.at.isAfter(a.at) ? b : a,
  );
  return (
    words: last == null ? 'Nothing sent yet' : 'Last one: ${last.title}',
    lit: false,
  );
}

SettingState _building(GymState g) {
  final open = g.openTickets;
  final urgent = open.where((t) => t.priority == Priority.urgent).length;
  if (open.isEmpty) return (words: 'Nothing to repair', lit: false);
  return (
    words: [
      Fmt.count(open.length, 'open job'),
      if (urgent > 0) '$urgent urgent',
    ].join(', '),
    lit: urgent > 0,
  );
}

SettingState _club(GymState g) => (
  words:
      'Front desk ${Fmt.minuteOfDay(g.info.staffedFrom)} to '
      '${Fmt.minuteOfDay(g.info.staffedTo)}',
  lit: false,
);

SettingState _busy(GymState g) {
  var (day, hour, most) = (0, 0, 0.0);
  for (final (d, hours) in g.typicalWeek.indexed) {
    for (final (h, people) in hours.indexed) {
      if (people > most) (day, hour, most) = (d, h, people);
    }
  }
  if (most == 0) return (words: 'Nothing counted yet', lit: false);
  // The first of January 2024 was a Monday.
  final weekday = Fmt.weekday(DateTime(2024, 1, day + 1));
  return (
    words: 'Fullest on $weekday at ${Fmt.minuteOfDay(hour * 60)}',
    lit: false,
  );
}

SettingState _audit(GymState g) {
  final last = g.audit.firstOrNull;
  if (last == null) return (words: 'Nothing happened yet', lit: false);
  final who = g.personOrNull(last.by)?.firstName;
  return (words: who == null ? last.text : '$who: ${last.text}', lit: false);
}
