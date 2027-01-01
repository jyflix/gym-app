import 'dart:math' as math;

import '../../../data/data.dart';
import '../staff/staff_math.dart';

/// Hours and pay to start from, taken from the people who already do this job.
StaffProfile usualWork(GymState g, Role role) {
  final same = [for (final p in g.withRole(role)) ?g.staff[p.id]];
  int middle(int Function(StaffProfile w) of, int otherwise) {
    final all = [
      for (final w in same)
        if (of(w) > 0) of(w),
    ]..sort();
    return all.isEmpty ? otherwise : all[all.length ~/ 2];
  }

  final shares = earnsShare(role);
  final start = middle((w) => w.startMinute, 540);
  return StaffProfile(
    id: '',
    title: role.label,
    monthlyPay: middle((w) => w.monthlyPay, 0),
    sessionRate: shares ? middle((w) => w.sessionRate, 1000) : 0,
    commission: shares ? middle((w) => w.commission, 50) : 0,
    startMinute: start,
    endMinute: math.min(
      1440,
      math.max(start + 60, middle((w) => w.endMinute, 1080)),
    ),
    years: 1,
  );
}

/// A face to start from, in a shirt of the role's colour.
AvatarLook anyFace(math.Random rng, {AvatarLook? like, Role? role}) {
  final look =
      like ??
      AvatarLook(
        skin: rng.nextInt(AvatarLook.skins),
        hair: 1 + rng.nextInt(AvatarLook.hairs - 1),
        hairColor: rng.nextInt(3),
        extra: rng.nextInt(4) == 0 ? 1 : 0,
      );
  return role == null ? look : look.copyWith(top: shirtOf(role));
}

/// The shirt in the colour of the role's plate.
int shirtOf(Role role) => switch (role) {
  Role.reception => 2,
  Role.trainer => 3,
  Role.owner => 4,
  Role.nutritionist => 5,
  Role.technician => 6,
  Role.member => 1,
  Role.guest => 0,
};

/// Whoever already logs in with this number or address.
Person? accountWith(GymState g, {String phone = '', String email = ''}) {
  String digits(String s) => s.replaceAll(RegExp('[^0-9]'), '');
  final number = digits(phone);
  final address = email.trim().toLowerCase();
  for (final p in g.people) {
    if (number.length >= 10 && digits(p.phone).endsWith(_last10(number))) {
      return p;
    }
    if (address.isNotEmpty && p.email.toLowerCase() == address) return p;
  }
  return null;
}

/// People leave out the country code.
String _last10(String digits) => digits.substring(digits.length - 10);
