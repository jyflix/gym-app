import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/domain.dart';
import 'boot.dart';
import 'gym_queries.dart';
import 'gym_store.dart';

/// Who is using this device.
class const Session({
  /// Null when signed out.
  final String? personId,

  /// The welcome pages have been seen.
  final bool welcomed = false,
});

/// Signs people in and out on this device.
class SessionStore extends Notifier<Session> {
  @override
  Session build() => ref.read(bootProvider).session;

  /// Opens the account of [personId].
  void enter(String personId) {
    state = Session(personId: personId, welcomed: true);
  }

  void leave() => state = Session(welcomed: state.welcomed);

  void welcome() => state = Session(personId: state.personId, welcomed: true);
}

final sessionProvider = NotifierProvider<SessionStore, Session>(
  SessionStore.new,
);

/// Goes up when the demo starts over. Whoever keeps something per person outside
/// the club, such as a running workout, lets go of it then.
class DemoRound extends Notifier<int> {
  @override
  int build() => 0;

  void next() => state++;
}

final demoRoundProvider = NotifierProvider<DemoRound, int>(DemoRound.new);

/// The signed-in person, kept up to date. Null when signed out.
final meProvider = Provider<Person?>((ref) {
  final id = ref.watch(sessionProvider.select((s) => s.personId));
  return ref.watch(gymProvider.select((g) => g.personOrNull(id)));
});

/// The role whose screens and colours are shown.
final roleProvider = Provider<Role>(
  (ref) => ref.watch(meProvider.select((p) => p?.role)) ?? Role.guest,
);

/// Whether the signed-in role may do something. Use it to hide what is switched
/// off: `if (ref.watch(canProvider(Permission.refund))) ...`.
final canProvider = Provider.family<bool, Permission>((ref, permission) {
  final role = ref.watch(roleProvider);
  return ref.watch(gymProvider.select((g) => g.can(role, permission)));
});
