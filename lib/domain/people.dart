import 'json.dart';
import 'look.dart';
import 'roles.dart';

enum Goal {
  stronger('Get stronger', 'Heavier lifts, steady progress'),
  muscle('Build muscle', 'Add size where you want it'),
  leaner('Lose fat', 'Keep muscle, drop the rest'),
  fitter('Get fitter', 'Breathe easier, last longer'),
  mobile('Move better', 'Loosen up and stay pain free');

  const Goal(this.label, this.blurb);

  final String label;
  final String blurb;
}

enum Level {
  beginner('New to this', 'Beginner'),
  intermediate('Some experience', 'Intermediate'),
  advanced('Been at it for years', 'Advanced');

  const Level(this.label, this.short);

  final String label;
  final String short;
}

enum Eating {
  everything('Everything'),
  eggs('Vegetarian with eggs'),
  vegetarian('Vegetarian'),
  vegan('Vegan');

  const Eating(this.label);

  final String label;
}

/// Anyone with an account.
class const Person({
  required final String id,
  required final String name,
  required final Role role,
  required final AvatarLook look,
  required final DateTime joined,
  final String phone = '',
  final String email = '',
  final String bio = '',
  final bool active = true,
}) {
  new fromJson(Json j)
    : this(
        id: j['id'] as String,
        name: j['name'] as String,
        role: enumIn(Role.values, j['role'], Role.guest),
        look: AvatarLook.fromJson((j['look'] as Map).cast()),
        joined: dateIn(j['joined']),
        phone: j['phone'] as String? ?? '',
        email: j['email'] as String? ?? '',
        bio: j['bio'] as String? ?? '',
        active: j['active'] as bool? ?? true,
      );

  String get firstName => name.split(' ').first;

  Json toJson() => {
    'id': id,
    'name': name,
    'role': role.name,
    'look': look.toJson(),
    'joined': dateOut(joined),
    'phone': phone,
    'email': email,
    'bio': bio,
    'active': active,
  };

  Person copyWith({
    String? name,
    Role? role,
    AvatarLook? look,
    DateTime? joined,
    String? phone,
    String? email,
    String? bio,
    bool? active,
  }) => Person(
    id: id,
    name: name ?? this.name,
    role: role ?? this.role,
    look: look ?? this.look,
    joined: joined ?? this.joined,
    phone: phone ?? this.phone,
    email: email ?? this.email,
    bio: bio ?? this.bio,
    active: active ?? this.active,
  );
}

/// Training details of a member or a new user. Same id as the [Person].
class const MemberProfile({
  required final String id,
  final Goal goal = Goal.fitter,
  final Level level = Level.beginner,
  final Eating eating = Eating.everything,
  final String? trainerId,
  final String? nutritionistId,
  final int heightCm = 170,
  final double targetKg = 70,
  final int birthYear = 1996,

  /// Visits per week the person is aiming for.
  final int weeklyGoal = 3,
  final int xp = 0,

  /// Personal training sessions already paid for.
  final int ptCredits = 0,
  final String emergency = '',

  /// Injuries and other things staff should know.
  final String notes = '',
}) {
  new fromJson(Json j)
    : this(
        id: j['id'] as String,
        goal: enumIn(Goal.values, j['goal'], Goal.fitter),
        level: enumIn(Level.values, j['level'], Level.beginner),
        eating: enumIn(Eating.values, j['eating'], Eating.everything),
        trainerId: j['trainerId'] as String?,
        nutritionistId: j['nutritionistId'] as String?,
        heightCm: j['heightCm'] as int? ?? 170,
        targetKg: (j['targetKg'] as num? ?? 70).toDouble(),
        birthYear: j['birthYear'] as int? ?? 1996,
        weeklyGoal: j['weeklyGoal'] as int? ?? 3,
        xp: j['xp'] as int? ?? 0,
        ptCredits: j['ptCredits'] as int? ?? 0,
        emergency: j['emergency'] as String? ?? '',
        notes: j['notes'] as String? ?? '',
      );

  Json toJson() => {
    'id': id,
    'goal': goal.name,
    'level': level.name,
    'eating': eating.name,
    'trainerId': ?trainerId,
    'nutritionistId': ?nutritionistId,
    'heightCm': heightCm,
    'targetKg': targetKg,
    'birthYear': birthYear,
    'weeklyGoal': weeklyGoal,
    'xp': xp,
    'ptCredits': ptCredits,
    'emergency': emergency,
    'notes': notes,
  };

  MemberProfile copyWith({
    Goal? goal,
    Level? level,
    Eating? eating,
    String? trainerId,
    String? nutritionistId,
    int? heightCm,
    double? targetKg,
    int? birthYear,
    int? weeklyGoal,
    int? xp,
    int? ptCredits,
    String? emergency,
    String? notes,
  }) => MemberProfile(
    id: id,
    goal: goal ?? this.goal,
    level: level ?? this.level,
    eating: eating ?? this.eating,
    trainerId: trainerId ?? this.trainerId,
    nutritionistId: nutritionistId ?? this.nutritionistId,
    heightCm: heightCm ?? this.heightCm,
    targetKg: targetKg ?? this.targetKg,
    birthYear: birthYear ?? this.birthYear,
    weeklyGoal: weeklyGoal ?? this.weeklyGoal,
    xp: xp ?? this.xp,
    ptCredits: ptCredits ?? this.ptCredits,
    emergency: emergency ?? this.emergency,
    notes: notes ?? this.notes,
  );
}

/// Work details of a member of staff. Same id as the [Person].
class const StaffProfile({
  required final String id,
  required final String title,
  final List<String> skills = const [],
  final double rating = 0,
  final int ratings = 0,
  final int monthlyPay = 0,

  /// Price of one hour with this person.
  final int sessionRate = 0,

  /// Share of [sessionRate] that goes to them, in percent.
  final int commission = 0,

  /// Working hours in minutes after midnight.
  final int startMinute = 540,
  final int endMinute = 1080,

  /// Weekdays off, 1 is Monday.
  final List<int> daysOff = const [7],
  final int years = 1,
}) {
  new fromJson(Json j)
    : this(
        id: j['id'] as String,
        title: j['title'] as String,
        skills: stringsIn(j['skills']),
        rating: (j['rating'] as num? ?? 0).toDouble(),
        ratings: j['ratings'] as int? ?? 0,
        monthlyPay: j['monthlyPay'] as int? ?? 0,
        sessionRate: j['sessionRate'] as int? ?? 0,
        commission: j['commission'] as int? ?? 0,
        startMinute: j['startMinute'] as int? ?? 540,
        endMinute: j['endMinute'] as int? ?? 1080,
        daysOff: (j['daysOff'] as List?)?.cast<int>() ?? const [7],
        years: j['years'] as int? ?? 1,
      );

  /// Whether they work at [t].
  bool worksAt(DateTime t) {
    final m = t.hour * 60 + t.minute;
    return !daysOff.contains(t.weekday) && m >= startMinute && m < endMinute;
  }

  Json toJson() => {
    'id': id,
    'title': title,
    'skills': skills,
    'rating': rating,
    'ratings': ratings,
    'monthlyPay': monthlyPay,
    'sessionRate': sessionRate,
    'commission': commission,
    'startMinute': startMinute,
    'endMinute': endMinute,
    'daysOff': daysOff,
    'years': years,
  };

  StaffProfile copyWith({
    String? title,
    List<String>? skills,
    double? rating,
    int? ratings,
    int? monthlyPay,
    int? sessionRate,
    int? commission,
    int? startMinute,
    int? endMinute,
    List<int>? daysOff,
    int? years,
  }) => StaffProfile(
    id: id,
    title: title ?? this.title,
    skills: skills ?? this.skills,
    rating: rating ?? this.rating,
    ratings: ratings ?? this.ratings,
    monthlyPay: monthlyPay ?? this.monthlyPay,
    sessionRate: sessionRate ?? this.sessionRate,
    commission: commission ?? this.commission,
    startMinute: startMinute ?? this.startMinute,
    endMinute: endMinute ?? this.endMinute,
    daysOff: daysOff ?? this.daysOff,
    years: years ?? this.years,
  );
}
