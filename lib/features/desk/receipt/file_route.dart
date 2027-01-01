import '../../../data/data.dart';

/// The screen with everything the desk knows about [who]: their file, or their
/// sign-up while they are not a member yet. Null when there is neither.
String? fileRoute(GymState gym, Person who) {
  if (who.role == Role.member) return '/desk/member/${who.id}';
  final lead = gym.leadOf(who.id);
  return lead == null ? null : '/desk/lead/${lead.id}';
}
