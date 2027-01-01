import '../../core/format.dart';
import '../../domain/domain.dart';
import '../gym_queries.dart';
import 'base.dart';
import 'schedule.dart';

/// People who might join, and notes between shifts.
mixin DeskCommands on GymCommands, ScheduleCommands {
  Lead _lead(String id) =>
      state.lead(id) ?? (throw const GymRule('That sign-up was removed.'));

  Lead addLead({
    required String name,
    required String phone,
    String email = '',
    LeadSource source = LeadSource.walkIn,
    Goal goal = Goal.fitter,
    String note = '',
  }) {
    need(Permission.manageLeads);
    if (name.trim().isEmpty) throw const GymRule('Add a name first.');
    final lead = Lead(
      id: newId('l'),
      name: name.trim(),
      phone: phone.trim(),
      email: email.trim(),
      source: source,
      goal: goal,
      created: now(),
      note: note.trim(),
    );
    set(state.copyWith(leads: [lead, ...state.leads]));
    log(AuditKind.desk, 'Added ${lead.name} as a new contact');
    return lead;
  }

  void moveLead(String id, LeadStage stage) {
    need(Permission.manageLeads);
    final lead = _lead(id);
    if (lead.stage == stage) return;
    putLead(lead.copyWith(stage: stage));
    log(AuditKind.desk, 'Moved ${lead.name} to ${stage.label}');
  }

  void editLead(Lead lead) {
    need(Permission.manageLeads);
    _lead(lead.id);
    putLead(lead);
  }

  /// Plans a first visit, with or without a class.
  void planTrial(String leadId, DateTime at, {String? sessionId}) {
    need(Permission.manageLeads);
    final lead = _lead(leadId);
    if (at.isBefore(now())) throw const GymRule('Pick a time that is ahead.');
    putLead(
      lead.copyWith(stage: LeadStage.trial, trialAt: at, sessionId: sessionId),
    );
    if (lead.personId != null) {
      tell(
        lead.personId!,
        'Your first visit is set',
        body: '${Fmt.dayTime(at)}. Bring shoes and water.',
        kind: NoticeKind.booking,
        route: '/start/home',
      );
    }
    log(AuditKind.desk, 'Planned a trial for ${lead.name}, ${Fmt.dayTime(at)}');
  }

  /// A new user asks to come by for a tour and a free session.
  void requestVisit(DateTime at) {
    final who = me;
    final lead = state.leadOf(who.id);
    if (lead == null || who.role != Role.guest) {
      throw const GymRule('You are already a member. Just come in!');
    }
    if (state.hadFreeVisit(who.id)) throw const GymRule(hadVisitRule);
    if (at.isBefore(now())) throw const GymRule('Pick a time that is ahead.');
    _dropVisit(lead);
    putLead(lead.withoutVisit().copyWith(stage: LeadStage.trial, trialAt: at));
    tellRole(
      Role.reception,
      'Tour booked: ${who.name}',
      body: Fmt.dayTime(at),
      kind: NoticeKind.booking,
      route: '/desk/leads',
    );
  }

  /// A new user can't make it after all.
  void cancelVisit() {
    final lead = state.leadOf(me.id);
    final at = lead?.trialAt;
    if (lead == null || at == null || !lead.stage.isOpen) return;
    if (state.hadFreeVisit(me.id)) return;
    _dropVisit(lead);
    putLead(lead.withoutVisit());
    returnPass(lead.withoutVisit());
    tellRole(
      Role.reception,
      '${lead.name} called their visit off',
      body: 'It was planned for ${Fmt.dayTime(at)}.',
      kind: NoticeKind.booking,
      route: '/desk/leads',
    );
  }

  /// There is only one first visit, so a class that was booked for it is given
  /// back, and so is a place in line for one.
  void _dropVisit(Lead lead) {
    final id = lead.personId;
    if (id == null) return;
    for (final s in state.bookingsOf(id)) {
      if (s.isOpenAt(now())) freeSpot(s.id, id);
    }
  }

  /// Saves the answers a new user gave, so staff know them before they arrive.
  void saveQuiz({required MemberProfile profile, required double kg}) {
    setProfile(profile);
    final id = profile.id;
    final entry = BodyEntry(id: newId('b'), memberId: id, on: now(), kg: kg);
    set(
      state.copyWith(
        body: [
          for (final b in state.body)
            if (b.memberId != id || !sameDay(b.on, now())) b,
          entry,
        ],
      ),
    );
    final lead = state.leadOf(id);
    if (lead != null) {
      // New answers replace the old ones. What the front desk wrote stays.
      final kept = [
        for (final line in lead.note.split('\n'))
          if (line.isNotEmpty &&
              line != signedUpNote &&
              !Level.values.any(
                (l) => line.startsWith('${l.label}. Wants to '),
              ))
            line,
      ];
      putLead(
        lead.copyWith(
          goal: profile.goal,
          note: [
            ...kept,
            '${profile.level.label}. Wants to ${profile.goal.label.toLowerCase()}, ${Fmt.count(profile.weeklyGoal, 'day')} a week.',
          ].join('\n'),
        ),
      );
    }
  }

  void addHandover(String text) {
    need(Permission.checkIn);
    if (text.trim().isEmpty) throw const GymRule('Write something first.');
    set(
      state.copyWith(
        handover: [
          HandoverNote(id: newId('h'), by: me.id, at: now(), text: text.trim()),
          ...state.handover,
        ],
      ),
    );
  }

  void toggleHandover(String id) {
    need(Permission.checkIn);
    set(
      state.copyWith(
        handover: [
          for (final h in state.handover)
            h.id == id ? h.toggled(me.id, now()) : h,
        ],
      ),
    );
  }
}
