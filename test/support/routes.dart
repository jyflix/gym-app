import 'package:knurl/data/data.dart';

import 'stage.dart';

/// Screens every signed-in person can open.
List<String> sharedRoutes(GymState g, Person me) => [
  '/me',
  '/me/edit',
  '/settings',
  '/notices',
  '/inbox',
  '/chat/${g.threadsOf(me.id).firstOrNull?.other.id ?? Persona.reception}',
  '/exercise/bench_press',
  '/exercise/plank',
  '/class/${g.sessions.firstWhere((s) => s.isOpenAt(showTime)).id}',
  '/class/${g.sessions.firstWhere((s) => s.status == SessionStatus.done).id}',
  if (me.role != Role.guest) '/report',
];

/// Every pushed screen of a role, with real ids in place of parameters.
List<String> routesOf(GymState g, Person me) => switch (me.role) {
  Role.guest => [
    '/start/quiz',
    '/start/visit',
    '/start/checkout/halfyear',
    '/start/tools',
    '/pass',
  ],
  Role.member => [
    '/pass',
    '/member/workout',
    '/member/play',
    '/member/programs',
    '/member/program/push_pull_legs',
    '/member/library',
    '/member/library?muscle=chest',
    '/member/plates',
    '/member/bookings',
    '/member/trainers',
    '/member/trainer/${Persona.trainer}',
    '/member/trainer/${Persona.nutritionist}',
    '/member/food?slot=dinner',
    '/member/progress',
    '/member/records',
    '/member/awards',
    '/member/body-log',
    '/member/history',
    '/member/history/${g.workoutsOf(me.id).first.id}',
    '/member/plan',
    '/member/club',
    '/member/challenges',
    '/member/challenge/${g.challenges.first.id}',
    '/member/ranking',
  ],
  Role.reception => [
    '/desk/scan',
    '/desk/member/m_priya',
    '/desk/member/m_gaurav',
    '/desk/member/m_leo',
    '/desk/join',
    '/desk/join?lead=${g.leadsIn(LeadStage.visited).first.id}',
    for (final s in [LeadStage.fresh, LeadStage.trial, LeadStage.joined])
      '/desk/lead/${g.leadsIn(s).first.id}',
    '/desk/receipt/${g.payments.first.id}',
    '/desk/classes',
    '/desk/handover',
  ],
  Role.trainer => [
    '/trainer/client/m_priya',
    '/trainer/client/m_samuel',
    '/trainer/program/new',
    '/trainer/program/new?for=m_priya',
    '/trainer/program/push_pull_legs',
    '/trainer/class/${g.sessions.firstWhere((s) => s.trainerId == me.id && s.isOpenAt(showTime)).id}',
    '/trainer/class/${g.sessions.firstWhere((s) => s.trainerId != me.id && s.isOpenAt(showTime)).id}',
    for (final s in [
      AppointmentStatus.requested,
      AppointmentStatus.confirmed,
      AppointmentStatus.done,
    ])
      '/trainer/session/${g.appointmentsOf(me.id).firstWhere((a) => a.status == s).id}',
    '/trainer/timer',
    '/trainer/earnings',
    '/trainer/hours',
  ],
  Role.nutritionist => [
    '/nutrition/client/m_priya',
    '/nutrition/client/${Persona.member}',
    '/nutrition/plan/m_priya',
    '/nutrition/plan/m_geeta',
  ],
  Role.technician => [
    for (final s in TicketStatus.values)
      '/tech/job/${g.tickets.firstWhere((t) => t.status == s).id}',
    '/tech/machine/tread3',
    '/tech/machine/legpress',
  ],
  Role.owner => [
    '/owner/staff/${Persona.trainer}',
    '/owner/staff/${Persona.reception}',
    '/owner/member/m_priya',
    '/owner/hire',
    '/owner/plans',
    '/owner/access',
    '/owner/announce',
    '/owner/audit',
    '/owner/building',
    '/owner/stock',
    '/owner/club',
    '/owner/busy',
  ],
};

/// Links to things that are gone. They must show something sensible.
List<String> brokenRoutes(Role role) => [
  '/class/gone',
  '/chat/gone',
  '/exercise/gone',
  ...switch (role) {
    Role.guest => ['/start/checkout/gone'],
    Role.member => [
      '/member/program/gone',
      '/member/trainer/gone',
      '/member/history/gone',
      '/member/challenge/gone',
      '/member/food?slot=gone',
      '/member/library?muscle=gone',
    ],
    Role.reception => [
      '/desk/member/gone',
      '/desk/lead/gone',
      '/desk/receipt/gone',
      '/desk/join?lead=gone',
    ],
    Role.trainer => [
      '/trainer/client/gone',
      '/trainer/program/gone',
      '/trainer/class/gone',
      '/trainer/session/gone',
    ],
    Role.nutritionist => ['/nutrition/client/gone', '/nutrition/plan/gone'],
    Role.technician => ['/tech/job/gone', '/tech/machine/gone'],
    Role.owner => ['/owner/staff/gone', '/owner/member/gone'],
  },
];
