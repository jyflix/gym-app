import 'package:flutter/widgets.dart';

import '../core/core.dart';
import '../domain/domain.dart';

/// How each role looks: its plate, its icon and its tabs.
extension RoleStyle on Role {
  Plate get plate => switch (this) {
    Role.guest => Plate.white,
    Role.member => Plate.green,
    Role.reception => Plate.yellow,
    Role.trainer => Plate.blue,
    Role.nutritionist => Plate.purple,
    Role.technician => Plate.orange,
    Role.owner => Plate.red,
  };

  IconData get icon => switch (this) {
    Role.guest => Ph.handWavingFill,
    Role.member => Ph.barbellFill,
    Role.reception => Ph.identificationBadgeFill,
    Role.trainer => Ph.timerFill,
    Role.nutritionist => Ph.carrotFill,
    Role.technician => Ph.wrenchFill,
    Role.owner => Ph.crownFill,
  };

  /// Weight printed on the plate.
  String get kg => '${plate.kg} KG';

  /// Tab routes with their labels and icons. The first is the role's home.
  List<(String route, NavItem item)> get tabs => switch (this) {
    Role.guest => const [
      ('/start/home', NavItem('Start', Ph.houseLine, Ph.houseLineFill)),
      ('/start/tour', NavItem('Tour', Ph.mapTrifold, Ph.mapTrifoldFill)),
      (
        '/start/classes',
        NavItem('Classes', Ph.calendarDots, Ph.calendarDotsFill),
      ),
      ('/start/plans', NavItem('Plans', Ph.tag, Ph.tagFill)),
    ],
    Role.member => const [
      ('/member/today', NavItem('Today', Ph.houseLine, Ph.houseLineFill)),
      ('/member/train', NavItem('Train', Ph.barbell, Ph.barbellFill)),
      (
        '/member/classes',
        NavItem('Classes', Ph.calendarDots, Ph.calendarDotsFill),
      ),
      ('/member/fuel', NavItem('Fuel', Ph.forkKnife, Ph.forkKnifeFill)),
      ('/member/you', NavItem('You', Ph.chartLineUp, Ph.chartLineUpFill)),
    ],
    Role.reception => const [
      ('/desk/gate', NavItem('Gate', Ph.door, Ph.doorFill)),
      ('/desk/members', NavItem('Members', Ph.users, Ph.usersFill)),
      ('/desk/leads', NavItem('Sign-ups', Ph.userPlus, Ph.userPlusFill)),
      ('/desk/till', NavItem('Till', Ph.cashRegister, Ph.cashRegisterFill)),
      ('/desk/lockers', NavItem('Lockers', Ph.lockers, Ph.lockersFill)),
    ],
    Role.trainer => const [
      ('/trainer/today', NavItem('Today', Ph.sun, Ph.sunFill)),
      (
        '/trainer/clients',
        NavItem('Clients', Ph.usersThree, Ph.usersThreeFill),
      ),
      (
        '/trainer/programs',
        NavItem('Programmes', Ph.clipboardText, Ph.clipboardTextFill),
      ),
      (
        '/trainer/classes',
        NavItem('Classes', Ph.calendarDots, Ph.calendarDotsFill),
      ),
      ('/trainer/inbox', NavItem('Inbox', Ph.chatCircle, Ph.chatCircleFill)),
    ],
    Role.nutritionist => const [
      ('/nutrition/today', NavItem('Today', Ph.sun, Ph.sunFill)),
      (
        '/nutrition/clients',
        NavItem('Clients', Ph.usersThree, Ph.usersThreeFill),
      ),
      ('/nutrition/foods', NavItem('Foods', Ph.carrot, Ph.carrotFill)),
      ('/nutrition/inbox', NavItem('Inbox', Ph.chatCircle, Ph.chatCircleFill)),
    ],
    Role.technician => const [
      ('/tech/jobs', NavItem('Jobs', Ph.wrench, Ph.wrenchFill)),
      ('/tech/machines', NavItem('Machines', Ph.gear, Ph.gearFill)),
      ('/tech/round', NavItem('Round', Ph.listChecks, Ph.listChecksFill)),
      ('/tech/map', NavItem('Map', Ph.mapTrifold, Ph.mapTrifoldFill)),
    ],
    Role.owner => const [
      ('/owner/pulse', NavItem('Pulse', Ph.pulse, Ph.pulseFill)),
      ('/owner/people', NavItem('People', Ph.users, Ph.usersFill)),
      ('/owner/money', NavItem('Money', Ph.coins, Ph.coinsFill)),
      (
        '/owner/schedule',
        NavItem('Classes', Ph.calendarDots, Ph.calendarDotsFill),
      ),
      (
        '/owner/control',
        NavItem('Control', Ph.slidersHorizontal, Ph.slidersHorizontalFill),
      ),
    ],
  };

  String get home => tabs.first.$1;
}
