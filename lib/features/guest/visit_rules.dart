import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'journey.dart';
import 'visit_ticket.dart';

/// The class someone tries on their first visit, or null for a plain tour.
ClassSession? trialClass(GymState gym, Lead? lead) {
  final session = gym.session(lead?.sessionId);
  // A tour planned later replaces the class.
  return session?.start == lead?.trialAt ? session : null;
}

/// Plans the first visit for [at]. There is only one, so it replaces whatever
/// was planned before.
void planVisit(WidgetRef ref, DateTime at) {
  _clear(ref);
  ref.read(gymProvider.notifier).requestVisit(at);
}

/// Calls the first visit off and tells the front desk.
void dropVisit(WidgetRef ref) {
  final store = ref.read(gymProvider.notifier);
  final lead = ref.read(gymProvider).leadOf(store.me.id);
  final at = lead?.trialAt;
  if (lead == null || at == null) return;
  _clear(ref);
  store.tellRole(
    Role.reception,
    '${lead.name} called their visit off',
    body: 'It was planned for ${Fmt.dayTime(at)}.',
    kind: NoticeKind.booking,
    route: '/desk/leads',
  );
}

/// Takes the planned visit off someone's card and gives a booked class back.
void _clear(WidgetRef ref) {
  final store = ref.read(gymProvider.notifier);
  final me = store.me.id;
  final session = ref
      .read(gymProvider)
      .session(ref.read(gymProvider).leadOf(me)?.sessionId);
  if (session != null && session.isOpenAt(now())) {
    store.cancelBooking(session.id);
  }
  final gym = ref.read(gymProvider);
  final lead = gym.leadOf(me);
  if (lead?.trialAt == null) return;
  store.set(
    gym.copyWith(
      leads: [
        for (final l in gym.leads)
          l.id == lead?.id
              ? Lead(
                  id: l.id,
                  name: l.name,
                  phone: l.phone,
                  email: l.email,
                  source: l.source,
                  stage: LeadStage.contacted,
                  goal: l.goal,
                  created: l.created,
                  note: l.note,
                  personId: l.personId,
                )
              : l,
      ],
    ),
  );
}

/// How long it takes, what to bring and where to go, for the stub of a ticket.
List<TicketLine> ticketLines(
  BuildContext context,
  GymState gym,
  ClassSession? session,
) => [
  _bringLine(gym, session),
  (
    icon: Ph.mapPin,
    text: gym.info.address,
    onTap: () => openMap(context, gym.info.address),
  ),
];

TicketLine _bringLine(GymState gym, ClassSession? session) {
  if (session == null) {
    return (
      icon: Ph.sneaker,
      text: 'About an hour. Bring flat shoes and water.',
      onTap: null,
    );
  }
  final bring = gym.classType(session.typeId).bring.join(', ');
  return (
    icon: Ph.sneaker,
    text: [
      Fmt.minutes(session.minutes),
      if (bring.isNotEmpty) 'Bring: ${bring.toLowerCase()}',
    ].join('. '),
    onTap: null,
  );
}

/// Shows [address] in the phone's map app, or copies it when there is none.
Future<void> openMap(BuildContext context, String address) async {
  final map = Uri.https('www.google.com', '/maps/search/', {
    'api': '1',
    'query': address,
  });
  var opened = false;
  try {
    opened = await launchUrl(map, mode: LaunchMode.externalApplication);
  } on Exception {
    opened = false;
  }
  if (opened) return;
  await Clipboard.setData(ClipboardData(text: address));
  if (context.mounted) KToast.show(context, 'Address copied');
}

/// "Tour and a free session with Nisha", or the class and who teaches it.
String visitDetail(
  GymState gym,
  String me,
  DateTime at,
  ClassSession? session,
) {
  if (session != null) {
    final coach = gym.person(session.trainerId).firstName;
    return '${gym.classType(session.typeId).name} with $coach';
  }
  final host = frontDesk(gym, me, at: at);
  final works = host != null && (gym.staff[host.id]?.worksAt(at) ?? false);
  return works
      ? 'A tour and a free session with ${host.firstName}'
      : 'A tour and a free session';
}
