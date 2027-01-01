import 'json.dart';
import 'people.dart';

enum LeadSource {
  app('App'),
  walkIn('Walk-in'),
  referral('Referral'),
  instagram('Instagram'),
  phone('Phone');

  const LeadSource(this.label);

  final String label;
}

enum LeadStage {
  fresh('New'),
  contacted('Contacted'),
  trial('Trial booked'),
  visited('Visited'),
  joined('Joined'),
  lost('Not now');

  const LeadStage(this.label);

  final String label;

  bool get isOpen => this != joined && this != lost;
}

/// Someone who might join.
class const Lead({
  required final String id,
  required final String name,
  required final String phone,
  final String email = '',
  required final LeadSource source,
  final LeadStage stage = LeadStage.fresh,
  final Goal goal = Goal.fitter,
  required final DateTime created,
  final String note = '',

  /// Booked first visit.
  final DateTime? trialAt,

  /// Class they will try, if any.
  final String? sessionId,

  /// Their account, when they signed up in the app.
  final String? personId,

  /// The member who brings them along with a guest pass.
  final String? invitedBy,

  /// That guest pass is spent on them. The member gets it back when they can't
  /// make it.
  final bool onPass = false,
}) {
  new fromJson(Json j)
    : this(
        id: j['id'] as String,
        name: j['name'] as String,
        phone: j['phone'] as String? ?? '',
        email: j['email'] as String? ?? '',
        source: enumIn(LeadSource.values, j['source'], LeadSource.walkIn),
        stage: enumIn(LeadStage.values, j['stage'], LeadStage.fresh),
        goal: enumIn(Goal.values, j['goal'], Goal.fitter),
        created: dateIn(j['created']),
        note: j['note'] as String? ?? '',
        trialAt: dateInOrNull(j['trialAt']),
        sessionId: j['sessionId'] as String?,
        personId: j['personId'] as String?,
        invitedBy: j['invitedBy'] as String?,
        onPass:
            j['onPass'] as bool? ??
            (j['invitedBy'] != null && j['stage'] == LeadStage.trial.name),
      );

  String get firstName => name.split(' ').first;

  Json toJson() => {
    'id': id,
    'name': name,
    'phone': phone,
    'email': email,
    'source': source.name,
    'stage': stage.name,
    'goal': goal.name,
    'created': dateOut(created),
    'note': note,
    if (trialAt != null) 'trialAt': dateOut(trialAt!),
    'sessionId': ?sessionId,
    'personId': ?personId,
    'invitedBy': ?invitedBy,
    'onPass': onPass,
  };

  Lead copyWith({
    String? name,
    String? phone,
    String? email,
    LeadStage? stage,
    Goal? goal,
    String? note,
    DateTime? trialAt,
    String? sessionId,
    String? personId,
    bool? onPass,
  }) => Lead(
    id: id,
    name: name ?? this.name,
    phone: phone ?? this.phone,
    email: email ?? this.email,
    source: source,
    stage: stage ?? this.stage,
    goal: goal ?? this.goal,
    created: created,
    note: note ?? this.note,
    trialAt: trialAt ?? this.trialAt,
    sessionId: sessionId ?? this.sessionId,
    personId: personId ?? this.personId,
    invitedBy: invitedBy,
    onPass: onPass ?? this.onPass,
  );

  /// The first visit is off. They are still interested.
  Lead withoutVisit() => Lead(
    id: id,
    name: name,
    phone: phone,
    email: email,
    source: source,
    stage: LeadStage.contacted,
    goal: goal,
    created: created,
    note: note,
    personId: personId,
    invitedBy: invitedBy,
    onPass: onPass,
  );
}

/// A note from one shift at the front desk to the next.
class const HandoverNote({
  required final String id,
  required final String by,
  required final DateTime at,
  required final String text,

  /// Who took care of it, and when.
  final String? doneBy,
  final DateTime? doneAt,
}) {
  new fromJson(Json j)
    : this(
        id: j['id'] as String,
        by: j['by'] as String,
        at: dateIn(j['at']),
        text: j['text'] as String,
        doneBy: j['doneBy'] as String?,
        doneAt: dateInOrNull(j['doneAt']),
      );

  bool get done => doneAt != null;

  Json toJson() => {
    'id': id,
    'by': by,
    'at': dateOut(at),
    'text': text,
    'doneBy': ?doneBy,
    if (doneAt != null) 'doneAt': dateOut(doneAt!),
  };

  /// Ticked off by [who], or open again.
  HandoverNote toggled(String who, DateTime t) => HandoverNote(
    id: id,
    by: by,
    at: at,
    text: text,
    doneBy: done ? null : who,
    doneAt: done ? null : t,
  );
}
