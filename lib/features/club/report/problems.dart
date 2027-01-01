import '../../../domain/domain.dart';

/// Something that often goes wrong, in the words people use.
class const Problem(
  final String name, {

  /// Nobody should use it until someone has looked at it.
  final bool risky = false,
});

/// The usual suspects for a machine, or for the room when [machine] is null.
List<Problem> problemsFor(Zone zone, Machine? machine) {
  if (machine == null) return _room(zone);
  final id = machine.id;
  return switch (machine.zone) {
    Zone.cardio when id.startsWith('tread') => const [
      Problem('Stops by itself'),
      Problem('Belt slips', risky: true),
      Problem('Strange noise'),
      Problem('Screen is dark'),
      Problem('Emergency stop is stuck', risky: true),
    ],
    Zone.cardio => const [
      Problem('Strange noise'),
      Problem('Loose pedal', risky: true),
      Problem('Seat will not lock', risky: true),
      Problem('Screen is dark'),
      Problem('Resistance is off'),
    ],
    Zone.machines => const [
      Problem('Grinds or sticks'),
      Problem('Worn cable', risky: true),
      Problem('Missing pin'),
      Problem('Torn padding'),
      Problem('Strange noise'),
    ],
    Zone.strength when id == 'dumbbells' => const [
      Problem('Loose head', risky: true),
      Problem('Some are missing'),
      Problem('Rough handle'),
      Problem('Bent rack'),
    ],
    Zone.strength => const [
      Problem('Wobbles', risky: true),
      Problem('Torn padding'),
      Problem('Loose bolt', risky: true),
      Problem('Missing hook or pin'),
    ],
    Zone.platforms when id == 'bars' => const [
      Problem('Bent bar', risky: true),
      Problem('Sleeve does not spin'),
      Problem('Collar will not close', risky: true),
      Problem('Rust'),
    ],
    Zone.platforms => const [
      Problem('Loose board', risky: true),
      Problem('Cracked plate', risky: true),
      Problem('Torn rubber'),
      Problem('No chalk'),
    ],
    Zone.studio when id == 'sound' => const [
      Problem('No sound'),
      Problem('Crackles'),
      Problem('Too quiet'),
      Problem('Dead microphone'),
    ],
    Zone.studio => const [
      Problem('Torn cover'),
      Problem('Loose chain', risky: true),
      Problem('Lost its filling'),
    ],
    Zone.recovery when id == 'sauna' => const [
      Problem('Not hot enough'),
      Problem('Will not switch on'),
      Problem('Loose board', risky: true),
      Problem('Bad smell'),
    ],
    Zone.recovery => const [
      Problem('Not cold enough'),
      Problem('Dirty water', risky: true),
      Problem('Leaks'),
    ],
    Zone.lockers => const [
      Problem('No hot water'),
      Problem('Weak water'),
      Problem('Blocked drain'),
      Problem('Leaks'),
    ],
    Zone.frontDesk => const [
      Problem('Does not scan'),
      Problem('Does not open'),
      Problem('Stays open'),
    ],
  };
}

List<Problem> _room(Zone zone) => [
  if (zone == Zone.lockers) const Problem('Locker is stuck'),
  const Problem('Wet floor', risky: true),
  const Problem('Light is out'),
  const Problem('Door or lock'),
  const Problem('Needs cleaning'),
  if (zone != Zone.lockers) const Problem('Too warm'),
  const Problem('Something is missing'),
];
