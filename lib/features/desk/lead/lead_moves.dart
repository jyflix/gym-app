import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../app/actions.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import '../leads/lead_words.dart';

/// Opens [uri] outside the app. Returns false when this device can't.
Future<bool> launchOutside(Uri uri) async {
  try {
    return await launchUrl(uri, mode: LaunchMode.externalApplication);
  } on Exception {
    return false;
  }
}

/// Starts a phone call. Shows the number when this device can't call, unless
/// [quiet].
Future<void> dial(BuildContext context, Lead lead, {bool quiet = false}) async {
  final number = lead.phone.replaceAll(RegExp('[^0-9+]'), '');
  final calling = await launchOutside(Uri(scheme: 'tel', path: number));
  if (calling || quiet || !context.mounted) return;
  KToast.show(
    context,
    '${firstNameOf(lead)} is at ${lead.phone}',
    icon: Ph.phoneFill,
    tone: Tone.neutral,
    stay: const Duration(seconds: 6),
  );
}

/// Opens WhatsApp with a greeting that fits where they are.
Future<void> writeOnWhatsApp(
  BuildContext context,
  WidgetRef ref,
  Lead lead,
) async {
  final gym = ref.read(gymProvider);
  final me = ref.read(meProvider)?.firstName ?? 'the front desk';
  final number = lead.phone.replaceAll(RegExp('[^0-9]'), '');
  final opened = await launchOutside(
    Uri.https('wa.me', '/$number', {
      'text':
          'Hi ${firstNameOf(lead)}, this is $me from ${gym.info.name}. ${_opener(lead)}',
    }),
  );
  if (opened || !context.mounted) return;
  KToast.show(
    context,
    'WhatsApp is not on this device. ${firstNameOf(lead)} is at ${lead.phone}',
    tone: Tone.warn,
    stay: const Duration(seconds: 6),
  );
}

String _opener(Lead lead) {
  final at = lead.trialAt;
  return switch (lead.stage) {
    LeadStage.trial when at != null && at.isAfter(now()) =>
      'We look forward to your visit ${onDay(at)} at ${Fmt.time(at)}. Bring flat shoes and water.',
    LeadStage.visited => 'How did you like your visit?',
    _ => 'When would you like to come by and have a look around?',
  };
}

/// Adds a line to what the desk knows about someone.
String withNote(Lead lead, String line) =>
    lead.note.isEmpty ? line : '${lead.note}\n$line';

/// The class [lead] has a spot in, or null.
ClassSession? _spotOf(GymState gym, Lead lead) {
  final session = gym.session(lead.sessionId);
  return session != null &&
          session.isOpenAt(now()) &&
          session.booked.contains(lead.personId)
      ? session
      : null;
}

/// Plans the first visit for [at], or moves it. Someone with an account gets a
/// spot in the class, and their spot in an earlier class is free again.
void saveVisit(WidgetRef ref, String leadId, DateTime at, {String? classId}) {
  final store = ref.read(gymProvider.notifier);
  final gym = ref.read(gymProvider);
  final lead = gym.lead(leadId);
  if (lead == null) throw const GymRule('That sign-up was removed.');
  final spot = _spotOf(gym, lead);
  if (spot != null) {
    if (spot.id == classId) return;
    store.cancelBooking(spot.id, memberId: lead.personId);
  }
  if (lead.sessionId != null) store.editLead(lead.withoutVisit());
  final person = gym.personOrNull(lead.personId);
  if (classId != null && person != null && person.role == Role.guest) {
    store.bookClass(classId, memberId: person.id);
  } else {
    store.planTrial(leadId, at, sessionId: classId);
  }
}

/// Moves someone to another stage. Going back, or saying no, calls a planned
/// visit off. Returns the way back.
VoidCallback moveLeadTo(WidgetRef ref, Lead lead, LeadStage stage) {
  final store = ref.read(gymProvider.notifier);
  final off =
      lead.stage == LeadStage.trial &&
      stage != LeadStage.trial &&
      stage != LeadStage.visited;
  final spot = off ? _spotOf(ref.read(gymProvider), lead) : null;
  if (spot != null) store.cancelBooking(spot.id, memberId: lead.personId);
  if (off && stage != LeadStage.lost) store.editLead(lead.withoutVisit());
  store.moveLead(lead.id, stage);
  return () {
    try {
      if (spot != null) {
        store
          ..editLead(lead.withoutVisit())
          ..bookClass(spot.id, memberId: lead.personId);
      }
    } on GymRule {
      // Someone else took the spot. The visit itself can stay.
    }
    store.editLead(lead);
  };
}

/// Moves someone on and says so, with a way back.
bool moveTo(BuildContext context, WidgetRef ref, Lead lead, LeadStage stage) {
  VoidCallback? undo;
  return attempt(
    context,
    () => undo = moveLeadTo(ref, lead, stage),
    done: '${firstNameOf(lead)} moved to ${stage.label.toLowerCase()}',
    action: 'Undo',
    onAction: () => undo?.call(),
  );
}
